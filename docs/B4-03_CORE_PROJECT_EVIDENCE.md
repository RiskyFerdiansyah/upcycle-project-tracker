# B4-03 core project evidence

On 2026-12-14 the owner accepted B4-02, P4-03 and P4-04 within their
local scope and authorized B4-03 under the recorded exception. P3-02
remains Blocked on OPEN-011 and trusted account cleanup. B3-02 is
partially accepted, Phase 3 is incomplete, and account deletion remains
mandatory for final release. The owner manual checkpoint and the
four-per-section, five-combined capacity gate are documented separately.

## P4-05 — Progress documentation

The private project detail route supports cover selection and
replacement, progress note and photo creation, history, edits, detaching
photos and confirmed removal. The writes use account-scoped repositories
and revisioned DatabaseHelper operations. Image selection validates
format, byte count, dimensions and decoding before preview. Firestore
holds a media ID and metadata. Storage holds the bytes.

An owner must mark the project as documented before creating a child.
A staged ticket records the slot, format, size and owner. The Storage
Rules check ticket ownership, declared MIME and exact byte count. The
application saves a reference after the upload succeeds and reads assets
with the caller's authenticated Storage request. It avoids tokenized
download URLs on Web. The Firebase emulator can still issue download
credentials in SDK responses. Future hosted authorization needs a
trusted media pipeline that governs download credentials and validates
the file bytes independently of client claims.

Replacement preserves the prior reference until the new reference is
committed. A ticket can retire only after its reference is detached.
Cleanup is idempotent and uses retained tickets for lookups and retries.
An owner can retry cleanup of retired tickets and staging tickets that
have aged one hour. Cleanup verifies references against the server before
retirement. A scheduled server sweeper remains outside the local workflow.

## P4-06 — Seed and project deletion

The local seed tool uses the original five demo IDs and their material,
tool, tutorial and icon metadata. It writes only the dedicated
`demo_projects` collection of the loopback emulator. Client rules deny
that maintenance collection. The current demo gallery keeps its
existing demo adapter. The seed dry run lists missing entries, and
repeated apply checks existing content without overwriting it. Private
projects, user ownership and publication paths are separate.

Standalone unstarted drafts without documentation or other protected
relationships can still be deleted. Documented projects remain managed
after all visible entries are removed. Rules enforce that guard and
protect educational, submission, lineage and publication relationships.

**Blocked criterion.** Managed project deletion requires an authorized
trusted service under OPEN-003 and a retention disposition under OPEN-011.
It must perform owner and revision checks, read protected references,
freeze edits during cleanup, apply retention, and safely retry child and
Storage removal. The client retains managed projects until that
operation exists.

## P4-07 — Automated core project regression

