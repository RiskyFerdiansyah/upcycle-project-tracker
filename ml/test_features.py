"""Boundary probes only. No enrollment data, fitted statistics or labels."""
from hashlib import sha256
import json
from unittest import TestCase

from .academic import COLUMNS, per_course, standardize_probe
from .features import CLASS, aggregate


def event(kind="class_view", ref="view", when=(12, 0), *, uid="learner", room="garden"):
    source = sha256(ref.encode()).hexdigest()
    if kind == "login":
        room = None
    key = json.dumps([1, uid, room, kind, source], separators=(",", ":"))
    doc_id = sha256(key.encode()).hexdigest()
    record = dict(eventType=kind, eventVersion=1, schemaVersion=1, subjectUid=uid,
                  sourceRef=source, idempotencyKey=doc_id, occurredAt=when,
                  receivedAt=when, createdAt=when)
    if room is not None:
        record["classId"] = room
    return doc_id, record


def observe(rows=(), **overrides):
    window = dict(subject="learner", class_id="garden", start=(10, 0),
                  end=(20, 0), snapshot=(30, 0), coverage_from=(8, 0))
    return aggregate(rows, **(window | overrides))


def account(rows=()):
    return observe(rows, class_id=None, coverage_from=None)


class CoverageTests(TestCase):
    def test_edges_are_half_open_and_keep_nanoseconds(self):
        times = [(9, 999999999), (10, 0), (19, 999999999), (20, 0)]
        result = observe(event(ref=str(i), when=t) for i, t in enumerate(times))
        self.assertEqual(result["counts"]["class_view"], 2)
        self.assertEqual(result["candidate_status"], "incompatible_data")
        self.assertEqual(result["version"], "upcycle.descriptive.v1")
        self.assertFalse({"subjectUid", "classId", "sourceRef", "label", "prediction"} & result.keys())

    def test_invalid_or_future_windows_rejected(self):
        for end in [(9, 0), (10, 0), (30, 1), (12, -1), (12, 10**9), None, "tomorrow", (True, 0)]:
            with self.subTest(end=end), self.assertRaises(ValueError):
                observe(end=end)

    def test_late_writes_cannot_leak_into_prior_window(self):
        key, data = event()
        for committed in [(20, 0), (24, 0)]:
            result = observe([(key, data | {"createdAt": committed})])
            self.assertIsNone(result["counts"]["class_view"])
            self.assertEqual(result["coverage"]["class_view"], "late_commit")
            self.assertEqual(result["counts"]["quiz_attempted"], 0)
            self.assertEqual(result["candidate_status"], "insufficient_data")

    def test_covered_zero_versus_unavailable_and_partial_coverage(self):
        self.assertEqual(observe()["counts"], dict.fromkeys(CLASS, 0))
        for marker in [None, (10, 1)]:
            result = observe([event()], coverage_from=marker)
            self.assertEqual(result["counts"], dict.fromkeys(CLASS, None))
            self.assertEqual(result["candidate_status"], "insufficient_data")
        result = observe([event()], missing=["class_view", "forum_created"])
        self.assertIsNone(result["counts"]["class_view"])
        self.assertIsNone(result["counts"]["forum_created"])
        self.assertEqual(result["counts"]["resource_download"], 0)
        with self.assertRaises(ValueError):
            observe(missing=["replies"])

    def test_pre_enrollment_source_invalidates_coverage(self):
        result = observe([event(when=(7, 0))])
        self.assertEqual(result["coverage"]["class_view"], "outside_enrollment")
        self.assertIsNone(result["counts"]["class_view"])

    def test_session_is_separate_and_silence_unknown(self):
        login = event("login")
        self.assertEqual(account([login, login])["counts"], {"login": 1})
        self.assertEqual(account([login])["coverage"], {"login": "observed_only"})
        self.assertIsNone(account()["counts"]["login"])
        self.assertIsNone(account([event("login", when=(9, 0))])["counts"]["login"])
        self.assertNotIn("login", observe()["counts"])
        with self.assertRaises(ValueError):
            observe(class_id=None)

    def test_full_limit_and_lookahead_precede_filtering_and_replays(self):
        rows = [event(ref=str(i)) for i in range(200)]
        self.assertEqual(observe(rows)["counts"]["class_view"], 200)
        def bounded():
            yield from rows
            yield event(ref="last", when=(21, 0))
            self.fail("Read beyond lookahead")
        self.assertEqual(observe(bounded())["counts"], dict.fromkeys(CLASS, None))
        self.assertEqual(observe(rows + rows[:1])["coverage"]["quiz_completed"], "overflow")
        self.assertEqual(account(event("login", str(i)) for i in range(201))["coverage"]["login"],
                         "overflow")

    def test_exact_replay_and_changed_history(self):
        key, data = event()
        self.assertEqual(observe([(key, data)] * 2)["counts"]["class_view"], 1)
        result = observe([(key, data), (key, data | {"receivedAt": (13, 0), "createdAt": (13, 0)})])
        self.assertEqual(result["coverage"]["class_view"], "conflicting_replay")
        self.assertEqual(result["candidate_status"], "incompatible_data")

    def test_scope_isolation_even_outside_window(self):
        for row in [event(uid="peer"), event(room="other", when=(21, 0)), event("login")]:
            with self.assertRaises(PermissionError):
                observe([row])
        with self.assertRaises(PermissionError):
            account([event()])
        for uid in ["", None, "bad/path"]:
            with self.assertRaises(PermissionError):
                observe(subject=uid)

    def test_malformed_input_never_becomes_a_zero(self):
        key, data = event()
        invalid = [("bad", data), None, event("reply"), event("quiz_score"),
                   (key, {k: v for k, v in data.items() if k != "createdAt"})]
        for mutation in [{"eventVersion": True}, {"eventVersion": 2}, {"schemaVersion": 1.0},
                         {"label": "unexpected"}, {"sourceRef": "plain"}, {"receivedAt": (11, 0)},
                         {"createdAt": (31, 0)}, {"receivedAt": 12000}, {"idempotencyKey": "bad"}]:
            invalid.append((key, data | mutation))
        for row in invalid:
            result = observe([event(), row])
            self.assertEqual(result["coverage"]["class_view"], "invalid_source")
            self.assertTrue(all(v is None for v in result["counts"].values()))
        key, login = event("login")
        self.assertEqual(account([(key, login | {"classId": None})])["coverage"]["login"],
                         "invalid_source")

    def test_count_occurrences_without_inferring_outcomes(self):
        rows = [event("attendance_recorded", "session"), event("resource_download", "transfer"),
                event("forum_created", "thread"), event("assignment_submitted", "version1"),
                event("assignment_submitted", "version2"), event("quiz_attempted", "q1"),
                event("quiz_completed", "q1"), event("quiz_attempted", "q2")]
        self.assertEqual(list(observe(reversed(rows))["counts"].values()), [0, 1, 1, 2, 1, 1, 2])
        prior = [event("quiz_attempted", "q1", (9, 0)), event("quiz_completed", "q1")]
        counts = observe(prior)["counts"]
        self.assertEqual((counts["quiz_completed"], counts["quiz_attempted"]), (1, 0))


