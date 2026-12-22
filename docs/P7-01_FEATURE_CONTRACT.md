# P7-01 · Upcycle feature contract v1

**Synthetic local use only.** [The implementation](../ml/features.py) consumes
[immutable v1 occurrences](P6-09_EVENT_CONTRACT.md). The current result is a
descriptive count and coverage reason per dimension. It never produces an
academic input row, label or score. The Flutter app, personal progress,
Community, Streamlit and public demo have no dependency on this module.

## Source and authority

The original [learner probe](../tool/feature_probe.mjs) reads a source in
the isolated b701, b702 and b703 suites. Its fixture rejects another project or non-loopback
hosts. Resolve the learner from a verified, revocation-checked Auth token.
Check active profile, protected synthetic grant, active class and active v1
student membership bound to the same UID and class in the read transaction.
Reject the class owner and any non-member. The reader has no target UID
argument. Access to another class or a removed membership never returns even
account totals. This test path does not authorize any new client access.
The separate [B7-02 backend](P7-03_SERVICE_CONTRACT.md) uses the same
class projection only after educator and roster verification. It never
requests account sessions.
The [B7-03 educator view](evidence/b7-03/README.md) reuses these checks
for a common class cutoff, retaining each learner's own enrollment start
and the coverage denominator for each event type.

Read the full matching history up to 201 documents **per scope**. Query by
subject plus login type for the account, or subject plus class ID for a
class. Filtering by date, dropping duplicates or paging before the limit
could hide missing history. At 201 return overflow and null counts for the
whole affected scope. Do not combine the first 200 or extrapolate. Another
scope can still be used independently. This is a capacity limit, never an
engagement threshold. It biases an evaluation toward less active histories
if affected subjects are silently removed.

The trusted reader validates shape before passing an in-memory projection
to the pure Python function. Require exact integer versions 1, allowed
fields, UID and class, an opaque SHA-256 source digest as emitted today,
matching contract key and document ID and ordered timestamps. No content,
tokens, grades or outcome fields. Reject foreign identity or scope. A
malformed record or conflicting replay invalidates its scope. Identical
replays count once. Hash checks protect identity consistency. Only the
trusted transaction and writer establish authorization and provenance.

## Window and missingness

Input times are UTC pairs of epoch seconds and nanoseconds. Require
`start < end <= snapshot`. Count by occurrence in **[start, end)** with
receipt and commit in order, strictly before the cutoff. An in-window event
committed at or beyond the cutoff makes that signal unavailable. Do not
backdate evidence or inspect a later quiz state to infer an earlier event.
The emulator exercises enrollment to snapshot for class events and token
authentication time to snapshot separately for account events. These are
explicit fixture windows. The training interval remains unverified.

The result includes version `upcycle.descriptive.v1`, scope kind, window,
snapshot, ordered counts and coverage by event. Return no identifiers.
An active membership marker must cover the whole class window. A missing
or late marker, pre-enrollment commit, failed validation or overflow
prevents a class zero. A known gap supplied in `missing` suppresses that
dimension. Only `covered` permits a genuine zero recorded occurrences.
`observed_only` counts known account logins without asserting complete
capture. With no such observations login is null. Do not clone account
logins into classes. Missing history cannot establish inactivity.

The local `candidate_status` is `insufficient_data` for unavailable
coverage or an unobserved account window. Malformed sources, conflicting
replays and pre-enrollment history give `incompatible_data`. Even complete
native counts give `incompatible_data` because exposure and meaning do
not match the candidate. The aggregator never creates a prediction record.
B7-02 can retain a checked unavailable status without a prediction.

## Ordered correspondence and units

| Slot and academic field | V1 measurement | Boundary |
|---|---|---|
| 1 · average_login | Account login | Confirmed explicit password sessions only. Same-second sessions may coalesce. No attribution to a class. |
| 2 · no_of_viewed_courses | class_view | Repeated confirmed dashboard opens can concern a single class. Course breadth and academic counting rules are unknown. |
| 3 · no_of_attendance_taken | attendance_recorded | First roster decision per session. Present, absent and excused each count once. Corrections add nothing. No status or presence rate. |
| 4 · no_of_all_files_downloaded | resource_download | Confirmed transfer of a text resource. No proof of reading, studying, attention or saving. |
| 5 · no_of_assignments | assignment_submitted | Immutable versions, including resubmissions. No equivalence to distinct assigned or completed tasks. |
| 6 · no_of_forum_created | forum_created | Learner thread creation only. Replies and moderation contribute nothing. |
| 7 · no_of_quizzes_completed | quiz_completed | Accepted final responses only. A completion can have a start in a prior window. |
| 8 · no_of_quizzes_attempt | quiz_attempted | First accepted start, including unfinished attempts. Resumes add nothing. Local attempt policy changes exposure. |

The order follows the academic app even though the event vocabulary lists
starts first. Student project activity, reviews, quiz scores and publication
consent never replace a missing slot. Counts stay in native occurrence units.
Do not divide by class size, window length, available resources or an
assumed single course. For synthetic arithmetic checks only, a known total
divided by known positive course exposure yields a per-course average.
The [reference check](../ml/academic.py) requires all eight finite,
nonnegative academic averages in order, then applies the saved scaler
convention `(x - mean) / scale`. Missing values, invalid exposure, invalid
scales and reordered columns fail closed. It cannot establish equivalence of
upstream feature construction. No fitted statistics or model copied here.

See the [P7-02 comparison and evidence](evidence/b7-01/README.md). OPEN-011
and OPEN-012 retain all real-data, sufficiency and operational restrictions.
