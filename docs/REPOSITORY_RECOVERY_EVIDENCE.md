# Repository recovery and Phase 4 verification

**Date:** 2026-12-14
**Scope:** DIAG-001 recovery, workspace JDK configuration, documentation,
and targeted verification. B5-01 remains Not Started.

## Recovery and preservation

The verified preflight found detached `19d8ea0` during an interactive
rebase of `main`. The original HEAD, local `main`, and local
`origin/main` tracking ref all resolved to `15452b3`. The index had no
conflicts or staged changes, and there were no path collisions with the
target. The encrypted recovery bundle was authenticated and all 676
inventoried files, including 501 Git metadata and object files, matched
the live repository before the approved abort. The separate
[verification logs](../.dart_tool/repository-recovery-verification-2026-12-14/)
contain only operational evidence.

Executed `git rebase --abort` from the verified root. The rebase metadata
cleared, HEAD attached to `main` at
`15452b32580a1835007514f0fa6ce25bc1f130ec`, and `6261f12` remained an
ancestor. The application, dependency files, backend configuration,
Firestore and Storage Rules, callable, test and harness content matched
`6261f12`. Git-normalized comparison confirmed that the generated
plugin registrants also match. All 19 existing master and historical
document files matched the preflight backup before documentation edits.
The academic DOCX files were preserved. There were no staged or remote
changes.

## Documentation and IDE

- Recovered `CHANGELOG.md` from `6261f12`, then recorded this approved
  recovery. Resolved the conflict markers already committed in README
  by keeping the newer project documentation and aligning the local
  run instructions with the restored application.
- Recovered the [original design reference](../documentation/UI_UX_Design_Reference.png)
  from `5f3313f`. The restored file hashes to Git blob
  `8ef740c93b769352df5f3a95b462caf245a44442`.
- Reconstructed [AGENTS.md](../AGENTS.md) from the current master
  documents and accepted decisions, using the historical Git copy for
  workflow structure. The verified recovery bundle contained no root
  instructions and the older private backup could not be read. No exact
  latest copy was established.
- The later `.gitignore` change makes local documentation, instructions
  and the recovered reference visible to Git. It retains exclusions
  for environment files, keys, local Firebase overrides and generated
  dependencies. Any future inclusion or publication of local documents
  should be reviewed explicitly. The ignore rules were preserved.
- Confirmed Flutter 3.44.0 and Dart 3.12.0 from the installed executables.
  The SDK directory name still contains `3.38.9`. Set the existing
  workspace's `java.import.gradle.java.home` to the Android Studio JBR.
  Gradle 9.1.0 reported JDK 21.0.10 and the offline Android configuration
  check passed. Kotlin compatibility and deprecation warnings remain.
- The previous Java extension logs recorded an import on Java 11.
  The recovery confirmed the workspace setting and Gradle configuration,
  while the VS Code Problems panel and live Java import remain unverified.
  Open the parent `Session 1` folder in VS Code so its workspace setting
  applies. Refresh Gradle projects, then open **Problems** with
  `Ctrl+Shift+M`, clear filters and inspect the Source, Code and file
  location. If Dart still shows a problem, run **Dart: Restart Analysis
  Server** once and compare the entry with the analyzer log. The
  **Java** and **Gradle for Java** Output channels show import failures.
  **Source Control** shows any separate Git decorations.

## Fresh verification

| Check | Result |
|---|---|
| `flutter analyze --no-pub` | Zero diagnostics |
| Targeted Flutter tests | 68/68 passed |
| Firestore and Storage Rules | 31/31 passed |
| Firebase Functions callable integration | 3/3 passed |
| Offline Android Gradle configuration | Passed on JDK 21.0.10 |
| Emulator teardown | Isolated ports closed, owner/default ports unchanged |

The targeted test command used these existing test files:

```text
flutter test --no-pub -r expanded test/firebase_initialization_test.dart test/routing_session_test.dart test/workspace_access_test.dart test/database_contracts_test.dart test/firestore_database_helper_test.dart test/firestore_repositories_test.dart test/project_documentation_repository_test.dart test/private_project_states_test.dart test/project_structure_editor_test.dart
```

The isolated suite ran with `demo-upcycle`, the emulator config and
identical copies of the Rules and callable. It used loopback ports
29099 (Auth), 28080 (Firestore), 29199 (Storage), 25001 (Functions),
24400 (Hub), 24500 (logging), and 29150 (Firestore WebSocket). From the
isolated copy, the command was:

```text
firebase emulators:exec --config firebase.json --project demo-upcycle --only auth,firestore,storage,functions "node --test --test-concurrency=1 ../../../tool/firebase_emulator_smoke.mjs ../../../tool/versioned_project_emulator_smoke.mjs"
```

The restored source and the tests cover authenticated account scope,
profile and project reads and writes, standalone deletion, private notes
and media, structure ordering, trusted checklist completion and
reopening, TD-001 migration and revision conflicts, and authorization
denials. Stored evidence from the [corrective batch](PHASE_4_CORRECTIVE_EVIDENCE.md)
supplies the previously accepted full and shuffled 98-test runs, Chrome
identity and SDK scenarios, and eight-entry fresh-session persistence.
Those and the earlier owner manual checks were not rerun in this batch.

## Status and next gate

The authoritative count is 18 Verified original tasks out of 52. P4-05
remains In Review, so it does not contribute to the Verified count.
There are 66 requirements and 29 planned execution units, with 13 units
complete. P3-02 and P4-06 remain Blocked. P4-07 remains In Review and
partially accepted. B3-02 and B4-03 remain partially accepted. Phase 3
is incomplete, Phase 4 is conditionally closed for sequencing and full
V0.1 acceptance remains open.

B5-01 is Conditionally Ready for separately authorized local
P5-03 → P5-01 → P5-02. Media and archive policy approval and verified
publication security remain activation gates. Account and managed
deletion, retention, hosted deployment, manual Android image upload,
corrective APK runtime, manual cross-account isolation and managed
deletion protection, and full owner Chrome verification remain open.
[Readiness and release dependencies](B5-01_READINESS.md)
