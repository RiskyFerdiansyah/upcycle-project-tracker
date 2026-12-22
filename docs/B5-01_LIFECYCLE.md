# B5-01 lifecycle review

**Tested 2026-12-15 · Synthetic local scope · Verified by owner 2026-12-18**

The owner accepted the [first technical and visual review](B5-01_EVIDENCE.md)
and approved the [local policy](B5-01_POLICY.md), [UI schedule](03_UI_UX_GUIDELINES.md#approved-community-improvements)
and ordinary synthetic-account testing. [Decision record](07_DECISION_LOG.md#b5-01-owner-decision-on-2026-12-15-recorded-before-lifecycle-implementation).
No production publication, real data, historical purge or later batch is authorized.

## Verification on 2026-12-15

[Selected runner output](evidence/b5-01-lifecycle/checks.txt) ·
[Working files changed in this extension](evidence/b5-01-lifecycle/changed-files.txt)
· [Local logs](../.dart_tool/b501/)

The accepted baseline was 108 Flutter tests, 47 backend scenarios and
48 focused Flutter tests. The following checks were run again for the
lifecycle extension. Focused, fixture and full runs overlap.

| Check | Result |
|---|---|
| Analyzer | Zero diagnostics |
| Full Flutter regression | 117/117 standard, 117/117 seed 12345, 117/117 seed 103 |
| Focused Flutter | 57/57 including nine new lifecycle tests |
| Fixture-only UI configuration | 10/10 |
| Firebase emulator backend | 57/57 including the original 31 Rules, 3 private structure and 13 publication scenarios plus 10 new lifecycle scenarios |
| Two-account Chrome 158 release web journey | Passed after correcting sign-out disposal. No browser exception, blocked origin or direct Storage request. Eight screenshots retained. |
| Physical Android | No device listed by ADB. Manual gaps remain. |

The largest synthetic projection exercised again was 240 entries,
1,317,273 JSON bytes and ten chunks. The 72-entry case used three chunks.
These results establish local examples only. The backend output also
included expected denial diagnostics from negative private Storage tests.
Storage Rules were unchanged. The dedicated performance probe intentionally
reproduces the old listener warnings. The combined backend and final
journey did not reproduce them.

The journey recorded 12 callable image requests across three visits
to Home, Explore and detail. Each visit requested one thumbnail for
Home, one for Explore, one cover and one final image. These are separate
route lifetimes. The overlapping-view test verifies one in-flight read
and a fresh read after an account change.

The preflight and final checks found `main` at `15452b3` with an empty
index. This extension builds on the existing uncommitted implementation.
The 49-file inventory covers source, tooling, tests, dependencies and
documentation. The evidence folder is listed separately. No owner data
was imported, exported or erased.

## Local assessment

| Task | Evidence for final owner review |
|---|---|
| P5-03 · Verified | Separate owner inputs, explicit completion, authoritative steps and revision, exact rendered preview and consent, protected version and media pins, recovery, archive, new-version republication and staging cleanup. |
| P5-01 · Verified | Home, Explore and detail exercised with a second ordinary account. Cross-account private reads and mutation denied. Remote archive invalidates an open tutorial. |
| P5-02 · Verified | UI-004 uses Search project titles with a first-words hint. UI-005 adds a draggable scrollbar. UI-006 uses a chevron with View tutorial semantics. Existing indexed filters and cursors remain bounded. |

Search matches a lowercased title prefix, with optional category and difficulty.
A prefix uses title order. Otherwise choose newest or title order. Pages
hold up to 12 records. No substring, full-text, fuzzy or tutorial-body
search is offered. Emulator results do not establish hosted index behavior.

## What the owner can review

All images below are captures of the local release web app with synthetic
accounts. The two input files come from the [existing synthetic sheet](../tool/fixtures/README.md).
No account received a project fixture grant. The harness creates ordinary
Auth accounts and active profiles, then signs in through Flutter. It
creates the private project and edits its material, tool and required step
through the UI. Completion alone creates no publication.

| Stage | Capture |
|---|---|
| Choose and confirm both photos | [Selections](evidence/b5-01-lifecycle/selection.png) |
| Check the exact tutorial and give permission | [Preview](evidence/b5-01-lifecycle/preview.png) |
| Confirm authoritative version 1 | [Published](evidence/b5-01-lifecycle/published.png) |
| Discover as another account | [Desktop Home](evidence/b5-01-lifecycle/reader-home.png) · [Mobile Explore](evidence/b5-01-lifecycle/reader-explore.png) |
| Read the authorized version | [Tutorial](evidence/b5-01-lifecycle/reader-tutorial.png) |
| Archive, reopen, complete and consent again | [Archived](evidence/b5-01-lifecycle/archived.png) · [Version 2](evidence/b5-01-lifecycle/republished.png) |

The journey restarts Chrome with a fresh profile after the first private
ticket and again after publication. A confirms the restored upload, sees
the server-confirmed publication and archives it through the UI. B sees
empty discovery and cannot retrieve version 1 or any of its three images.
A reopens and explicitly completes again. No text edit is required. The
second preview creates version 2 under the same ID. B can read only the
new version. A final independent owner command archives version 2 while
B has it open to check live revocation. Previously delivered bytes,
screenshots and external copies cannot be recalled.

## Safety and recovery

- The opt-in client requires a fixed loopback configuration. The service
  independently checks the demo project, emulator runtime, exact local
  hosts, authenticated token audience, protected suite marker, owner,
  active profile and project revision. Default builds stay closed.
  The fixture-only route remains separately authorized.
- The ordinary path never reads progress logs or the private documentation
  cover. Bounded JPEG/PNG processing rotates the image, uses an off-white
  PNG matte and emits fresh RGB JPEG pixels. The local raw file guard is
  20 MiB. The processed input limit remains 5 MiB and 4096 pixels per
  side on the server. The service independently decodes and checks the
  real type, output dimensions, 768 KiB limit, generations and hashes.
  Exact or identical normalized photos are rejected. This is not a
  perceptual similarity check.
- Progress identifies preparation, upload and verification. Cancellation
  during a transfer discards the pending selection after the call returns.
  A single owner-only ticket stores the normalized JPEG before the
  separate Storage confirmation. Interrupted confirmation can be resumed
  from a fresh app process. If no bytes reached the service, retry while
  open or choose the file again. No shared device photo history is saved.
  Replacing either slot preserves the previous input until confirmation.
- The digest covers the projection, selected revisions, private source
  revision, creator, generations, input hashes and rendered hashes. The
  server requires matching consent on an ordinary publish. A changed
  digest cannot reuse consent. The stable request key is reconstructed
  from the source, lifecycle revision and preview digest or archive
  operation. A new session requires fresh permission before retrying.
  Authoritative status resolves a lost success response. A separate durable
  signature and result survive future receipt expiry.
- The [worker](../functions/publication_cleanup.js) is restricted to the
  loopback operator process. It claims expired staging, fences further
  writes and commits, and rechecks protected references, canonical paths
  and pins before generation-conditioned deletion. Missing objects are
  safe on retry. Unpinned existing objects and conflicting references are
  quarantined. No private inputs, project attachments, committed versions,
  audit rows or backups are eligible. [Operations and escalation](B5-01_POLICY.md#local-cleanup-operations)
  remain separate from future retention enforcement.

## UI-012 findings

The controlled probe reads the same 335,174-byte synthetic JPEG 16 times
per path with Node garbage collection enabled. Request counts come from
Node HTTP and Undici diagnostic channels. No warnings are suppressed.

| Emulator byte read | GETs | Delivered bytes | Warnings | Median | p95 | Heap delta after GC |
|---|---:|---:|---:|---:|---:|---:|
| Admin SDK download | 16 | 5,362,784 | 32 | 13.36 ms | 30.98 ms | +942,528 B |
| Bounded server read | 16 | 5,362,784 | 0 | 15.78 ms | 51.94 ms | +928,120 B |

A single SDK download reproduced both warnings on the same PassThrough.
The trace enters the Node pipeline via `teeny-request/build/src/index.js`
line 470. The 11th error and close listeners triggered warnings.
Zero warning-emitter weak references remained live after collection.
One GET per read and equal bytes show no duplicated transfers from that
pipeline. The probe performs no image decoding. Its slower bounded path
supports a listener fix only. These small samples cannot establish
long-term memory behavior or production throughput.

Only the emulator service reads the fixed local Storage endpoint. It
rejects redirects, bounds size and time and checks generation before and
after delivery plus the copy digest. The authenticated callable still
checks exact active version and active profile on both sides of the read.
There are no signed URLs, reusable download links or client Storage reads.

A separate Chrome failure reproduced a Firestore permission denial at
sign-out. The original asynchronous loop could wait on a quiet listener
after the route closed. The corrected stream forwards cancellation and
closes on error. A limit-one active-head watch is shared per visible
publication. Each version and slot shares a Riverpod request while in
use. Decoded images are evicted after their last viewer leaves. Reopening
a route or switching accounts reauthorizes the image. No cross-account
byte cache or persistent image cache was introduced.

## Reproduction

Use PowerShell 7 from the Flutter checkout with the existing Flutter,
Node, Java, Firebase CLI, Functions packages and Chrome prerequisites.
All services use disposable `demo-upcycle` instances with no data import
or export. The helper refuses occupied ports. Use only synthetic accounts.

```powershell
flutter.bat analyze --no-pub
flutter.bat test --no-pub -r expanded test/community_discovery_test.dart test/publication_lifecycle_test.dart test/database_contracts_test.dart test/firestore_database_helper_test.dart test/private_project_states_test.dart test/routing_session_test.dart test/project_structure_editor_test.dart
flutter.bat test --no-pub --dart-define=UPCYCLE_PUBLICATION_FIXTURES=true -r expanded test/community_discovery_test.dart
flutter.bat test --no-pub -r expanded
flutter.bat test --no-pub -r expanded --test-randomize-ordering-seed=12345
flutter.bat test --no-pub -r expanded --test-randomize-ordering-seed=103
./tool/b501_local.ps1 -Suite backend
./tool/b501_local.ps1 -Suite perf
flutter.bat build web --no-pub --no-web-resources-cdn --output .dart_tool/b501/lifecycle-web --dart-define=UPCYCLE_FIREBASE_ENV=emulator --dart-define=UPCYCLE_FIREBASE_AUTH_PORT=39099 --dart-define=UPCYCLE_FIREBASE_FIRESTORE_PORT=38080 --dart-define=UPCYCLE_FIREBASE_STORAGE_PORT=39199 --dart-define=UPCYCLE_FIREBASE_FUNCTIONS_PORT=35001 --no-wasm-dry-run --dart-define=UPCYCLE_LOCAL_PUBLICATION=true
./tool/b501_local.ps1 -Suite journey
```

For an optional interactive review use `./tool/b501_local.ps1 -Suite review`.
In another shell, start Flutter with the same defines. Use new synthetic
accounts only. The review suite exits after an hour or on Ctrl+C.

```powershell
flutter.bat run -d chrome --dart-define=UPCYCLE_FIREBASE_ENV=emulator --dart-define=UPCYCLE_FIREBASE_AUTH_PORT=39099 --dart-define=UPCYCLE_FIREBASE_FIRESTORE_PORT=38080 --dart-define=UPCYCLE_FIREBASE_STORAGE_PORT=39199 --dart-define=UPCYCLE_FIREBASE_FUNCTIONS_PORT=35001 --dart-define=UPCYCLE_LOCAL_PUBLICATION=true
```

## Review boundary

The owner accepted P5-03, P5-01, P5-02 and B5-01 under Prompt 28.
The [current task register](06_TASK_TRACKER.md#3-baseline-summary)
records subsequent progress. The verification below remains local.

P3-02 and P4-06 are Blocked. P4-05 and P4-07 are In Review. B3-02
and B4-03 remain partially accepted. Phase 3 is incomplete, Phase 4 is
conditionally closed for sequencing and full V0.1 acceptance is open.
No authorized Android device was listed. Earlier owner Chrome and physical
Android checks remain open. The automated runtime check does not close
them. OPEN-011, real-data enforcement, account and managed deletion,
hosted deployment, service identity, least privilege, production tokens,
quota and contention, hosted indexes and supported devices remain gates.
