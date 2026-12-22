# B6-04 learning activities and descriptive progress

**Prompt 34 · Verified locally on 21 December 2026.** The owner accepted
P6-07, P6-08, P6-09 and B6-04 for protected synthetic use, closing local
Phase 6 at 34/52 tasks and 20/29 units. Resource, attendance, discussion
and quiz policies remain provisional. All release and privacy gates stand.

**Prompt 33 submission history.** P6-07, P6-08, P6-09 and the local
V0.3 review await owner acceptance. Prompt 33 verified P6-05, P6-06
and B6-03 with provisional local assessment and consent policies.
The [tracker](../../06_TASK_TRACKER.md#3-baseline-summary) counts 31/52
tasks and 19/29 completed units. Phase 7 has no authorization.

## V0.3 scope and prerequisites

The authorized synthetic flow spans [B6-01](../b6-01/README.md)
for class ownership, enrollment, dual roles and revocation,
[B6-02](../b6-02/README.md) for project linking and immutable submissions,
and [B6-03](../b6-03/README.md) for assessment, optional publication and
withdrawal. The combined backend run repeats all three suites. The new
Chrome journey uses a class, enrollment, assignment and immutable version
created through the ordinary synthetic commands. Protected grants supply
the local identities. No real student records, labels or predictions.

## P6-07 · EDU-09–11 and ML-01

The first five backend cases passed before quizzes. The final group also
covers bounded pagination, cross-class summaries and archived history.

- Class owners share plain-text files up to 64 KiB with title, description,
  byte count and revision. Firestore commits the payload and metadata
  together. Students can preview or explicitly receive the file.
  Non-owner creation, stale removal, oversized UTF-8, direct file access
  and access after removal failed. Thirteen records paged 12 + 1 without
  overlap. An acknowledgement for the wrong class returned 403.
- Only educators can open, mark, correct or close sessions. Membership
  and protected grants are checked for the target student. Competing
  first marks returned 200 and 409. A correction to excused kept one
  occurrence. A classmate saw an unmarked personal status and no roster.
  Closing stopped further marking. Student direct document access failed.
- Members can post and withdraw their own content. Teacher-only locking
  rejected a learner. A peer could withdraw their reply and could not
  hide the author's thread. Removed content was replaced by a placeholder.
  A locked discussion rejected further replies. An archived class
  rejected new activity.
- A revoked teacher claim blocked changes. Removing a learner denied
  all three lists, pending download confirmation and personal progress.
  An access update cleared previously visible content in the widget test.

## P6-08 · EDU-12 and ML-01

The next run passed eight cases including all five earlier cases.
The [decision log](../../07_DECISION_LOG.md) records the provisional
OPEN-010 policy. Only drafts are editable. Each has 1–10 questions,
2–4 distinct choices per question, one correct choice and an integer
weight of 1–100. Exact matches earn the weight. No partial credit,
pass threshold, overrides or effect on assignment grades.

- Students could not see drafts, use another class, supply scores or
  read keys. Reducing the question count removed the obsolete draft key.
  A stale publication returned 409. Published questions were fixed.
- Concurrent starts created one resumable attempt. Saved answers and
  their revision survived reload. A stale save, unanswered submission,
  invalid option and forged score failed. Two simultaneous submissions
  returned 200 and 409. One result of 3/5 and two distinct events
  survived. Another learner saw no attempt. The teacher saw one score.
- Closure and role loss stopped submissions. An unfinished attempt had
  no score or completion event. Archive blocked new attempts.

## P6-09 · EDU-13, ML-01, NFR-02 and NFR-09

The [v1 contract](../../P6-09_EVENT_CONTRACT.md) describes all eight
dimensions and their authority. There is no raw ingestion endpoint.
Server transactions create records alongside source changes or consumed
receipts. The suite recomputed all eight event identifiers and checked
timestamps, exact fields, opaque references and account/class scope.
Malformed versions, identities, source references, timestamps, unknown
events and added text failed validation. Both roles were denied direct
GET, PATCH and DELETE on an actual record. Two parallel confirmations
of the same transfer yielded one download.

A test class recorded one each of class_view, attendance_recorded,
resource_download, assignment_submitted, forum_created, quiz_attempted
and quiz_completed. A separate account-scoped login had no class ID.
Reading the projection again left it unchanged. An unconfirmed view,
failed or abandoned transfer, expired receipt, reply, repeated login
notification and attendance correction created no extra occurrence.

The class summary only reads the caller's records. A second class with
coverage returned zero downloads. Unknown login coverage, missing
enrollment coverage, an extra field on a stored event and 201 records
in a scope gave unavailable results. The overflow check used isolated
boundary fixtures. Those rows were never included in Chrome evidence.
Account-wide password logins use Auth time with second precision.
Two sign-ins in the same second may coalesce. Views and downloads are
lower-trust confirmations. They establish neither attention nor storage
on disk. Project milestones and remakes have no approved v1 event.

## Verification

[Selected output](checks.txt) contains the final analyzer, Flutter, backend
and browser results. Preliminary runs are excluded from the totals.

| Check | Result |
|---|---|
| Analyzer and focused Flutter tests | No issues, 58/58 passed including seven new narrow-layout widget tests |
| Full Flutter regression | 172/172 passed in normal order, 172/172 with seed 12345 and 172/172 with seed 103 |
| Demo compatibility | 5/5 passed with the demo profile |
| Firebase emulators | 123/123 passed across groups of 13, 9, 11, 12, 12, 9 and 57 |
| Chrome | Chrome 159 passed in four fresh sessions, with no browser errors or blocked origins |

The initial combined command passed the first six groups (66 tests)
and 47/57 in the last group. A before-hook in publication_lifecycle.mjs
rejected the new suite name before ten cases could run. Registered
b604 beside the existing suite names. No port, project or runtime gate
changed. Reran the whole final group with
`./tool/b501_local.ps1 -Suite b604 -LegacyOnly`. All 57 passed. The
reported 123 counts the earlier 66 and that final 57 once.

1. Aina [uploaded Tin care](01-resource.png), verified an exact
   text round trip, [marked the roster](02-attendance.png) and
   [published Tin check](03-quiz.png).
2. At 390 pixels wide Sam opened the class from Learning, refreshed it,
   [confirmed the transfer](04-download.png), saw only his attendance,
   [started a thread and replied](05-thread.png), then
   [saved an answer](06-saved.png).
3. A fresh student session restored the answer and [scored 1/1](07-score.png).
   [My progress](08-progress.png) showed two account logins and one
   each of seven class signals. Refresh, reply, save and resume did
   not inflate the counts.
4. A fresh educator session [reviewed the saved score](09-review.png).
   Revoking the live educator claim and refreshing [cleared the result](10-revoked.png).
   Chrome recorded 24 Auth, 22 Firestore, 61 Functions and 16 local SDK
   requests. Text delivery required no direct Storage calls.

The counts apply to running local emulators. Native devices, hosted
indexes, production, broader retention and account and managed deletion
remain outside this review. OPEN-007, OPEN-010, OPEN-011 and OPEN-012
remain gated. TD-002 covers the required force-exit for the legacy group
of 57. TD-003 covers the firebase-functions 7.4.0 CLI warning. No new
hosted services, deployment or public demo change.

## Reproduction

Run from the Flutter checkout in PowerShell 7. Use existing dependencies
and the reserved demo-upcycle loopback ports. The focused backend option
is `./tool/b501_local.ps1 -Suite learning`. Run one emulator suite at a time.

```powershell
flutter.bat test --no-pub -r expanded test/learning_test.dart test/assessment_test.dart test/assignment_test.dart test/education_test.dart test/workspace_access_test.dart test/routing_session_test.dart test/firestore_database_helper_test.dart
flutter.bat analyze --no-pub
flutter.bat test --no-pub -r expanded
flutter.bat test --no-pub -r expanded --test-randomize-ordering-seed=12345
flutter.bat test --no-pub -r expanded --test-randomize-ordering-seed=103
flutter.bat test --no-pub -r expanded --dart-define=UPCYCLE_FIREBASE_ENV=demo test/public_demo_test.dart
./tool/b501_local.ps1 -Suite b604
flutter.bat build web --no-pub --no-web-resources-cdn --output .dart_tool/b604/web --dart-define=UPCYCLE_FIREBASE_ENV=emulator --dart-define=UPCYCLE_FIREBASE_AUTH_PORT=39099 --dart-define=UPCYCLE_FIREBASE_FIRESTORE_PORT=38080 --dart-define=UPCYCLE_FIREBASE_STORAGE_PORT=39199 --dart-define=UPCYCLE_FIREBASE_FUNCTIONS_PORT=35001 --no-wasm-dry-run
./tool/b501_local.ps1 -Suite b604chrome
```
