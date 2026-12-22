# B6-02 assignments and submission evidence

**21 December 2026. Verified locally.** Prompt 32 accepted P6-03,
P6-04 and B6-02 with provisional local choices. The
[tracker](../../06_TASK_TRACKER.md#3-baseline-summary) now counts
29/52 verified tasks and 18/29 completed units. The original evidence
below records Prompt 31. [B6-03](../b6-03/README.md) subsequently
replaced fixture-only revision permission with educator action.
Standalone resources remain P6-07 in B6-04.

## P6-03 assignment management and linking

The initial three focused scenarios passed before the submission
implementation. All nine final assignment cases ran in the combined
suite. See [selected output](checks.txt). Scope covers EDU-04–05,
PRJ-09, T-SEC-04 and the project portion of T-EDU-02.

- The learner received 403 for assignment creation and draft detail.
  A draft was absent from the learner list. A forged creator, quiz type,
  blank instructions, expired deadline, invalid objectives, rubric or
  requirements failed validation. Replaying creation returned one ID.
  Concurrent edits at revision 1 produced 200 and 409. Revision 1 could
  no longer publish. The published revision rejected edits.
- Original, attributed remake and open variants accepted matching owner
  projects. Mismatched origins, another account's project, another
  educator's class, unauthorized roles, closed assignments and stale revisions
  failed. Linking shared no working content with staff or peers. A project
  with publication history was ineligible. Both standalone deletion paths
  and the Community publication guard denied linked work. Two assignments
  contending for the same versioned draft returned 200 and 409.
- Thirteen published assignments paged 12 + 1 without overlap. A removed
  member lost list and detail access. Archived classes preserved authorized
  reads and refused new assignments. Project pages may contain fewer
  matching results after filtering. The cursor advances across the source page.

## P6-04 submission snapshots

The next four focused scenarios passed with the three earlier cases.
The final suite added concurrent reservation and large content. Scope
covers EDU-06, NFR-01–04 and the version history portion of T-EDU-02.

- Stale project or assignment revisions, a mismatched digest, a grade
  field, expiry and closure could not create a version. Two concurrent
  confirmations returned the same receipt and one immutable version.
  A normal second submission failed. Only a protected fixture set
  `revision_required`. The unchanged revision was rejected. A newer
  project revision created v2. The student and owner both read [2, 1],
  with the original attribution and v1 matching its preview.
- Revoked grant, removed member, foreign staff, peer learner and direct
  Rules requests failed. Direct writes to briefs, links, heads, versions,
  parts, assessments and activity logs returned 403. Archived history
  remained readable. Corrupting a server fixture part prevented reading
  the snapshot. The 240-row Unicode project returned 1,164,956 projected
  bytes in six parts with the final step intact. No private note crossed.
- The [v1 contract](../../P6-09_EVENT_CONTRACT.md) preceded this producer.
  Two versions yielded two distinct server-derived keys. Tests matched
  field allowlist, occurrence, subject, class, times and ID. Rejected
  confirmations wrote no event. No real engagement collection or predictions.

## Chrome 159.0.8154.59

1. Aina opened a class in Teaching, checked its empty list, created
   [Tin planter](01-brief.png), saved a private draft and
   [published it](02-published.png). The queue was empty.
2. In a new browser session Sam opened the [brief](03-student.png) at
   390 × 844. The learner had no edit or close buttons. He linked his
   private Herb pot, inspected the [preview](04-preview.png), confirmed
   the [receipt](05-receipt.png) and opened the protected private project.
3. The fixture changed the working title and incremented its revision.
   In a fresh session the [educator history](06-history.png) still
   displayed Herb pot. Sam could see both his changed project and the
   original snapshot. Removing him from this class while he still belonged
   to another [cleared the open view](07-removed.png). One committed
   version and one synthetic event remained.
4. Auth, database and callable operations used loopback. Static SDK
   requests were allowed. No unexpected origins, captured exceptions or
   direct Storage requests. The phone layout was a Chrome viewport.
   Persistence covers fresh sessions against the running emulators,
   without database export or production service activation.

## Verification and release limits

The analyzer was clean. Focused 46/46, standard 160/160, shuffled
160/160 for each of seeds 12345 and 103, demo 5/5 and the local web
build passed. The first combined run rejected the b602 name in the
legacy publication setup hook. Its ten affected cases did not run.
Adding the named suite to that hook kept all loopback restrictions.
The clean rerun passed 100/100 across groups of 13, 9, 12, 9 and 57. Flutter cohorts overlap. Earlier analyzer style diagnostics
were corrected before the final run. TD-002 remains open because only
the legacy 57-test group uses forced process exit. TD-003 is the CLI
warning for firebase-functions 7.4.0. No dependency upgrade.

Draft editing, UTC deadlines without exceptions, reservation of one
project, text-only criteria, exclusion of media and fixture-only revision
requests are local choices pending review. The UI rechecks the deadline
on read and the server enforces it on submission. Refresh to see changes
made by a different account. No operational revision request, scoring,
assessment, consent, publication of student work or resource library.
OPEN-007, OPEN-010, OPEN-011, OPEN-012, deletion, manual Android media,
owner Chrome, hosted index, contention, token, quota, V0.1 and V0.2 gates
remain unchanged. No deployment or real data.

## Implementation and reproduction

- [Trusted assignment commands](../../../functions/assignments.js),
  [submission transactions](../../../functions/submissions.js),
  functions/education.js, functions/index.js, functions/publication.js
  and firestore.rules. No new direct class access.
- [Education feature](../../../lib/features/education/) includes typed
  models and commands, Riverpod state, form, screens, dashboard and
  submission panels. Integration touches lib/app/router.dart,
  lib/app/destinations.dart and lib/screens/project/private_project_screen.dart.
  The existing DatabaseHelper signal and scoped callable transport are reused.
- [Flutter tests](../../../test/assignment_test.dart), [backend tests](../../../tool/assignment_test.mjs),
  [fixtures](../../../tool/assignment_fixtures.mjs), [browser journey](../../../tool/assignment_journey.mjs),
  tool/database_web_smoke.mjs, tool/publication_lifecycle.mjs and tool/b501_local.ps1. The master records
  are in docs/01–08, P6-09_EVENT_CONTRACT.md, AGENTS.md, README.md and CHANGELOG.md.

Use PowerShell 7 and [the existing local prerequisites](../../B5-01_EVIDENCE.md#repeatable-checks).
Run from the Flutter checkout. The b602 suite includes the focused backend
cases. The shorter standalone option is `./tool/b501_local.ps1 -Suite assignments`.
Do not run two emulator suites simultaneously.

```powershell
flutter.bat test --no-pub -r expanded test/assignment_test.dart test/education_test.dart test/workspace_access_test.dart test/routing_session_test.dart test/firestore_database_helper_test.dart
flutter.bat analyze --no-pub
flutter.bat test --no-pub -r expanded
flutter.bat test --no-pub -r expanded --test-randomize-ordering-seed=12345
flutter.bat test --no-pub -r expanded --test-randomize-ordering-seed=103
flutter.bat test --no-pub -r expanded --dart-define=UPCYCLE_FIREBASE_ENV=demo test/public_demo_test.dart
./tool/b501_local.ps1 -Suite b602
flutter.bat build web --no-pub --no-web-resources-cdn --output .dart_tool/b602/web --dart-define=UPCYCLE_FIREBASE_ENV=emulator --dart-define=UPCYCLE_FIREBASE_AUTH_PORT=39099 --dart-define=UPCYCLE_FIREBASE_FIRESTORE_PORT=38080 --dart-define=UPCYCLE_FIREBASE_STORAGE_PORT=39199 --dart-define=UPCYCLE_FIREBASE_FUNCTIONS_PORT=35001 --no-wasm-dry-run
./tool/b501_local.ps1 -Suite b602chrome
```
