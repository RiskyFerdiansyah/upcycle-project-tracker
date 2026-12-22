# B6-01 class enrollment and workspaces, 21 December 2026

**Verified locally.** Prompt 31 accepted P6-01, P6-02 and B6-01 on
2026-12-21. The [tracker](../../06_TASK_TRACKER.md#3-baseline-summary)
counts 27/52 tasks and 17/29 units. No deployment or real data.

## P6-09 prerequisite

The [v1 specification](../../P6-09_EVENT_CONTRACT.md) and two schema
tests precede the enrollment tests. Eight synthetic occurrence types
require a valid source, ordered timestamps and a stable key. A retry
keeps the key, while different subjects, classes and occurrences differ.
Unknown versions, extra fields and a class on login fail validation.
There is no emitter or ingestion path. Full P6-09 remains Not Started.

## P6-01 authorization and transactions

Eleven Education scenarios plus two contract checks passed on isolated
Auth, Firestore, Storage and Functions emulators. T-EDU-01, T-SEC-04,
EDU-02–03, ACC-05–06 and ACC-08 use fresh synthetic accounts.

- Signed-out create returned 401. An unregistered account could not redeem.
  A learner could not create a class or supply an educator role. Losing
  the protected grant, active profile or live claim denied management.
  An incompatible applicant grant and a suspended issuer each left both
  credential types at zero uses, with no membership, pointer or count.
- The same create request returned the same class. Foreign edit returned
  403 and stale revision returned 409. Deleting an unused class cleared
  its membership and pointer. Issuance permanently closes that delete path.
- Two simultaneous joins by one learner returned 200 and 409. Two other
  learners contested the last seat and got 200 and 400. The final code
  had two uses, two students and two redemption audits. No raw credential
  was in the stored code or audit. Issuance replay returned 409.
- A seven-day invitation refused another account. Two simultaneous
  attempts by its recipient gave one success and one rejection. Further
  replay, tampering, expiry, revocation and foreign revocation failed.
  The eleventh invalid join in a minute returned 429 without blocking a peer.
- A dual-role account saw two classes as learner and its own class as
  educator. A wrong-role detail request, foreign roster, archive, issuance
  and cross-class removal all failed. Removal blocked re-entry and preserved
  the second class. Archive kept authorized history, blocked edit and
  both join modes and denied a revoked learner. Thirteen classes paged 12 + 1.
- Rules allowed the caller's own private signal, denied its mutation and
  denied collection scans and direct access to peers, classes, credentials,
  membership, audit, limits, receipts, learning events and predictions.
  The server reported zero activity logs.

## P6-02 dashboards and navigation

Chrome 159.0.8154.59 ran the Flutter web build with fresh synthetic
accounts. T-EDU-01, EDU-01 and ACC-07–08 covered the following paths.

1. Aina opened Teaching, created [Tin garden lab](01-class.png) and issued
   a [class code](02-code-status.png) and [invitation](03-invitation-status.png).
   The runner used both credentials in memory and dismissed each before capture.
2. [Teaching](04-teaching.png) excluded Ravi's Textile workshop. Aina
   switched to Learning in the same session and saw only Textile workshop.
   Its Teaching deep link returned Class unavailable.
3. In a fresh 390 × 844 Chrome viewport, Sam saw a generic invalid-input
   error, joined by invitation and opened [Learning](05-learning.png).
   [Student detail](06-student.png) had no roster or credential controls.
   The Teaching link returned to Community. A second attempt with a valid
   group code left it at zero of thirty uses.
4. After signing in again, Aina saw [one learner](07-roster.png). Removal
   set the student's membership count to zero. The [archive](08-archive.png)
   had no edit action. Sam could no longer open Learning after a fresh sign-in.
   No activity records, unexpected origins, captured browser exceptions or
   direct Storage requests. The phone-sized check used Chrome, not Android.

**Corrections verified in the final run.** Saving a workspace preference
restarted the access stream and returned the user to Community. The provider
now watches the UID. The first harness could not read selectable credentials
or locate a private field reliably. SelectionArea exposes selectable text.
The harness uses the submit control to locate the private field and verifies
the result through the UI. The Flutter revocation test now waits for the
actual signal using a buffered stream so a pre-subscription event cannot drop.

## Verification and limitations

[Selected output](checks.txt) records the final passing runs only.
Flutter analysis found no issues. Focused 37/37, full 151/151, shuffled
151/151 for each of seeds 12345 and 103, and demo 5/5 passed. These
sets overlap. Flutter web compiled with local rendering assets. The
backend run passed 91 checks in four groups (13, 12, 9, 57). The
Chrome harness allowed static Firebase SDK assets, with all app service
requests restricted to loopback.

TD-002 remains open because only the legacy 57-test group uses Node's
force-exit option. TD-003 tracks the CLI warning for firebase-functions
7.4.0. No dependency change. OPEN-007 educator/reviewer authority,
OPEN-011 real-data policy, OPEN-010 assessment and OPEN-012 operational
ML remain gated. Keep the existing account and managed deletion, Android
media, owner manual Chrome, hosted index, quota, concurrency, token and
release gates, including V0.1 and V0.2. No public demo change.

## Implementation locations

- [Education callable](../../../functions/education.js), export in
  functions/index.js, [Rules](../../../firestore.rules), local
  TrustedCallable, EducationMonitor in DatabaseHelper and its Firestore
  implementation. Only the owner signal is client-readable.
- [Typed feature](../../../lib/features/education/) contains Classroom,
  EducationRepository, LocalEducation, Riverpod providers, forms, class
  detail and dashboards. Integration uses workspace_access_provider.dart,
  workspace_screen.dart, destinations.dart, router.dart and the shared
  floating navigation bar.
- [Flutter tests](../../../test/education_test.dart), [schema](../../../tool/education_contract_test.mjs),
  [grants](../../../tool/education_fixtures.mjs), [backend tests](../../../tool/education_test.mjs)
  and [Chrome journey](../../../tool/education_journey.mjs) with
  b501_local.ps1 and database_web_smoke.mjs. Master records are in
  docs/01–08, AGENTS.md, README.md and CHANGELOG.md.

## Repeat locally

Use PowerShell 7 and [the local prerequisites](../../B5-01_EVIDENCE.md#repeatable-checks)
from the Flutter checkout. The runner checks reserved ports and copies
the backend into a disposable demo-upcycle workspace. No dataset import,
export or reset. Run suites sequentially.

```powershell
./tool/b501_local.ps1 -Suite b601
flutter.bat analyze --no-pub
flutter.bat test --no-pub -r expanded test/education_test.dart test/workspace_access_test.dart test/routing_session_test.dart test/firestore_database_helper_test.dart
flutter.bat test --no-pub -r expanded
flutter.bat test --no-pub -r expanded --test-randomize-ordering-seed=12345
flutter.bat test --no-pub -r expanded --test-randomize-ordering-seed=103
flutter.bat test --no-pub -r expanded --dart-define=UPCYCLE_FIREBASE_ENV=demo test/public_demo_test.dart
flutter.bat build web --no-pub --no-web-resources-cdn --output .dart_tool/b601/web --dart-define=UPCYCLE_FIREBASE_ENV=emulator --dart-define=UPCYCLE_FIREBASE_AUTH_PORT=39099 --dart-define=UPCYCLE_FIREBASE_FIRESTORE_PORT=38080 --dart-define=UPCYCLE_FIREBASE_STORAGE_PORT=39199 --dart-define=UPCYCLE_FIREBASE_FUNCTIONS_PORT=35001 --no-wasm-dry-run
./tool/b501_local.ps1 -Suite b601chrome
```
