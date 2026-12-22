# B4-02 project structure and progress evidence

The owner authorized P4-03 and P4-04 under Option A. P3-03, P3-04 and P3-05 are Verified. P3-02 remains Blocked pending OPEN-011 and trusted account cleanup. B3-02 is partially accepted. Phase 3 remains incomplete and account deletion is mandatory before final release.

## P4-03 — Structured project content

Project owners can add, edit and remove materials with quantities and units, tools, and tutorial steps. Removal requires confirmation. Steps can be required or optional and move up or down without changing their stable IDs. Editing a checked step's definition or requirement clears the check. Reordering preserves it.

The typed codecs in `lib/features/projects/domain/project_structure.dart` use bounded Firestore arrays and a map of step definitions. The ordered ID list determines display order. Required and checked sets refer to the same IDs. The editor allows up to four entries in each section and five entries combined. The bound keeps validation of all changed content inside the Firestore Rules expression limit. Larger tutorials require a validated expansion of this write design.

The project repository stores the three content fields through the existing, revision-checked DatabaseHelper transaction. Existing schema v1 drafts can be read and edited without rewriting their documents. The first content save adds the structure. The child step path remains default-deny.

## P4-04 — Checklist progress

Not Started means zero required steps are checked. In Progress begins with the first required check. Optional checks are persisted separately and do not contribute to the required-step counter. An empty required checklist displays zero progress. A fully checked checklist remains In Progress until the owner explicitly completes the project. The owner can reopen it with the checks intact. The completed checklist stays read-only until reopening.

The app reports missing prerequisites and reloads a newer revision on conflict. The list and detail views are refreshed after confirmed writes.

Firestore Rules reconcile the counters from the current step IDs. Completion requires a valid, nonempty, previously persisted and fully checked required set. Completion and reopening advance status and revision metadata only. Managed project relationships, publication snapshots, ownership, timestamp and revision fields remain protected. A standalone unstarted draft without checked steps can still be removed atomically.

## DEF-006 — Checklist completion bypass

Private project completion is an explicit action. The application reports empty and incomplete checklist errors. Direct owner writes that forge counters, combine checks with completion, or change status before all required checks are saved are denied in the emulator. The in-memory demonstration selector's supported states are Not Started and In Progress. The widget regression checks that Completed is absent from that menu.

## B4-02 — Batch regression

Verification includes the accepted identity, profile and workspace baseline alongside private CRUD, owner scoping, restart persistence, and the new checklist lifecycle. The maximum-size Rules test covers structure creation, edit and reorder, all supported transitions, and each bound. Fixture cleanup uses exact synthetic paths and the loopback demo project.

## Verification results

| Check | Result |
|---|---|
| Flutter analyzer and targeted tests | Zero diagnostics and 13/13 targeted tests |
| Full Flutter regression | 90/90 in standard order and 90/90 for each of seeds 12345 and 103 |
| Database tests | 30/30, including all 25 accepted database tests |
| Firestore Rules | 28/28, including the original 22, the maximum-size case, direct completion bypass, mutation concurrency and cross-account denial |
| Chrome identity, database SDK and workspace | 8/8 identity, 8/8 database SDK and 5/5 profile and workspace scenarios |
| Chrome private project flows | The prior private CRUD and restart suite passed. The new workflow saved reordered structure, excluded optional steps from progress, restored checks after relaunch, completed and reopened explicitly, and denied the other UID. |
| Build and cleanup | App and SDK probe builds passed. Synthetic fixtures were removed. The loopback emulator ports refused connections after shutdown. |
| Repository | 66 requirements, 52 original tasks and 29 execution units. The Git index, baseline references and historical academic files matched preflight. |

P4-03, P4-04 and B4-02 are In Review. DEF-006 is resolved within the local
scope. B4-03 awaits verified P4-04, the full Phase 3 gate and owner
authorization. Full P4-07 and native Android runtime remain pending.

## Verification commands

Run from the Flutter checkout. Use Flutter 3.44.0, Dart 3.12.0, Firebase CLI 15.18.0, Java 21 and Chrome. Set `FLUTTER_ROOT` and `CHROME_EXECUTABLE` to the installed SDK directory and browser executable. Set `P205_EVIDENCE` for each browser run. Use the existing Android Studio Java 21 runtime when the default Java is older.

```text
flutter analyze --no-pub
flutter test --no-pub test/firestore_repositories_test.dart test/project_structure_editor_test.dart test/private_project_states_test.dart -r expanded
flutter test --no-pub -r expanded
flutter test --no-pub --test-randomize-ordering-seed=12345 -r expanded
flutter test --no-pub --test-randomize-ordering-seed=103 -r expanded
flutter test --no-pub test/database_contracts_test.dart test/firestore_database_helper_test.dart test/firestore_repositories_test.dart -r expanded
flutter build web --no-pub --no-web-resources-cdn --no-wasm-dry-run --dart-define=UPCYCLE_FIREBASE_ENV=emulator --output=.dart_tool/b402-web-final
flutter build web --no-pub --no-web-resources-cdn --no-wasm-dry-run --dart-define=UPCYCLE_FIREBASE_ENV=emulator --output=.dart_tool/b402-web-probe --base-href=/probe/ --target=tool/database_sdk_probe.dart
firebase emulators:exec --project demo-upcycle --only auth,firestore "node tool/database_web_smoke.mjs .dart_tool/b402-web-final .dart_tool/b402-web-probe --workspace && node tool/database_web_smoke.mjs .dart_tool/b402-web-final .dart_tool/b402-web-probe --private-crud --project-progress && node --test tool/firebase_emulator_smoke.mjs"
firebase emulators:exec --project demo-upcycle --only auth,firestore "node tool/database_web_smoke.mjs .dart_tool/b402-web-final .dart_tool/b402-web-probe --project-progress"
git -c core.safecrlf=false diff --check
git diff --cached --name-only
```

## Evidence locations

- Flutter and emulator logs are under [`.dart_tool/b402-evidence/`](../.dart_tool/b402-evidence/).
- The final integrated run is `emulator.log`. The completed checklist presentation retest is `emulator-presentation.log`. Emulator port checks are in `teardown.log`.
- The Chrome journey captures `b402-tutorial-editor.png`, `b402-incomplete-checklist.png`, `b402-checklist-restart.png`, `b402-explicit-completion.png` and `b402-explicit-reopen.png`.
- Core source includes `lib/features/projects/{domain,data,application}/`, `lib/core/database/database_types.dart`, `lib/screens/project/{project_structure_editor,private_project_screen,private_project_feedback}.dart`, `lib/screens/my_projects/private_projects_content.dart`, `lib/widgets/project_card.dart` and `firestore.rules`.
- Targeted coverage is in `test/{firestore_repositories,project_structure_editor,design_system}_test.dart` and `tool/{firebase_emulator_smoke,database_web_smoke}.mjs`.
- Documentation includes `AGENTS.md`, `CHANGELOG.md`, `README.md`, and master documents 02 through 08.
