# B5-01 local verification and owner review

**Initial evidence, 2026-12-15 · Technical and visual review accepted**

The activation hold and proposed policies below describe the first
review. See [ordinary-account lifecycle evidence](B5-01_LIFECYCLE.md)
for the subsequent authorization, results and remaining gates.

The preflight found `main` at `15452b3`, with `6261f12` an ancestor
and an empty index. The existing README, generated plugin registrant
changes, untracked local guidance, master documents and academic
references were present before work. DIAG-001 was accepted by the
owner, including the disappearance of the red Explorer indicators.
The implementation followed P5-03 → P5-01 → P5-02. No recovery,
deployment, project initialization or Git history operation was performed.

## New verification

[Selected runner output, including all 47 emulator cases](evidence/b5-01/checks.txt)
and [local logs](../.dart_tool/b501/) distinguish these results from
the earlier [Phase 4 evidence](PHASE_4_CORRECTIVE_EVIDENCE.md).

| Local check | Result |
|---|---|
| Flutter 3.44.0 and Dart 3.12.0, `flutter analyze --no-pub` | Zero diagnostics |
| Targeted Flutter run with ordinary publication controls disabled | 48/48 |
| Community suite with fixture controls enabled, fake repository | 10/10, including preview, cancel, retry with the same key, publish and archive confirmation |
| Consolidated Flutter regression | 108/108 standard, 108/108 seed 12345, 108/108 seed 103 |
| Firebase Auth, Firestore, Storage and Functions emulators | 47/47 total, none skipped. 31 existing Rules cases, three private callable cases and 13 new publication, access, lifecycle and query cases |
| Web release build and headless Chrome 158.0.8127.108 | Passed. Three synthetic creators, separate signed-in reader, live Home and Explore, prefix, no results, reset, category, detail and both photos |
| Physical Android | ADB listed no attached devices. No install, reverse mapping or device run |

The targeted, fixture and full Flutter runs overlap. The historical
68/68 targeted, 98/98 standard and shuffled runs and 12 owner Android
passes belong to earlier scopes. No new owner manual pass is claimed.
The former Web identity, SDK, workspace and private CRUD checks remain
historical. This Chrome run used the new Community scenario.

## Capacity and safety

