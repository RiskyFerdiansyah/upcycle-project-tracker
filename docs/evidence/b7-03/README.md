# B7-03 educator analytics and review evidence

**22 December 2026. Verified locally.** Prompt 37 accepted P7-05,
P7-06 and B7-03 and closed Phase 7 for synthetic local foundations only.
The [tracker](../../06_TASK_TRACKER.md#3-baseline-summary) counts 40/52
verified tasks and 23/29 completed units. [Operational V0.4 is Blocked](../../B7-03_READINESS.md).

## P7-05

Implemented the class and individual [views](../../../lib/features/education/presentation/analytics_screen.dart)
before the breakdown and check-in guidance. The first five focused
domain and widget checks passed. The [Education callable](../../../functions/analytics.js)
reuses [class authorization](../../../functions/engagement_access.js),
[Python aggregation](../../../ml/features.py), the [signed FastAPI adapter](../../../functions/engagement_service.js)
and [private history](../../../functions/engagement.js). Only the isolated
b703 and b703chrome suites expose the two analytics reads. There is no
client model, direct Firestore grant or prediction endpoint.

- Verify a current, revocation-checked educator token and live Auth record,
  active synthetic grant, active profile, owner role and class membership.
  Resolve the learner by class-bound roster ID and verify the active
  student account, grant and membership. A denied or inconsistent roster
  fails closed. The learner read rechecks access after the worker finishes.
- Query the entire active roster with a 201st-document sentinel. The
  200-person cap is a local implementation choice, independent of the
  existing 200-event cap per learner. No partial class total above it.
  The three-person Chrome fixture does not validate operation at capacity.
- Each [v1](../../P7-01_FEATURE_CONTRACT.md) period starts at enrollment
  and ends at an exclusive server cutoff. The class shares one end.
  Per-learner refresh uses its own new end. Display UTC to seconds.
  Exclude account logins, raw source records, grades, private content,
  UIDs and feature references. No cache is used to override denial.
- The signed check runs only for an individual read. It cannot classify
  anyone. The UI distinguishes unavailable service, incompatible inputs
  and insufficient data. Saved checks show their own windows, rejected
  candidate version and record times, newest first with scoped cursors.
  Reading never saves a check. The Chrome fixture created one legitimate
  unavailable result via B7-02 before loading the screen.

## P7-06

The [activity breakdown](../../../lib/features/education/presentation/activity_breakdown.dart)
shows seven occurrence counts as text and bars scaled to the largest
visible count. These are descriptive units. Each class total sums only
known counts for that event and shows the contributing learner denominator.
All missing gives unavailable. Only complete coverage can count someone
in the zero-activity group. Alphabetical drill-down avoids ranking.
Check-in guidance asks the educator to check access, work offered and gaps
privately. There is no grade action, notification, automated intervention
or learner classification.

## Verification

| Check | Observed result |
|---|---|
| Python | 21/21, including 15 feature and 6 FastAPI checks. No academic model run. |
| Firebase and service | 26/26, comprising 4 [new scenarios](../../../tool/analytics_test.mjs), 10 B7-02 cases and 12 learning regressions with the feature probes. Covered zero, one view and missing marker produced 0, 1 and null. A damaged event stayed unavailable. The saved check survived a new missing marker without another write. A simulated worker startup failure returned the service error state. |
| Authorization | Anonymous, learner, unrelated educator and dual-role learner requests denied. Cross-class member lookup, extra fields and invalid cursors rejected. Claim, grant, archive and removal checks passed. The B7-02 suite repeated direct Firestore denials, scoped history and service outage tests. |
| Flutter | 41/41 focused checks including seven [analytics cases](../../../test/analytics_test.dart). Covered loading, empty, permission loss, retry, service failure, contradictory responses, nulls, 320 px at 1.6× text and 1200 px. Analysis found no issues. Full run 179/179 including Community and Education. Demo configuration 5/5. The focused and full runs overlap. |
| Correction | The first expanded focused run failed two checks. One matcher included seven new denominator captions. The new control also pushed Class codes out of the existing test viewport. Matched the exact summary and moved the shortcut to the class app bar. Fixed analyzer findings and reran the checks. |

### Chrome workflow

[Workflow source](../../../tool/analytics_journey.mjs) and [selected output](checks.txt).

1. Teaching → Analytics opened the [class summary](01-class.png). Two
   of three learners had full coverage. One recorded a thread, another
   had covered zeros, and the third lacked an enrollment marker.
2. At 390 px, [individual activity](02-learner.png) separated the recorded
   event and human review prompt from [model availability and saved history](03-history.png).
   The [missing coverage view](04-missing.png) showed unavailable counts.
3. [Revocation](05-revoked.png) removed learner details on refresh. A
   student direct link redirected to Community. [My progress](06-student.png)
   remained descriptive with no educator controls or compatibility history.
   No production traffic, hosted data, deployment or demo modification.

### Reproduction

Run in PowerShell 7 from the Flutter checkout. Use the existing Firebase
and Java tools, Chrome, Node 24, Python 3.12 with the [local pins](../../../ml/requirements-local.txt)
and the Flutter SDK. Keep reserved loopback ports free. Run the emulator
commands one at a time. The runner copies only the synthetic aggregation
and worker modules into its temporary emulator checkout. No model,
academic dataset or imported emulator state is required.

```powershell
python -E -B -m unittest -v ml.test_features ml.test_service
./tool/b501_local.ps1 -Suite b703
flutter.bat test --no-pub -r expanded test/analytics_test.dart test/learning_test.dart test/education_test.dart test/routing_session_test.dart test/workspace_access_test.dart
flutter.bat analyze --no-pub
flutter.bat test --no-pub -r expanded
flutter.bat test --no-pub -r expanded --dart-define=UPCYCLE_FIREBASE_ENV=demo test/public_demo_test.dart
flutter.bat build web --no-pub --no-web-resources-cdn --output .dart_tool/b703/web --dart-define=UPCYCLE_FIREBASE_ENV=emulator --dart-define=UPCYCLE_FIREBASE_AUTH_PORT=39099 --dart-define=UPCYCLE_FIREBASE_FIRESTORE_PORT=38080 --dart-define=UPCYCLE_FIREBASE_STORAGE_PORT=39199 --dart-define=UPCYCLE_FIREBASE_FUNCTIONS_PORT=35001 --no-wasm-dry-run
./tool/b501_local.ps1 -Suite b703chrome
```

The Functions SDK warning recurred. TD-002 and TD-003 remain open.
No native, hosted, representative, production or Phase 8 claim.
