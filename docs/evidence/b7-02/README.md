# B7-02 local service and history evidence

**Verified locally in Prompt 36, 22 December 2026.** Owner acceptance
covers P7-03, P7-04 and B7-02 within their synthetic foundation scope only.

**21 December 2026 baseline.** Prompt 35 verified [P7-01, P7-02 and B7-01](../b7-01/README.md)
within their synthetic local scope. [P7-03, P7-04 and B7-02](../../06_TASK_TRACKER.md#3-baseline-summary)
were In Review for foundations only. The tracker had 36 Verified, 4 In Review,
2 Blocked and 10 Not Started of 52. The 29 execution units comprise 21 complete,
2 partially accepted, 1 In Review and 5 Not Started.

## P7-03 service

Implemented and checked the [authenticated local contract](../../P7-03_SERVICE_CONTRACT.md)
before adding persistence. The first loopback check on a covered empty
class returned `incompatible_data` and `native_units`. The finalized v1
identifier distinguishes the rejected initial ANN from its academic
preprocessing version. Neither runs. The [service](../../../ml/service.py)
checks named descriptive counts and coverage. The
[trusted adapter](../../../functions/engagement_service.js) verifies
the signed reply against the job, versions and Python aggregate.
No Firebase ID token, UID, account logins, raw event or grade goes into
the HTTP request. No service secret appears in logs or the workspace.

| Scenario | Observation |
|---|---|
| [FastAPI tests](../../../ml/test_service.py) | Missing, stale, future, duplicate and incorrect service credentials were rejected. Reusing a nonce returned 409. A fresh request succeeded. Non-loopback origin, wrong content type, invalid UTF-8, duplicate fields, oversize and schema errors failed. |
| Data contract | Negative, Boolean, fractional, nonfinite, missing, excessive and inconsistent counts failed. The worker refused unknown model and schema versions, the preprocessing ID as a model ID, login in class scope and future or empty windows. |
| Actual sources | A confirmed class view and a covered empty window both returned incompatible native units. Missing marker and 201 documents yielded insufficient coverage. An altered event version yielded incompatible source integrity. Only covered zeros remained zero. |
| Transport | Wrong key, 100 ms injected timeout, disconnect, HTTP 503, bad proof, incorrect request or version, unexpected field, claimed prediction and contradictory status left zero rows. A clean retry created one. No synthetic label was used. |

## P7-04 history

The [private history library](../../../functions/engagement.js) implements
the unavailable subset only. See [integration scenarios](../../../tool/engagement_test.mjs)
and [selected test output](checks.txt).

| Scenario | Observation |
|---|---|
| Trusted access | Unauthenticated and invalid tokens, ordinary students, foreign owners and a learner with educator rights elsewhere were denied. The server rejected UID overrides and other caller-supplied inputs. A class owner could not use a different roster or cursor. |
| Revocation | Changed live educator claim, inactive profile, removed staff or learner, misbound membership, disabled learner, missing educator capability, inactive learner grant and archive blocked protected access. Changing the coverage marker or revoking the grant during the call prevented a write. |
| Direct backend | Both learner and owner received HTTP 403 for get, list, collection group, create, edit and delete through Firestore REST. All 12 attempts failed. Existing default-deny Rules were sufficient. |
| Persistence | Three pairs of concurrent checks each returned one identical committed result per window. An explicit retry preserved the first record. The row preserved class, subject, enrollment window, snapshot reference, model and feature versions, reason and server creation time. History omitted the UID and snapshot reference. Unknown stored version failed closed. |
| History | Thirteen windows returned newest first as pages of 12 and 1. A second class for the same learner returned no rows. Removal blocked the next page. A fresh Node process with its own Admin connection read the committed result after FastAPI stopped. A new check during outage failed without writing. |

**Concurrency correction.** The first run with the fresh-process test
passed 21/22. The concurrent retry failed during history validation.
A commit can follow the roster read but precede the record read. Comparing
creation time against the earlier roster timestamp rejected that valid
record. The [reader](../../../functions/engagement.js) now checks the
record's own read timestamp. The expanded rerun passed 22/22.

## Reproduce from the Flutter checkout

Use Python 3.12 with [local dependencies](../../../ml/requirements-local.txt),
Node 24, existing Functions dependencies, Flutter, PowerShell 7 and the
existing Firebase CLI and Java emulator toolchain. Use the project's
isolated Windows runner with its reserved ports free. It uses demo-upcycle,
synthesizes identities and events, starts FastAPI on ephemeral loopback
and discards the emulator state. Do not import a dataset or model bundle.

```powershell
python -E -B -m unittest -v ml.test_features ml.test_service
./tool/b501_local.ps1 -Suite b702
flutter.bat analyze --no-pub
flutter.bat test --no-pub -r expanded
flutter.bat test --no-pub -r expanded --dart-define=UPCYCLE_FIREBASE_ENV=demo test/public_demo_test.dart
```

The Python run passed 21/21 including 15 existing and 6 service tests.
The final emulator run passed 22/22 including 10 B7-02 scenarios and the 12 existing learning regressions with
the B7-01 probes. Analysis found no issues. Flutter passed 172/172 and
the separate demo configuration passed 5/5. Do not combine overlapping
runs. Windows needed access to the SDK lock and listener safety check.
The Functions SDK warning recurred. No SDK upgrade or legacy force-exit
change.

## Blocked portions

The [accepted B7-01 limitations](../b7-01/README.md) remain in force.
No academic review was repeated. No transfer, representative evaluation,
label validity, coverage threshold, accuracy, training or calibration
claim follows from these tests. OPEN-011 and OPEN-012 block real activity,
validated inference, prediction timestamps and classified history.
No student labels, automatic grading or intervention. No B7-03.
OPEN-003 and separate hosting authorization, hosted index enforcement,
durable storage across emulator restarts, physical device and browser
verification remain outside this evidence. No app or demo deployment.
Preserve OPEN-007, OPEN-010, ML-11 deferral, TD-002, TD-003, account and
managed deletion, retention, Android media checks and earlier release gates.