The Chrome harness covers registration, restored profile, private CRUD,
materials and tutorial ordering, required and optional checks,
completion and reopening, documentation with photos, fresh-session
persistence and cross-account denial. Emulator assertions check the
server records and attached bytes. Chrome restored the edited note,
cover, progress photo and checklist after restarting with a fresh
browser profile while the emulators stayed running. It completed and
reopened the documented project, confirmed it remained private, and
verified replacement, detachment and removal of its old bytes. The
earlier accepted Practical 2 checkpoint remains the academic baseline.
The owner accepted the local automated scope and later recorded 12
passing Android manual checks. The remaining manual and full P4-07
criteria are tracked in the
[corrective acceptance record](PHASE_4_CORRECTIVE_EVIDENCE.md#owner-acceptance-and-remaining-criteria).

## DEF-010 — Project image picker

[Prompt 38](evidence/p38/README.md) addressed a separate access gap on
2026-12-22. The signed-in private form previously exposed covers only
through documentation after saving. New and existing private drafts now
use the same validated picker directly. My Projects and project details
show a private cover when available. The earlier results follow.

The former image selection placeholder is replaced by the file/gallery
picker, preview and removal controls. Firebase mode supports the
persistent cover and progress-photo flows. Prototype mode previews
selected images in memory. The Chrome check exposed a web-only failure
in Flutter's encoded image descriptor dimensions. The shared codec API
now validates dimensions and decodes the selection before showing the
preview. The widget regression covers opening the editor, and Chrome
exercises the real file chooser and persisted preview.

## B4-03 — Review and gates

B4-03 is partially accepted. Full Phase 4 and V0.1 acceptance still
require the trusted part of P4-06, the open Phase 3 criteria and
outstanding manual verification. The four-per-section and five-combined
limit applied at B4-03. The owner subsequently accepted the local TD-001
replacement and approved conditional Phase 4 closure for sequencing.
[B5-01 readiness and remaining gates](B5-01_READINESS.md)

## Commands and artifacts

Run from the Flutter checkout. The local checks use Flutter 3.44.0,
Dart 3.12.0, Node 24, Firebase CLI 15.18.0 and Java 21. Set
`FLUTTER_ROOT` to the installed SDK directory, `CHROME_EXECUTABLE` to
the Chrome executable, and `P205_EVIDENCE=.dart_tool/b403-evidence`.

```text
flutter analyze --no-pub
flutter test --no-pub test/project_documentation_repository_test.dart test/firestore_repositories_test.dart test/private_project_states_test.dart test/project_structure_editor_test.dart -r expanded
flutter test --no-pub -r expanded
flutter test --no-pub --test-randomize-ordering-seed=12345 -r expanded
flutter test --no-pub --test-randomize-ordering-seed=103 -r expanded
flutter test --no-pub test/database_contracts_test.dart test/firestore_database_helper_test.dart test/firestore_repositories_test.dart test/project_documentation_repository_test.dart -r expanded
flutter build web --no-pub --no-web-resources-cdn --no-wasm-dry-run --dart-define=UPCYCLE_FIREBASE_ENV=emulator --output=.dart_tool/b403-web-app
flutter build web --no-pub --no-web-resources-cdn --no-wasm-dry-run --dart-define=UPCYCLE_FIREBASE_ENV=emulator --base-href=/probe/ --target=tool/database_sdk_probe.dart --output=.dart_tool/b403-web-probe
firebase emulators:exec --project demo-upcycle --only auth,firestore,storage "node tool/seed_demo_projects.mjs --dry-run && node tool/seed_demo_projects.mjs --apply && node tool/seed_demo_projects.mjs --apply && node --test tool/firebase_emulator_smoke.mjs && node tool/database_web_smoke.mjs .dart_tool/b403-web-app .dart_tool/b403-web-probe --workspace && node tool/database_web_smoke.mjs .dart_tool/b403-web-app .dart_tool/b403-web-probe --private-crud --project-progress --documentation"
git -c core.safecrlf=false diff --check
git diff --cached --name-only
```

Artifacts are under [`.dart_tool/b403-evidence`](../.dart_tool/b403-evidence/).
The synthetic test PNG is an input fixture. The runtime script removed
its synthetic Auth, Firestore and Storage fixtures before the emulator
suite shut down. The sample catalog was confined to the ephemeral
test run. The six checked local ports refused connections after shutdown.

| Verification | Result | Evidence |
|---|---|---|
| Flutter analyzer | Zero diagnostics | `analyze.log` |
| Canonical Flutter suite and shuffled seeds 12345 and 103 | 95/95 on each run | `standard.log`, `shuffle-12345.log`, `shuffle-103.log` |
| Focused Flutter and database tests | 18/18 and 35/35 | `targeted.log`, `database.log` |
| Firestore and Storage Rules | 29 Firestore and 2 Storage, 31/31 combined | `emulator-final.log` |
| Sample catalog | First apply created 5. Second apply created 0 and verified all 5 originals. | `emulator-final.log` |
| Chrome identity, Firestore SDK and profile/workspace | 8/8, 8/8 and 5/5 respectively | `emulator-final.log` |
| Private project CRUD, interface states and server persistence | Passed through fresh app processes with the same emulator | `emulator-final.log`, `01-loading.png` through `16-deletion-after-restart.png` |
| Integrated Chrome documentation and lifecycle | Passed with server-confirmed bytes, cross-account denial and restart persistence | `emulator-final.log` and the captures below |
| Emulator teardown | All six checked ports closed | `teardown.log` |
| Emulator-mode Web app and SDK probe builds | Both passed | `web-build.log`, `probe-build.log` |
| Android debug emulator HTTP policy | Manifest and resource checked statically. Device verification remains pending. | `android-debug-static.log` |
| Repository integrity | 66 requirements, 52 original tasks and 29 execution units. Baseline refs, index and historical DOCX hashes matched preflight. | `integrity.log` |

### Chrome captures

- [Image selection and cover preview](../.dart_tool/b403-evidence/b403-cover-selection.png)
- [Checklist, history and images after a fresh app session](../.dart_tool/b403-evidence/b403-history-after-restart.png)
- [Documentation removed and project retained](../.dart_tool/b403-evidence/b403-documentation-removed.png)

### Changed areas

- Project data and UI changes are in `lib/features/projects/` and
  `lib/screens/project/`. Firebase, typed database keys and authenticated
  byte reads are in `lib/core/` and `web/index.html`.
- Local infrastructure includes `firebase.json`, `firestore.rules`,
  `storage.rules`, `firestore.indexes.json` and the Android debug emulator
  network configuration.
- Seed and automation use `tool/demo_project_catalog.json`,
  `tool/seed_demo_projects.mjs` and the two emulator smoke tools.
- Verification includes `test/project_documentation_repository_test.dart`
  and the prototype image-picker widget regression.

## Physical Android Firebase startup retest

The installed APK resolved `127.0.0.1` with Auth on 9099, Firestore on
8080 and Storage on 9199. ADB reverse was present for all three ports.
The merged debug manifest included Internet permission and the scoped
emulator network policy. The debugger caught `[core/no-app]` at
`useFirestoreEmulator`. The native Firestore delegate queried
`[DEFAULT]` after the bootstrap had created only the named
`demo-upcycle` app.

`lib/core/firebase/firebase_emulator_app.dart` now initializes
`demo-upcycle` as Android's default Firebase app with the existing demo
options. The restored application APK reached the return from its
Firebase initializer with Auth, Firestore and Storage configured.
The device probe created and removed a temporary Auth identity, read
its absent profile from the Firestore server and received the expected
Storage Rules denial for an unattached object. The same emulator
processes served the checks and remained running. The phone was locked
during that display check. The subsequent authentication retest below
exercised the installed application screens on the device.

The analyzer reported zero diagnostics, and all 12 Firebase startup
tests passed. An updated Web build passed the Chrome smoke run with
eight identity cases, eight database SDK cases and the media lifecycle
checks. The Chrome run used the existing local suite. The owner later
accepted this diagnostic result separately from the manual checkpoint.

```powershell
flutter build apk --debug --no-pub --dart-define=UPCYCLE_FIREBASE_ENV=emulator --dart-define=UPCYCLE_FIREBASE_HOST=127.0.0.1
flutter analyze --no-pub
flutter test --no-pub test/firebase_initialization_test.dart -r expanded
flutter build web --no-pub --no-web-resources-cdn --no-wasm-dry-run --dart-define=UPCYCLE_FIREBASE_ENV=emulator --output=.dart_tool/android-diagnostics-web-app
node tool/database_web_smoke.mjs .dart_tool/android-diagnostics-web-app .dart_tool/b403-web-probe --documentation
```

The Chrome command uses the existing `GCLOUD_PROJECT=demo-upcycle` and
loopback Auth, Firestore and Storage emulator host settings. Sanitized
logs for the exception, installed APK, native SDK probe and Chrome
regression are under
[`.dart_tool/android-firebase-diagnostics/`](../.dart_tool/android-firebase-diagnostics/).

## Physical Android authentication retest

The failing application displayed the generic authentication error.
Android logged an unexpected end of stream. ADB reverse still listed
9099, 8080 and 9199, but the phone's Auth connection closed without HTTP
and the host had no emulator listeners. The last Auth emulator run's
log ended before the failing attempts. The earlier SDK probe ran with
the suite listening. The app's registration also saves the display name
and restores an authenticated Firestore profile.

Started the stopped suite from the Flutter checkout with
`firebase emulators:start --project demo-upcycle --only auth,firestore,storage`.
The phone then received HTTP 200 from Auth over the original mapping.
The installed APK and SDK bindings were unchanged. Runtime inspection
confirmed all three SDKs used `[DEFAULT]` for `demo-upcycle` with the
configured loopback ports. The installed APK allowed cleartext only
to its configured Android emulator hosts. Empty reCAPTCHA and App Check
warnings were observable during successful Auth operations as well.

The installed Android app passed registration, profile creation and
display, confirmation-dialog logout, a signed-out cold start, invalid
password feedback, existing-account login, and signed-in cold-start
restoration. An owner-authorized Firestore server read confirmed the
display name saved from registration. The temporary Auth account and its
profile were removed after logout. The local emulator suite stayed running.

`flutter analyze --no-pub` reported zero diagnostics. The targeted run
`flutter test --no-pub test/firebase_initialization_test.dart test/routing_session_test.dart -r expanded`
passed 26/26. Chrome passed 8/8 identity and 8/8 database SDK scenarios
on the same suite. The SDK and UI logs are under
[`.dart_tool/android-auth-diagnostics/`](../.dart_tool/android-auth-diagnostics/).

The owner subsequently reported 12 passing Android manual checks.
The [corrective batch](PHASE_4_CORRECTIVE_EVIDENCE.md) records that result,
the approved Android image deferral, the remaining manual gaps, and the
TD-001 replacement.