P5-03 covers COM-05, COM-10, PRJ-07–08 and NFR-01–02 within the
synthetic exception. The [physical schema](04_DATABASE_DESIGN.md#44-local-publication-contract)
defines separate public cards and protected manifests, immutable chunks,
source associations and command receipts. Signed-out requests, foreign
owners, absent grants, stale revisions, incomplete checks, unsupported
schemas and academic or remake relationships fail closed.

A preview binds public content, the profile attribution, the source
revision, two selected image references and generations. The trusted
command re-reads records in the final transaction. Duplicate keys
return the previous result or conflict on changed input. The suite
raced distinct keys, simultaneous delivery of one key, and reopening
against publication. It checked direct-write denial, archive revocation,
newer-revision republication with the same ID, private changes after
publication, protected history and deletion denial for both schemas.

| Synthetic source | Projected UTF-8 JSON | Chunks | Final writes | Elapsed in combined suite |
|---|---:|---:|---:|---:|
| 72 rows, ordinary repeated workshop instructions | 23,703 B | 3 | 7 | 1,311 ms |
| 240 rows, one material and 239 steps with 120/1,200 four-byte characters and a 10,000-character description | 1,317,273 B | 10 | 14 | 2,063 ms |

Elapsed time includes building the fixture, preview, publication and
detail read on this machine. The source rows were seeded directly for
these capacity tests. They do not establish maximum editor-save,
device, hosted performance or sustained concurrency capacity. The
projection budget helper accepted exactly 1,400,000 serialized bytes
and rejected the next byte. Tests rejected row 241, an instruction of
1,201 characters, missing rows, invalid images, mismatched types, stale
links, changed generations and a 4,097-pixel side. Staging recovery
used an intentionally partial synthetic prefix. Its head and media
were inaccessible until retry succeeded. No destructive cleanup ran.

The service decodes and strips source metadata with pinned Sharp 0.35.6.
The test verified EXIF removal and denial of direct object access.
Publication image reads return only current authorized bytes. No
Storage Rules changes were needed. The combined run emitted Node 24
`MaxListenersExceededWarning` warnings on PassThrough streams. A
standalone loopback response of 130,000 bytes reproduced this in
`teeny-request` under the Storage SDK. The checks passed. Investigate
the dependency and measure sustained memory use before activation.

## Discovery and search

P5-01 covers COM-01, COM-02, COM-04 and COM-10. Home greets the signed-in
reader and summarizes the bounded first private page separately from
recent published work. Explore and detail use authenticated active
heads and version-checked callable reads. Private drafts and catalog
examples are never combined with discovery. The fixture marker stays
visible. No engagement data is generated.

P5-02 covers COM-03 and NFR-08. Browse newest first or title A–Z, with
one optional category and one difficulty. **Title starts with** uses
a trimmed, lowercased prefix of up to 80 Unicode code points. The
server stores an NFC-normalized lowercased title. The client does no
accent folding or locale-specific matching. Typing waits 350 ms and
submit applies immediately. Prefix queries use title order. They do
not search interior words, descriptions, materials, creators or fuzzy
matches. No full-text engine, paid search or client collection scan.

DatabaseHelper applies the published constraint, range and equality
filters, page size 12 and ascending document ID tie-breaker. A full
page may need one additional empty request to confirm the end. Tests
checked all eight combinations against the index definitions and
emulator, 27 matching equal-key rows over three pages, filtered-out
and archived records, stale responses, pagination retry and reset.
Hosted composite index provisioning and enforcement remain unverified.

## Visual review

The images are Flutter app captures at logical viewport sizes, with
the Firebase emulator warning visible. The first capture revealed an
overlap with phone navigation. The corrected layout reserves the notice
area. A fresh run verified visible navigation and loaded image labels.

| View | 390 × 844 Chrome | 1440 × 960 Chrome |
|---|---|---|
| Home | [Phone](evidence/b5-01/mobile-home.png) | [Desktop](evidence/b5-01/desktop-home.png) |
| Explore | [Phone](evidence/b5-01/mobile-explore.png) | [Desktop](evidence/b5-01/desktop-explore.png) |
| Tutorial | [Phone](evidence/b5-01/mobile-detail.png) | [Desktop](evidence/b5-01/desktop-detail.png) |
| Prefix results | Covered by widget interactions | [Desktop prefix](evidence/b5-01/desktop-prefix.png) |

The [synthetic fixture sheet](../tool/fixtures/workshop.png) and
[imagegen prompt](../tool/fixtures/README.md) produced three pairs of
distinct images. The fixture script uploads them before invoking the
trusted commands. Chrome recorded six Auth, 21 Firestore and 11 Functions
requests, zero direct Storage requests and four static SDK loads. The
harness denied unexpected origins. No hosted Firebase data was used.
Widget checks also exercised 320-pixel width at 200% type, 700 and 1280
pixels, and a 1200-pixel tutorial. Full assistive-technology review
and device-specific image UX remain open.

## Repeatable checks

Use PowerShell 7 from the Flutter checkout, Node 24, the locked Functions
dependencies, Firebase CLI, JDK 21 and Chrome. The helper uses the local
Windows JDK and Chrome paths. For a fresh dependency install use
`npm.cmd --prefix functions ci --ignore-scripts`. The helper copies the
Functions dependencies to an isolated working directory on first use.
Recreate that disposable working copy if changing the dependency lock.
The script reserves loopback Auth 39099, Firestore 38080, Storage 39199,
Functions 35001, Hub 34400, logging 34500 and WebSocket 39150. It aborts
on a port collision. No owner data import, clearing or export occurs.
The CLI stops its own instances on exit.

```powershell
flutter.bat test --no-pub --dart-define=UPCYCLE_PUBLICATION_FIXTURES=true -r expanded test/community_discovery_test.dart
flutter.bat test --no-pub -r expanded test/community_discovery_test.dart test/database_contracts_test.dart test/firestore_database_helper_test.dart test/private_project_states_test.dart test/routing_session_test.dart test/project_structure_editor_test.dart
flutter.bat analyze --no-pub
flutter.bat test --no-pub -r expanded
flutter.bat test --no-pub -r expanded --test-randomize-ordering-seed=12345
flutter.bat test --no-pub -r expanded --test-randomize-ordering-seed=103
./tool/b501_local.ps1 -Suite all
flutter.bat build web --no-pub --no-web-resources-cdn --output .dart_tool/b501/web --dart-define=UPCYCLE_FIREBASE_ENV=emulator --dart-define=UPCYCLE_FIREBASE_AUTH_PORT=39099 --dart-define=UPCYCLE_FIREBASE_FIRESTORE_PORT=38080 --dart-define=UPCYCLE_FIREBASE_STORAGE_PORT=39199 --dart-define=UPCYCLE_FIREBASE_FUNCTIONS_PORT=35001 --no-wasm-dry-run
./tool/b501_local.ps1 -Suite chrome
```

The fixture define is for the controlled widget suite. It cannot grant
a user permission. The author command additionally checks the demo
environment, isolated ports and per-project administrator grant.
`-Suite publication` runs only the publication integration file.

## Repository integrity

The [file inventory and selected output](evidence/b5-01/checks.txt) list
54 paths within this batch, including prior local documents updated in
place. The reconstructed guide retains its provenance. The previous
registrant differences and academic files were left alone. HEAD and
branch are unchanged, no paths are staged and `git diff --check`
passed. Storage Rules, the default emulator config and Flutter
dependency files are unchanged. The isolated ports closed after testing.
The original default service ports had no listeners before or after.

## Disposition

The [tracker](06_TASK_TRACKER.md) retains 66 requirements, 52 original
tasks and 29 execution units. P5-03, P5-01, P5-02 and B5-01 are In Review.
There are 18 Verified, five In Review, two Blocked and 27 Not Started
tasks. There are 13 completed, two partially accepted, one In Review
and 13 Not Started execution units.

P3-02 and P4-06 remain Blocked. P4-05 and P4-07 remain In Review.
P4-07, B3-02 and B4-03 retain partial acceptance. Phase 3 is incomplete,
Phase 4 conditionally closed for sequencing and V0.1 acceptance open.
Pending gates include account and managed deletion, retention,
[media and archive policy](B5-01_POLICY.md), production authorization,
manual Android image selection and upload, corrective APK runtime,
manual cross-account and managed-deletion checks and full owner Chrome
verification. No user final-result upload, purge worker or hosted
publication was activated.

B5-02 remains Not Started. P5-04 requires Verified P5-01 and P5-03.
P5-05 requires Verified P5-02 and P5-04. Stable publication, version
and creator IDs provide references for future lineage and social
records. No remake, bookmark, collection, engagement, moderation or
Education workflow was added.
