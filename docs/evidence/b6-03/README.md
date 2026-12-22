# B6-03 assessment and publication consent

**21 December 2026 · Verified locally.** Prompt 33 accepted P6-05,
P6-06 and B6-03 with provisional local assessment and consent policies.
The tracker now counts 31/52 tasks and 19/29 units. The original
Prompt 32 evidence follows.
Prompt 32 verified P6-03, P6-04 and B6-02 for synthetic local use with
the provisional [B6-02 choices](../b6-02/README.md). The
[tracker](../../06_TASK_TRACKER.md#3-baseline-summary) counts 29/52
tasks and 18/29 units. B6-04 has not started.

## P6-05 · Assessment and feedback

EDU-07, PRJ-09 and the remaining T-EDU-02 workflow run through Teaching
and Learning on the existing assignment route. Riverpod scopes typed
repository calls to the account, class, assignment and selected version.
The DatabaseHelper access signal refreshes protected views. Trusted
callables recheck authority on every command.

- The educator must own the class and assignment and have an active account,
  grant, educator membership and verified token and live claims. The server
  resolves a single student from the class queue. The student can only request
  their own saved version. A peer, another teacher, an incorrect class,
  a removed student and a teacher with a revoked claim received 403 on the
  protected operations tested. Direct reads, writes and deletes of protected
  results, decisions and audit records were denied.
- Invalid scores, extra grade or student fields and empty or oversize feedback
  returned 400. A stale assignment or project revision returned 409.
  Concurrent grade and revision requests returned 200 and 409. One assessment
  committed. The version document and all captured part bytes stayed identical.
  Release, submission status, signals and audit commit together.
- A feedback-only request by the class educator opened a second submission.
  The assignment regression now uses that ordinary command. A simulated
  orphan return flag failed preview. A mismatched release digest failed
  confirmation. Neither created v2. In the valid flow the original evidence
  and feedback survived. Marking v1 after v2 returned 409. After assignment
  closure a new request failed while an 8/10 grade on v2 succeeded.
- [OPEN-010](../../07_DECISION_LOG.md) remains unresolved. For local trials
  only the educator awards integer points from zero to a chosen maximum
  of 1–100 per fixed criterion and must supply feedback. Sum the points.
  One release per version, with no threshold, automatic grading, override,
  appeal or late exception. A return requires an open assignment and a
  newer project revision before the deadline. A grade requires an active
  class even after assignment closure.

## P6-06 · Publication permission and privacy

EDU-08, COM-05, COM-10, NFR-01–02 and T-EDU-03 use the existing P5-03
Community command. OPEN-009 requires separate educator approval and
student consent on one completed reviewed version. The synthetic trial
uses the latest graded original. Remake publication remains restricted.

- The server checks the class, membership, submitter, linked project, version,
  project revision, digest and educator. Approval and opt-in check the working
  evidence against the submission. The preview and both publish transactions
  repeat the checks. Publication also requires confirmation of the exact preview.
  The decision revision participates in its digest. No project fixture grant
  can authorize publication of linked work.
- Approval alone failed preview. Concurrent approvals produced one 200
  and one 409. A v1 decision could not authorize v2. Edited project bytes,
  a new revision, a revoked educator claim, membership removal and an
  archived class blocked sharing. A withdrawn preview returned 403 and
  stayed invalid after renewed consent (409).
- The Community reader could see the tutorial step “Prepare tin”. Checks
  of the public head, version, chunks and reader response excluded account,
  assignment and class IDs, the rubric and feedback, grading and consent fields
  and the private bio. Withdrawal archived the head and private link and
  changed the public detail response to 404. The version, release and audit
  survived. Simultaneous withdrawal and revocation returned 200 and 409,
  incremented both live revisions once and added one termination audit.
- Removed students lose class reads and new sharing. A narrow owner action
  on the private project still permits withdrawal with the matching decision
  revision. Another account received 403 and replay returned 409. Existing
  distributed copies cannot be recalled. No new engagement emitter was added.
  The [P6-09 contract](../../P6-09_EVENT_CONTRACT.md) counts only one
  synthetic submission event per committed version.

## Verification

See [selected output](checks.txt). The initial four assessment cases passed
before sharing. The final combined emulator suite included all eleven B6-03
tests. No result from the preliminary run is added to the totals.

| Check | Result |
|---|---|
| Flutter analyzer and focused tests | No issues, 51/51 passed |
| Full regression and shuffled seeds 12345 and 103 | 165/165 passed in each run |
| Demo profile | 5/5 passed |
| Loopback Auth, Firestore, Functions and Storage | 111/111 passed across groups of 13, 9, 11, 12, 9 and 57 |
| Chrome | Chrome 159 passed across three sessions with no browser errors or blocked origins |

The setup used protected synthetic access grants, a submitted Herb pot
project and two generated images selected through the student's callable.
No project publication grant was created.

1. Aina [released 3/5 and 5/5](01-grade.png) with “Good reuse. Reinforce
   the base.” in Teaching, then [approved v1](02-approval.png). No consent
   or public link existed at that point.
2. In a new 390-pixel-wide Learning session Sam [read the result](03-result.png)
   without grading or approval controls. [Explicit opt-in](04-consent.png)
   still left the project private. Sam confirmed the [two-photo preview](05-preview.png)
   and [published v1](06-published.png) using the synthetic local publisher.
3. In a fresh session Sam [withdrew consent](07-withdrawn.png). Both the
   public head and private link were archived. The 8/10 result remained,
   with exactly one synthetic `assignment_submitted` event. Chrome counted
   18 Auth, 17 Firestore, 55 Functions, 12 static SDK and zero direct Storage
   requests. Persistence here spans browser sessions on running emulators.

The first capture resized the viewport and lost the expanded version.
The harness now checks the expected control before capture at a stable
size. A build without the local publication flag correctly kept the
publisher unavailable. The recipe below enables the ordinary local
publisher only for this synthetic run.

No production activation, public demo change, real engagement, ML,
new retention rule or release approval. Native and hosted verification
remain open. Preserve OPEN-007, OPEN-010, OPEN-011, OPEN-012, account
and managed deletion, manual release gates and all prior debt. TD-002
still requires forced exit for the legacy 57-test group. TD-003 remains
the CLI warning for firebase-functions 7.4.0.

## Reproduction

Use PowerShell 7 in the Flutter checkout with existing dependencies.
Run suites sequentially on the isolated demo-upcycle loopback ports.
The shorter backend command is `./tool/b501_local.ps1 -Suite assessment`.

```powershell
flutter.bat test --no-pub -r expanded test/assessment_test.dart test/assignment_test.dart test/education_test.dart test/workspace_access_test.dart test/routing_session_test.dart test/firestore_database_helper_test.dart
flutter.bat analyze --no-pub
flutter.bat test --no-pub -r expanded
flutter.bat test --no-pub -r expanded --test-randomize-ordering-seed=12345
flutter.bat test --no-pub -r expanded --test-randomize-ordering-seed=103
flutter.bat test --no-pub -r expanded --dart-define=UPCYCLE_FIREBASE_ENV=demo test/public_demo_test.dart
./tool/b501_local.ps1 -Suite b603
flutter.bat build web --no-pub --no-web-resources-cdn --output .dart_tool/b603/web --dart-define=UPCYCLE_FIREBASE_ENV=emulator --dart-define=UPCYCLE_FIREBASE_AUTH_PORT=39099 --dart-define=UPCYCLE_FIREBASE_FIRESTORE_PORT=38080 --dart-define=UPCYCLE_FIREBASE_STORAGE_PORT=39199 --dart-define=UPCYCLE_FIREBASE_FUNCTIONS_PORT=35001 --no-wasm-dry-run --dart-define=UPCYCLE_LOCAL_PUBLICATION=true
./tool/b501_local.ps1 -Suite b603chrome
```
