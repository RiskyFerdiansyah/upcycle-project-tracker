"""Single-worker, synthetic eligibility check. Never loads or executes a model."""
import hmac
import json
import re
import time

from fastapi import FastAPI, HTTPException, Request, Response

from .features import CLASS, LIMIT, VERSION, _time, candidate_status

# Identifies the rejected initial ANN in the B7-01 hash register. This is
# distinct from the academic preprocessing reference moodle.app2.standard.v1.
MODEL_VERSION = "moodle.app2.ann-initial.v1"
PATH = "/v1/engagement/predict"
MAX_BYTES = 4096
SKEW_SECONDS = 30
HEX = re.compile("[a-f0-9]{64}")
FIELDS = {"requestId", "subjectRef", "scopeRef", "featureSchemaVersion",
          "modelVersion", "windowStart", "windowEnd", "features"}
WHOLE = {"uncovered_window", "overflow", "invalid_source",
         "conflicting_replay", "outside_enrollment"}


def unique(pairs):
    result = dict(pairs)
    if len(result) != len(pairs):
        raise ValueError("Duplicate field")
    return result


def evaluate(body):
    data = json.loads(body.decode("utf-8"), object_pairs_hook=unique)
    if (type(data) is not dict or set(data) != FIELDS
            or data["featureSchemaVersion"] != VERSION or data["modelVersion"] != MODEL_VERSION
            or any(type(data[k]) is not str or not HEX.fullmatch(data[k])
                   for k in ("requestId", "scopeRef", "subjectRef"))
            or not _time(data["windowStart"]) < _time(data["windowEnd"]) <= divmod(time.time_ns(), 10**9)):
        raise ValueError("Invalid contract")
    features = data["features"]
    if type(features) is not dict or set(features) != {"counts", "coverage"}:
        raise ValueError("Invalid features")
    counts, coverage = features["counts"], features["coverage"]
    if any(type(m) is not dict or set(m) != set(CLASS) for m in (counts, coverage)):
        raise ValueError("Class scope required")
    total = 0
    for name in CLASS:
        value, reason = counts[name], coverage[name]
        if reason == "covered":
            if type(value) is not int or not 0 <= value <= LIMIT:
                raise ValueError("Invalid measurement")
            total += value
        elif value is not None or reason not in WHOLE | {"missing_signal", "late_commit"}:
            raise ValueError("Invalid missingness")
    reasons = set(coverage.values())
    if total > LIMIT or (reasons & WHOLE and len(reasons) != 1):
        raise ValueError("Inconsistent snapshot")
    status = candidate_status(coverage)
    reason = ("coverage_gap" if status == "insufficient_data" else
              "native_units" if reasons == {"covered"} else "source_integrity")
    return {"requestId": data["requestId"], "featureSchemaVersion": VERSION,
            "modelVersion": MODEL_VERSION, "status": status, "reasonCode": reason}


def create_app(key):
    if type(key) is not bytes or len(key) != 32:
        raise ValueError("Missing service identity")
    app = FastAPI(docs_url=None, redoc_url=None, openapi_url=None, redirect_slashes=False)
    seen = {}

    @app.post(PATH)
    async def check(request: Request):
        # Authenticate the exact bytes before parsing. Do not echo validation inputs.
        if (not request.client or request.client.host != "127.0.0.1"
                or request.url.query or request.scope["raw_path"] != PATH.encode()):
            raise HTTPException(403)
        headers = request.headers
        if (headers.getlist("content-type") != ["application/json"]
                or "content-encoding" in headers):
            raise HTTPException(415)
        if len(headers.getlist("x-service-auth")) != 1:
            raise HTTPException(401)
        match = re.fullmatch(r"([0-9]{10})\.([a-f0-9]{32})\.([a-f0-9]{64})",
                             headers["x-service-auth"])
        if not match:
            raise HTTPException(401)
        issued, nonce, signature = match.groups()
        body = bytearray()
        async for chunk in request.stream():
            if len(body) + len(chunk) > MAX_BYTES:
                raise HTTPException(413)
            body.extend(chunk)
        prefix = f"POST\n{PATH}\n{issued}\n{nonce}\n".encode()
        expected = hmac.digest(key, prefix + body, "sha256").hex()
        now = int(time.time())
        if abs(now - int(issued)) > SKEW_SECONDS or not hmac.compare_digest(expected, signature):
            raise HTTPException(401)
        # No await between prune, check and insert in this single event loop.
        for old in [n for n, expiry in seen.items() if expiry < now]:
            del seen[old]
        if nonce in seen:
            raise HTTPException(409)
        if len(seen) >= 4096:
            raise HTTPException(503)
        seen[nonce] = int(issued) + SKEW_SECONDS
        try:
            result = evaluate(body)
        except (ValueError, TypeError, RecursionError):
            raise HTTPException(422) from None
        output = json.dumps(result, separators=(",", ":")).encode()
        proof = hmac.digest(key, f"response\n{nonce}\n".encode() + output, "sha256").hex()
        return Response(output, media_type="application/json",
                        headers={"X-Service-Proof": proof, "Cache-Control": "no-store"})
    return app


if __name__ == "__main__":
    import os
    import socket
    import sys

    import uvicorn

    if (os.environ.get("B501_SUITE") not in {"b702", "b703", "b703chrome"}
            or os.environ.get("GCLOUD_PROJECT") != "demo-upcycle"):
        sys.exit("Requires the synthetic eligibility suite")
    # Fresh process key via a private pipe. Never put it in argv or a file.
    service = create_app(sys.stdin.buffer.read(32))
    with socket.socket() as listener:
        listener.bind(("127.0.0.1", 0))
        listener.listen()
        print(listener.getsockname()[1], flush=True)
        config = uvicorn.Config(service, proxy_headers=False, access_log=False,
                                log_level="error", http="h11", ws="none")
        uvicorn.Server(config).run(sockets=[listener])
