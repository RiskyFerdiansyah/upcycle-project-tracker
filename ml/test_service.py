"""Exercise the FastAPI ASGI boundary without a network or an academic bundle."""
import asyncio
import hashlib
import hmac
import json
import secrets
import time
import unittest

from .features import CLASS, VERSION
from .service import MODEL_VERSION, PATH, create_app


def envelope():
    return {"requestId": "1" * 64, "subjectRef": "2" * 64, "scopeRef": "3" * 64,
            "windowStart": [100, 20], "windowEnd": [101, 0],
            "featureSchemaVersion": VERSION, "modelVersion": MODEL_VERSION,
            "features": {"counts": dict.fromkeys(CLASS, 0), "coverage": dict.fromkeys(CLASS, "covered")}}


class ServiceTests(unittest.TestCase):
    def setUp(self):
        self.key = secrets.token_bytes(32)
        self.app = create_app(self.key)

    def post(self, data, *, key=None, auth=True, nonce=None, age=0, media=b"application/json",
             host="127.0.0.1", duplicate=False, path=PATH):
        body = data if isinstance(data, bytes) else json.dumps(data).encode()
        nonce = nonce or secrets.token_hex(16)
        issued = int(time.time()) - age
        prefix = f"POST\n{path}\n{issued}\n{nonce}\n".encode()
        sig = hmac.digest(key or self.key, prefix + body, "sha256").hex()
        headers = [(b"content-type", media)]
        if auth:
            headers.extend([(b"x-service-auth", f"{issued}.{nonce}.{sig}".encode())] * (2 if duplicate else 1))
        scope = {"type": "http", "method": "POST", "scheme": "http", "path": path,
                 "raw_path": path.encode(), "query_string": b"", "headers": headers,
                 "client": (host, 1234), "server": ("127.0.0.1", 5678)}
        messages = []

        async def receive():
            return {"type": "http.request", "body": body}

        async def send(message):
            messages.append(message)

        asyncio.run(self.app(scope, receive, send))
        start, reply = messages
        if start["status"] == 200:
            expected = hmac.new(self.key, f"response\n{nonce}\n".encode() + reply["body"], hashlib.sha256)
            self.assertEqual(dict(start["headers"])[b"x-service-proof"], expected.hexdigest().encode())
        else:
            self.assertNotIn(b"subjectRef", reply["body"])
        return start["status"], json.loads(reply["body"])

    def test_service_identity_freshness_and_replay(self):
        with self.assertRaises(ValueError):
            create_app(b"")
        for kwargs in ({"auth": False}, {"key": secrets.token_bytes(32)}, {"age": 60},
                       {"age": -60}, {"duplicate": True}):
            self.assertEqual(self.post(envelope(), **kwargs)[0], 401)
        nonce = secrets.token_hex(16)
        self.assertEqual(self.post(envelope(), nonce=nonce)[0], 200)
        self.assertEqual(self.post(envelope(), nonce=nonce)[0], 409)
        self.assertEqual(self.post(envelope())[0], 200)

    def test_transport_and_body_limits(self):
        self.assertEqual(self.post(envelope(), host="192.0.2.1")[0], 403)
        self.assertEqual(self.post(envelope(), path="/docs")[0], 404)
        self.assertEqual(self.post(envelope(), media=b"text/plain")[0], 415)
        self.assertEqual(self.post(b"x" * 4097)[0], 413)
        for body in [b"", b"\xff", b"[]", b'{"features":0,' + json.dumps(envelope()).encode()[1:]]:
            self.assertEqual(self.post(body)[0], 422)

    def test_contract_version_scope_and_period(self):
        for field, value in [("modelVersion", "unavailable"), ("modelVersion", "moodle.app2.standard.v1"),
                             ("featureSchemaVersion", 1),
                             ("subjectRef", "user"), ("scopeRef", None), ("requestId", []),
                             ("label", None), ("features", {}), ("windowStart", [101, 0]),
                             ("windowStart", [True, 0]), ("windowEnd", [100, 10**9]),
                             ("windowEnd", [int(time.time()) + 60, 0])]:
            self.assertEqual(self.post({**envelope(), field: value})[0], 422)
        for field in envelope():
            data = envelope()
            del data[field]
            self.assertEqual(self.post(data)[0], 422)

    def test_counts_and_missingness_must_agree(self):
        for value in (-1, True, 0.0, 201, "1", None, float("nan"), float("inf")):
            data = envelope()
            data["features"]["counts"][CLASS[0]] = value
            self.assertEqual(self.post(data)[0], 422)
        for count, reason in [(0, "missing_signal"), (None, "observed_only"), (None, "overflow")]:
            data = envelope()
            data["features"]["counts"][CLASS[0]] = count
            data["features"]["coverage"][CLASS[0]] = reason
            self.assertEqual(self.post(data)[0], 422)
        data = envelope()
        data["features"]["counts"] = dict.fromkeys(CLASS, 30)
        self.assertEqual(self.post(data)[0], 422)
        data = envelope()
        data["features"]["counts"]["login"] = 1
        self.assertEqual(self.post(data)[0], 422)

    def test_zero_or_complete_counts_never_become_model_inputs(self):
        for count in (0, 200):
            data = envelope()
            data["features"]["counts"][CLASS[0]] = count
            code, result = self.post(data)
            self.assertEqual(code, 200)
            self.assertEqual(result, {"requestId": data["requestId"], "featureSchemaVersion": VERSION,
                                      "modelVersion": MODEL_VERSION, "status": "incompatible_data",
                                      "reasonCode": "native_units"})

    def test_gaps_and_integrity_failures_are_distinct(self):
        for reason in ("uncovered_window", "overflow", "missing_signal", "late_commit",
                       "outside_enrollment", "invalid_source", "conflicting_replay"):
            data = envelope()
            for name in (CLASS[:1] if reason in {"missing_signal", "late_commit"} else CLASS):
                data["features"]["counts"][name] = None
                data["features"]["coverage"][name] = reason
            code, result = self.post(data)
            self.assertEqual(code, 200)
            expected = ("incompatible_data" if reason in {"outside_enrollment", "invalid_source",
                                                         "conflicting_replay"} else "insufficient_data")
            self.assertEqual(result["status"], expected)
            self.assertNotIn("label", result)
            self.assertNotIn("predictedAt", result)