class PreprocessingTests(TestCase):
    def test_exact_reference_order(self):
        self.assertEqual(COLUMNS, ("average_login", "no_of_viewed_courses", "no_of_attendance_taken",
                                  "no_of_all_files_downloaded", "no_of_assignments",
                                  "no_of_forum_created", "no_of_quizzes_completed",
                                  "no_of_quizzes_attempt"))
        self.assertEqual(CLASS, ("class_view", "attendance_recorded", "resource_download",
                                 "assignment_submitted", "forum_created", "quiz_completed",
                                 "quiz_attempted"))

    def test_exposure_must_be_known_and_positive(self):
        self.assertEqual(per_course(3, 2), 1.5)
        self.assertEqual(per_course(0, 2), 0)
        for n in (None, True, 0, -2, 1.5):
            with self.assertRaises(ValueError):
                per_course(3, n)
        for total in (None, -1, float("nan")):
            with self.assertRaises(ValueError):
                per_course(total, 2)

    def test_standardization_preserves_order_and_zero(self):
        probe = dict(zip(COLUMNS, range(8)))
        self.assertEqual(standardize_probe(probe, [2]*8, [2]*8), (-1, -.5, 0, .5, 1, 1.5, 2, 2.5))

    def test_refuse_bad_shapes_units_missing_nonfinite_and_negative(self):
        probe = dict.fromkeys(COLUMNS, 0)
        invalid = [dict(reversed(probe.items())), observe()["counts"], {}, probe | {"reply": 0}]
        for value in (None, -1, True, float("nan"), float("inf"), 10**500):
            invalid.append(probe | {COLUMNS[0]: value})
        for bad in invalid:
            with self.assertRaises(ValueError):
                standardize_probe(bad, [1]*8, [1]*8)
        for scale in [[1]*7, [0]*8, [-1]*8, [None]*8, [float("inf")]*8]:
            with self.assertRaises(ValueError):
                standardize_probe(probe, [1]*8, scale)
