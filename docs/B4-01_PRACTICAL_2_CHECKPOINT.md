# B4-01 and early Practical 2 checkpoint

Scope covers P4-01, P4-02 and the early P4-07 evidence for the local
`demo-upcycle` emulator. The owner accepted B3-01 and P3-01 on
2026-12-13 and authorized the cross-phase exception. On 2026-12-13
the owner accepted P4-01, P4-02, B4-01 and this early checkpoint.
Full P4-07 and the V0.1 exit gate
are assigned to later work.

## Acceptance evidence

| Review item | Evidence |
|---|---|
| P4-01 | Concrete typed repositories through DatabaseHelper, one canonical Firebase owner UID, bounded pagination, server timestamps, revision checks and Rules-guarded draft deletion. The focused repository suite exercises explicit request IDs, duplicate creation, stale edit and delete, field mapping, owner query, cursor, account expiry and managed-record eligibility. Firestore Rules passed 22/22. |
| P4-02 | The running Chrome app and the FutureBuilder widget test exercise the project UI. The list and details use cached Futures keyed by account. Confirmed saves refresh the list and affected details. The application presents validation, progress, conflict reload and deletion confirmation. See the screenshot manifest and runtime log below. |
| B4-01 | Shared analyzer, Flutter regression, database contract, Firestore Rules, Chrome identity and SDK, application runtime and web build checks against the accepted baseline. |
| Early P4-07 | Verified. Technical evidence supports the eight rubric categories below. Each student supplies their own verified contribution for the individual criterion. Submission logistics and alternative assessment targets remain under OPEN-013. |

## Practical 2 rubric

Assessment sources are the [Practical 2 instructions](<../documentation/PMD Lab Practical 2 Instructions.docx>) and [Practical 2 rubric](<../documentation/PMD Lab Practical 2 Rubric.docx>).

| Category | Evidence for the report |
|---|---|
| Database concepts (10%) | Firestore stores documents beyond the app's lifetime and its Rules enforce Firebase Auth ownership. Indexed owner queries and server transactions support a shared backend across sessions. SQLite would persist on one device and would need a separate sync and authorization service for authenticated access across devices. |
| Related collections and typed models (10%) | See the document structures below and the typed `UserRecord` and `ProjectRecord` codecs. The synthetic server example is `related-records.json`. |
| Centralized database agent and organization (15%) | Screens use Riverpod providers and domain repository contracts. `FirestoreDatabaseHelper` builds all SDK queries with structured typed filters, order, limit and cursor. Repository methods assemble feature-specific write data. |
| CRUD methods and persistence (15%) | `createProject`, `readProject`, `readMyProjects`, `updateProject` and `deleteProject` have distinct methods. `DatabaseHelper` performs the CRUD transactions. Inspect both the focused tests and the emulator log. |
| Individual problem solving (10%) | Technical case notes below describe problems observed and verified during this implementation. Contribution attribution and individual explanations remain for the students to supply. |
| Working feature CRUD (20%) | The app's create form, populated list, details, edit and deletion confirmation are captured in the screenshot set. Fresh Chrome profiles exercise storage independently of application memory. |
| Database-backed FutureBuilder (15%) | `PrivateProjectsContent` uses a Riverpod-cached repository Future. Evidence captures loading, error with retry, owner empty and server-confirmed data. Cached or pending responses have their own retry guidance. |
| Report preparation (5%) | This record supplies the storage rationale, schema, helper call path, exact checks, screenshot captions and technical case notes for the report. |

## Document structures

| Document | Fields and types |
|---|---|
| `users/{uid}` | Firebase UID is the document ID. `displayName`, `lastWorkspace`, `accountStatus` are strings. `schemaVersion` is an integer. `createdAt` and `updatedAt` are Firestore timestamps. The codec accepts optional string fields `bio` and `avatarPath`. |
| `projects/{uid}~{suffix}` | `ownerUid` references the ID of an existing user document. `title` and `description` are strings. The initial `origin` and `progressStatus` strings are `original` and `not_started`. `completedSteps` and `totalSteps` are integer zeroes, `revision` starts at integer 1, and `schemaVersion` is integer 1. `createdAt` and `updatedAt` are Firestore timestamps. |

The helper sets authoritative timestamps using Firestore request time.
The owner query uses `ownerUid == UID`, orders by `updatedAt` descending
and document ID ascending, and fetches 20 at a time. Updates use the
revision shown in the form. The transaction compares it to the current
document, writes the next revision and preserves the owner and creation
time. Delete checks the revision and uses the Rules' standalone-draft
eligibility condition. Rules also deny protected fields, forged
ownership, cross-account operations and publication writes.

## Source and technical case notes

- Database agent and scope are in `lib/core/database/{database_helper,firestore_database_helper,database_providers,database_types}.dart`.
- Profile storage uses `lib/features/profile/data/firestore_user_repository.dart`
  and `lib/features/profile/domain/user_record.dart`. Project storage
  uses `lib/features/projects/data/firestore_project_repository.dart`,
  its `domain/` types and
  `lib/features/projects/application/private_project_providers.dart`.
- The UI uses `lib/screens/my_projects/private_projects_content.dart`,
  `lib/screens/project/private_project_screen.dart` and the protected
  routes in `lib/app/router.dart`. The Rules and both indexes are in
  `firestore.rules` and `firestore.indexes.json`.
- Two clients can edit the same record. The transaction rejects the stale
  revision, and the form offers to reload the current record before
  accepting another save. The Chrome check issues a second owner edit
  directly against the running emulator to establish the conflict.
- A retried submission may follow an uncertain write. The form reuses
  its request ID and checks for an in-flight save. The helper checks for
  an existing document in the create transaction.
