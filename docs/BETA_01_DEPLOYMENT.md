# Upcycle v0.1.0-beta.1 · Public demo

**SUCCESS** · [Open the demo](https://upcycle-beta-1.web.app/) · 16 December 2026

Choose **Explore Demo** to enter as Sam. No credentials are required.
Use synthetic content only. The public Community examples are illustrative.

| Release fact | Observed value |
|---|---|
| Start | 02:47:29 UTC / 10:47:29 MYT |
| Live deployment | 03:07:23.204 UTC / 11:07:23.204 MYT, 19m 54s after start |
| Final online checks complete | 03:14 UTC / 11:14 MYT, about 27 minutes after start |
| Site and project | `upcycle-beta-1` · dedicated Firebase Hosting live channel |
| Billing | [Spark](https://firebase.google.com/docs/projects/billing/firebase-pricing-plans), $0. Cloud Billing returned `billingEnabled: false` before and after release. |
| Release / version | `1797390443204000` / `81839d4775b3b38d` · FINALIZED |
| Main JS SHA-256 | `e12e5587b73c094c6c835a7e1d8f9065b7949833bfc1dcb197ba88ea62a42b13` |
| Source | `dart_application`, branch `main`, HEAD `15452b32580a1835007514f0fa6ce25bc1f130ec` plus the uncommitted working tree |
| Toolchain | Flutter 3.44.0, Dart 3.12.0, Node 24.20.0, Firebase CLI 15.18.0, Chrome 158.0.8127.108 |

## Scope and safeguards

The CLI login was renewed, then a new project was created because the existing
project was unrelated. The new site had no release. Only Hosting was deployed
with [firebase.beta.json](../firebase.beta.json). The emulator configuration,
Rules, indexes, Functions and historical academic files were left in place.
No backend registration, database, storage upload, analytics, paid service or
billing link was required.

The `demo` build bypasses Firebase bootstrap, injects a fixed visitor, and uses
read-only publications and a browser project repository. It omits sign-in,
registration, profile editing, account deletion, publication, photo selection,
workspace and remake routes or controls. Collections, social activity,
moderation, managed deletion, Education and ML are unavailable. The public
catalog contains three B5-01 tutorials with illustrative creator names and
distinct cover and result JPEGs exported from the existing workshop sheet
without private EXIF. The original five sample projects remain read-only
in a separate catalog.

Projects use `localStorage` key `upcycle.demo.projects.v1` on this origin.
Changes survive refresh on the same browser profile. Other people using that
profile can see them. No cloud sync or cross-device access is provided.
Storage denial, invalid saved data or quota failure switches the notice to
session-only behavior. Earlier saved data may reappear on reload. Use one
tab at a time and reload if another tab changed the projects. **Profile →
Reset Demo Data** asks before clearing this demo's projects. Reset never
removes the catalog.

## Verification

- `flutter analyze --no-pub` passed without diagnostics. Five demo tests and
  36 existing initialization, discovery and routing tests passed. The full
  historical regression, device, emulator backend and non-Chrome suites were
  outside this short pass.
- Fresh Chrome profiles passed the packaged local and live HTTPS journeys.
  Checked the visible notice, demo entry, Home, mobile Explore, project
  photos, first-words search, no results, category and difficulty filters,
  title sorting, tutorial reload and original catalog.
- Created and edited a local draft with a material, tool and required step.
  Checked progress, explicit completion, refresh, reopening, eligible
  deletion, profile reset and reload. Direct login, registration, account,
  Education and remake paths returned the app's page-not-found view.
  Publication and upload actions were absent. Repository tests denied
  preview, publishing and archive.
- The final live run covered all three onboarding illustrations, six
  project photos and the phone-width tutorial Back action. It observed
  23 distinct same-origin GET paths, with zero console
  warnings, exceptions, failed loads, emulator traffic or backend calls.
  The first local pass found a missing symbol font. The package now serves
  the matching Noto Sans Symbols font and license locally along with Roboto
  and CanvasKit. A same-origin content security policy restricts connections.
- At 03:08:09 UTC anonymous HTTPS returned 200 and all 28 uploaded files
  matched their local SHA-256 hashes. Firebase's version listed those files
  plus two reserved paths, `__/firebase/init.js` and `__/firebase/init.json`.
  Neither was requested by the app. Requests for README, Git configuration,
  firebase.json and lifecycle documentation returned only the identical SPA
  shell. Flutter routes use hashes, for example the [garden tutorial](https://upcycle-beta-1.web.app/#/community/publications/garden).
- Captures from the deployed site include [onboarding](evidence/beta-01/onboarding.png),
  [desktop Home](evidence/beta-01/desktop-home.png) and
  [desktop tutorial](evidence/beta-01/desktop-tutorial.png) at 1440 × 960.
  [Mobile Home](evidence/beta-01/mobile-home.png),
  [Explore](evidence/beta-01/mobile-explore.png) and
  [tutorial](evidence/beta-01/mobile-tutorial.png) use a 390 × 844 Chrome viewport.

## Reproduce from this working tree

Run from the Flutter repository root with the installed SDK, resolved
dependencies and owner CLI session. On a fresh checkout restore the approved
working files and run `flutter pub get` first. The HEAD commit alone lacks the
in-progress B5-01 source. Chrome can be selected with `CHROME_EXECUTABLE`.
Check the target and free plan before any later redeploy.

```powershell
flutter analyze --no-pub
flutter test --no-pub --dart-define=UPCYCLE_FIREBASE_ENV=demo test/public_demo_test.dart -r expanded
flutter test --no-pub test/firebase_initialization_test.dart test/community_discovery_test.dart test/routing_session_test.dart -r expanded
flutter build web --release --no-pub --no-web-resources-cdn --no-wasm-dry-run --csp --dart-define=UPCYCLE_FIREBASE_ENV=demo --output=build/beta-compiled
node tool/beta_web.mjs
node tool/beta_smoke.mjs
firebase.cmd deploy --only hosting --project upcycle-beta-1 --config firebase.beta.json --message "Upcycle v0.1.0-beta.1" --non-interactive
node tool/beta_smoke.mjs --online
```

Stop on any failed command. The [packager](../tool/beta_web.mjs) checks build
markers, copies selected static files, provides beta HTML and a favicon from
the app's recycling icon, and writes `build/beta-checksums.json` outside the
public directory. Only `build/beta-web` is served. Source, backups, logs,
symbols, maps, docs and the emulator SDK loader are excluded.

## Withdrawal and rollback

This is the first release on this site. To take it offline run the command
below and confirm the site when prompted. No withdrawal was executed.

```powershell
firebase.cmd hosting:disable --site upcycle-beta-1 --project upcycle-beta-1 --config firebase.beta.json
```

For a later release, use [Hosting release history](https://console.firebase.google.com/project/upcycle-beta-1/hosting/sites/upcycle-beta-1)
and choose **Roll back** on the known working release. Verify the version
and repeat the HTTPS smoke test. [Firebase rollback reference](https://firebase.google.com/docs/hosting/manage-hosting-resources#rollback).

## Development continuity

The owner reported Prompt 26 complete. The implementation and
[lifecycle evidence](B5-01_LIFECYCLE.md) were present, with the initial
technical and visual review accepted. The [tracker](06_TASK_TRACKER.md)
records B5-01 and P5-03/P5-01/P5-02 as In Review pending final acceptance.
This is an additional release checkpoint. It changes neither the 18 of 52
tasks Verified nor the 13 of 29 units completed. Production, security,
privacy, retention, deletion and hosted backend gates remain open. No B5-02,
B5-03 or Phase 6 work was performed. The index remained empty. A private
pre-edit copy is under `.dart_tool/beta01/preflight/`, outside Hosting.

### Sprint file inventory

- Entry and routing — `lib/main.dart`, `lib/app/{app,app_configuration,router}.dart`,
  `lib/core/firebase/firebase_environment.dart`.
- Repositories and injection — `lib/features/demo/{demo_projects,demo_publications,demo_scope,storage_stub,storage_web}.dart`,
  `lib/features/community/application/publication_providers.dart` and
  `lib/features/projects/application/private_project_providers.dart`.
- Shared views — `lib/features/community/presentation/{discovery,tutorial_body}.dart`,
  `lib/screens/gallery/community_gallery_screen.dart`, `lib/screens/home/home_dashboard.dart`,
  `lib/screens/my_projects/private_projects_content.dart`, `lib/screens/onboarding/onboarding_2.dart`,
  `lib/screens/project/private_project_screen.dart`, `lib/widgets/project_card.dart` and
  `lib/widgets/onboarding/onboarding_template.dart`.
- Static release and tests — `pubspec.yaml`, `assets/images/demo/*.jpg`,
  `firebase.beta.json`, `tool/beta_web.mjs`, `tool/beta_smoke.mjs`, `tool/beta-icon.png`,
  `tool/beta-fonts/{NotoSansSymbols.woff2,OFL.txt}` and `test/public_demo_test.dart`.
- Records — `README.md`, `CHANGELOG.md`, `docs/07_DECISION_LOG.md`, this file
  and the six public screenshots in `docs/evidence/beta-01/`.
