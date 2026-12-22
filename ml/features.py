"""Upcycle feature contract v1, for trusted synthetic snapshots only.

The reader authorizes the learner and supplies a complete bounded query per
scope, never a client list or a prefiltered page. Times retain Firestore
precision as UTC [epoch seconds, nanoseconds] pairs across the test bridge.
"""

from hashlib import sha256
from itertools import islice
import json
import re


VERSION = "upcycle.descriptive.v1"
LIMIT = 200
# Deliberately keep the academic column order, even for incompatible units.
MAPPING = (
    ("average_login", "login"),
    ("no_of_viewed_courses", "class_view"),
    ("no_of_attendance_taken", "attendance_recorded"),
    ("no_of_all_files_downloaded", "resource_download"),
    ("no_of_assignments", "assignment_submitted"),
    ("no_of_forum_created", "forum_created"),
    ("no_of_quizzes_completed", "quiz_completed"),
    ("no_of_quizzes_attempt", "quiz_attempted"),
)
ACCOUNT = ("login",)
CLASS = tuple(kind for _, kind in MAPPING[1:])
_FIELDS = {"eventVersion", "schemaVersion", "subjectUid", "sourceRef",
           "eventType", "occurredAt", "receivedAt", "createdAt", "idempotencyKey"}


def _time(pair):
    if (type(pair) not in (list, tuple) or len(pair) != 2
            or any(type(x) is not int for x in pair)
            or not -62135596800 <= pair[0] <= 253402300799
            or not 0 <= pair[1] < 10**9):
        raise ValueError("Invalid timestamp")
    return tuple(pair)


def _identity(value):
    return isinstance(value, str) and re.fullmatch(r"[A-Za-z0-9_-]{1,128}", value)


def _validate(doc_id, event, subject, class_id, snapshot):
    if type(event) is not dict:
        raise ValueError("Invalid event")
    if event.get("subjectUid") != subject or event.get("classId") != class_id:
        raise PermissionError("Scope mismatch")
    fields = _FIELDS if class_id is None else _FIELDS | {"classId"}
    if set(event) != fields or any(type(event[k]) is not int or event[k] != 1
                                   for k in ("schemaVersion", "eventVersion")):
        raise ValueError("Incompatible event schema")
    kind, ref = event["eventType"], event["sourceRef"]
    if (kind not in (ACCOUNT if class_id is None else CLASS)
            or type(ref) is not str or not re.fullmatch("[a-f0-9]{64}", ref)):
        raise ValueError("Unexpected event or source")
    key = json.dumps([1, subject, class_id, kind, ref], separators=(",", ":"))
    if not doc_id == event["idempotencyKey"] == sha256(key.encode()).hexdigest():
        raise ValueError("Invalid occurrence key")
    occurred, received, created = (_time(event[k]) for k in
                                   ("occurredAt", "receivedAt", "createdAt"))
    if not occurred <= received <= created <= snapshot:
        raise ValueError("Invalid chronology")
    return kind, occurred, created


def candidate_status(coverage):
    """Classify data availability only, including fully observed native units."""
    reasons = set(coverage.values()) - {"covered", "observed_only"}
    invalid = {"invalid_source", "conflicting_replay", "outside_enrollment"}
    return ("insufficient_data" if reasons and invalid.isdisjoint(reasons)
            else "incompatible_data")


def aggregate(rows, *, subject, class_id, start, end, snapshot,
              coverage_from=None, missing=()):
    """Count only actions known at the exclusive cutoff. Never merge scopes.

    Rows are (document ID, event) pairs. Missing instrumentation can remove
    coverage but cannot grant it. A marker applies only to the class stream.
    """
    if not _identity(subject) or (class_id is not None and not _identity(class_id)):
        raise PermissionError("Missing scope")
    start, end, snapshot = map(_time, (start, end, snapshot))
    if not start < end <= snapshot:
        raise ValueError("Window must be closed and nonempty")
    account = class_id is None
    kinds = ACCOUNT if account else CLASS
    missing = frozenset(missing)
    if not missing <= set(kinds) or (account and coverage_from is not None):
        raise ValueError("Unexpected coverage metadata")
    counts = dict.fromkeys(kinds, 0)
    reasons = dict.fromkeys(missing, "missing_signal")

    def result(reason=None):
        if reason:
            reasons.update(dict.fromkeys(kinds, reason))
        # A complete native count is still in the wrong units for the candidate.
        # No combination of v1 measurements authorizes prediction.
        coverage = {k: reasons.get(k, "observed_only" if account else "covered")
                    for k in kinds}
        return {
            "version": VERSION, "scope": "account" if account else "class",
            "candidate_status": candidate_status(coverage),
            "start": start, "end": end, "snapshot": snapshot,
            "counts": {k: None if k in reasons else counts[k] for k in kinds},
            "coverage": coverage,
        }

    # Apply the same 201st-document sentinel as My progress, before filtering.
    batch = list(islice(rows, LIMIT + 1))
    if len(batch) > LIMIT:
        return result("overflow")
    seen = {}
    try:
        marker = _time(coverage_from) if coverage_from is not None else None
        for doc_id, event in batch:
            kind, occurred, created = _validate(doc_id, event, subject, class_id, snapshot)
            if doc_id in seen:
                if seen[doc_id] != event:
                    return result("conflicting_replay")
                continue
            seen[doc_id] = event
            if marker and created < marker:
                return result("outside_enrollment")
            if start <= occurred < end:
                if created >= end:
                    reasons[kind] = "late_commit"
                else:
                    counts[kind] += 1
    except (TypeError, ValueError):
        return result("invalid_source")
    if not account and (marker is None or start < marker):
        return result("uncovered_window")
    if account and not counts["login"]:
        reasons.setdefault("login", "no_account_coverage")
    return result()