- A retained database Future can outlive the view that requested it.
  Providers key Futures by UID and expire database scopes on account
  change. Server metadata gates the rendering of private records and
  empty results. The browser harness pauses loopback traffic for the
  loading and retry captures and then releases the actual SDK requests.

## Verification commands

Run from the Flutter checkout with the installed Flutter 3.44.0 / Dart 3.12.0,
Node 24.20.0, Firebase CLI 15.18.0, Java 21 and Chrome. The emulator command
uses the existing Java runtime shipped with Android Studio on this host.
Set `FLUTTER_ROOT` to the installed SDK directory, `CHROME_EXECUTABLE`
to the Chrome binary, and `P205_EVIDENCE=.dart_tool/b401-evidence`.
Capture sanitized command output in the same evidence directory.

```text
flutter test --no-pub test/firestore_repositories_test.dart test/private_project_states_test.dart -r expanded
flutter analyze --no-pub
flutter test --no-pub -r expanded
flutter test --no-pub --test-randomize-ordering-seed=12345 -r expanded
flutter test --no-pub --test-randomize-ordering-seed=103 -r expanded
flutter test --no-pub test/database_contracts_test.dart test/firestore_database_helper_test.dart test/firestore_repositories_test.dart -r expanded
flutter build web --no-pub --no-web-resources-cdn --no-wasm-dry-run --dart-define=UPCYCLE_FIREBASE_ENV=emulator --output=.dart_tool/b401-web-app
flutter build web --no-pub --no-web-resources-cdn --no-wasm-dry-run --dart-define=UPCYCLE_FIREBASE_ENV=emulator --output=.dart_tool/b401-web-probe --base-href=/probe/ --target=tool/database_sdk_probe.dart
firebase emulators:exec --project demo-upcycle --only auth,firestore "node --test tool/firebase_emulator_smoke.mjs && node tool/database_web_smoke.mjs .dart_tool/b401-web-app .dart_tool/b401-web-probe --private-crud"
adb devices -l
git diff --check
git diff --cached --name-only
```

## Results and defects

| Check | Result |
|---|---|
| Dart formatting and Flutter analysis | 19 files formatted. Zero analyzer diagnostics. |
| Focused Flutter checks | 7/7 repository and interface tests. Database suites passed 25/25, including the 19 existing contract and helper cases. |
| Flutter full regression | 81/81 in standard order and 81/81 for each of seeds 12345 and 103. |
| Firestore Rules | 22/22. Ordinary tokens exercised owner and cross-owner CRUD, immutable ownership, protected fields, authoritative timestamps, revision validation and eligible deletion. |
| Chrome 158.0.8127.108 | 8/8 identity scenarios and 8/8 database SDK scenarios. The application passed create, read, update and delete, all four asynchronous states, conflicting edit and recovery, Gallery exclusion, sign-out and the different-UID deep link. |
| Persistence | A new Chrome process and temporary profile signed in and read the updated draft. Another new process and profile showed the confirmed deletion. The same emulator served both runs. |
| Web builds | Emulator application and SDK probe passed. |
| Cleanup | The test harness removed synthetic Auth and Firestore fixtures. Ports 8080, 9099, 4400, 4500 and 9150 refused connections after the emulator shut down. |
| Native Android | Pending. `adb devices -l` returned an empty device list. |
| Repository | 66 requirement IDs, 52 original tasks and 29 execution units checked. HEAD, baseline tag and backup ref matched the accepted refs. Git whitespace check passed and no paths were staged. |

| Defect | Verification in Firebase mode |
|---|---|
| DEF-002 | The second UID got a separate empty list and the private deep link was denied in-app and by Firestore. The signed-out client was also denied. |
| DEF-004 | Existing profile survived reload without rewriting. Saved project edits were confirmed after a fresh Chrome process and profile. |
| DEF-005 | The saved draft was absent in the Gallery. Existing demonstration tutorials were still visible. |
| DEF-007 | Cancel preserved the project. Confirmed deletion removed the eligible draft after restart. Firestore denied managed or referenced deletion. |

The earlier DEF-001, DEF-003, DEF-008 and DEF-009 resolutions retain
their recorded status. Chrome reran identity and logout, and the
standard and shuffled suites included the gallery and onboarding regressions.

## Screenshot manifest

Artifacts are generated locally by `tool/database_web_smoke.mjs` under
[`.dart_tool/b401-evidence/`](../.dart_tool/b401-evidence/). The browser uses
synthetic identities and records throughout.

| Evidence | Files |
|---|---|
| Loading, error with retry and empty | `01-loading.png`, `02-error-retry.png`, `03-empty.png` |
| Create, populated results and read details | `04-create-form.png`, `05-created-list.png`, `06-read-details.png` |
| Update, stale revision, saved result and persistence | `07-revision-conflict.png`, `08-update-form.png`, `09-updated-details.png`, `10-read-after-restart.png` |
| Gallery exclusion, sign-out and other-UID denial | `11-gallery-excludes-draft.png`, `12-signed-out-private-route.png`, `13-cross-account-denial.png` |
| Delete confirmation, deletion and persistence | `14-delete-confirmation.png`, `15-deleted-list.png`, `16-deletion-after-restart.png` |
| Related server records | `related-records.json` |
| Exact test outcomes, fixture cleanup and shutdown | `targeted.log`, `analyze.log`, `standard.log`, `shuffle-12345.log`, `shuffle-103.log`, `database.log`, `web-build.log`, `probe-build.log`, `emulator.log`, `teardown.log`, `format.log`, `android-devices.log`, `integrity.log` |
