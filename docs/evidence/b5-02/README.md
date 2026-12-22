# B5-02 review evidence

18 December 2026, synthetic local accounts only. P5-04, P5-05 and B5-02
were verified locally by the owner on 20 December 2026 under Prompt 29.
[Selected test output](checks.txt) and [changed files](changed-files.txt).

## Results from this batch

- **P5-04.** Four emulator checks passed before P5-05 began. Parallel
  requests converged on one private project per owner and publication
  version. The tests covered forged input, inactive and foreign accounts,
  stale revisions, corrupted chunks, archive races, edits, completion,
  reopen, a new version and 240 entries in ten chunks. The private copy
  kept its original attribution and never inherited notes or media.
- **P5-05.** Five more backend cases covered save identity, duplicate
  and concurrent membership changes, owner-only reads, direct write denial,
  bounded lists, archive, removal and a full 200-item collection deletion.
  The combined suite passed 9 new and 57 earlier scenarios. The first
  four are included in the nine.
- **Flutter.** Analyzer clean. Focused checks passed 44/44. The full suite
  passed 130/130 in each of standard order, seed 12345 and seed 103.
  A separate demo-mode run passed 5/5. These runs overlap.
- **Chrome 158.** Two ordinary synthetic accounts. The harness prepared two
  authorized publications using the local fixture service. Sam used the
  real Flutter UI to save Aina's tutorial, create a collection, add it,
  recreate it twice and tick one step. A fresh browser login restored
  the collection. Sam renamed it, removed the item and deleted the group.
  The bookmark survived. Aina archived the original through the callable.
  Sam saw an unavailable reference, removed it and reopened the independent
  remake. Aina's original retained both completed steps and her saved list
  stayed empty. No blocked destinations, captured runtime errors or direct
  browser Storage calls. The final run followed removal of a redundant
  Create shortcut. The existing app bar action remains.
- **Boundary.** Isolated demo-upcycle emulators with no data import or
  export. The public demo configuration and deployment are unchanged.
  Physical Android and owner Chrome checks, OPEN-011, deletion, hosted
  indexes, service identity, least privilege, production tokens, quota,
  contention and supported devices remain open. No production activation.

## Chrome captures

[Desktop Home](01-home.png), [compact Home](02-mobile.png),
[tutorial controls](03-tutorial.png), [membership](04-organize.png),
[private remake](05-remake.png), [saved collection](06-saved.png)
and [archived reference](07-archived.png). The compact view is a Chrome
viewport. The emulator warning is intentional.

## Reproduce from the Flutter checkout

Use the existing local prerequisites in [B5-01](../../B5-01_EVIDENCE.md#repeatable-checks)
and PowerShell 7. The runner checks reserved ports before starting.
Leave the owner's separate emulators running.

```powershell
./tool/b501_local.ps1 -Suite b502
flutter.bat analyze --no-pub
flutter.bat test --no-pub -r expanded test/remakes_collections_test.dart test/community_discovery_test.dart test/private_project_states_test.dart test/database_contracts_test.dart test/routing_session_test.dart
flutter.bat test --no-pub -r expanded
flutter.bat test --no-pub -r expanded --test-randomize-ordering-seed=12345
flutter.bat test --no-pub -r expanded --test-randomize-ordering-seed=103
flutter.bat test --no-pub -r expanded --dart-define=UPCYCLE_FIREBASE_ENV=demo test/public_demo_test.dart
flutter.bat build web --no-pub --no-web-resources-cdn --output .dart_tool/b502/web --dart-define=UPCYCLE_FIREBASE_ENV=emulator --dart-define=UPCYCLE_FIREBASE_AUTH_PORT=39099 --dart-define=UPCYCLE_FIREBASE_FIRESTORE_PORT=38080 --dart-define=UPCYCLE_FIREBASE_STORAGE_PORT=39199 --dart-define=UPCYCLE_FIREBASE_FUNCTIONS_PORT=35001 --no-wasm-dry-run
./tool/b501_local.ps1 -Suite b502chrome
```

Screens are written to `.dart_tool/b502/screens/`. The evidence folder
contains the seven selected PNGs from the final run.
