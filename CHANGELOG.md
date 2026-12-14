# Changelog

Upcycle Project Tracker & Education

This file records actual project changes and verified releases. Planned
functionality belongs in `docs/05_DEVELOPMENT_ROADMAP.md` and
`docs/06_TASK_TRACKER.md`. Product decisions belong in
`docs/07_DECISION_LOG.md`.

## \[Unreleased\]

### Conditional Phase 4 closure

- Recorded owner acceptance of the local corrective batch, TD-001,
  Android startup and authentication diagnostics, and 12 manual Android
  passes. The manual image check remains deferred and pending.
- Recorded partial acceptance of B4-03 and P4-07, with the existing
  account and managed-project deletion blockers preserved.
- Assessed B5-01 as conditionally ready for independent local
  development and recorded publication and release gates.

### Phase 4 corrective maintenance

- Recorded 12 passing owner Android checks, the deferred image test, and
  the outstanding cross-account and managed-deletion manual checks.
- Personalized Home from the current profile and clarified Community
  membership and email verification.
- Added material unit choices and a custom unit field, visible entry
  actions, accurate counts, and a responsive private-project editor.
- Added the local trusted project structure command. Larger drafts promote
  on save to ordered child records, with revision checks and server
  validation for checklist progress, completion and reopening.

### B4-03 — Private project documentation and media

- Added revisioned progress notes, history, cover images and progress
  photos through the private project workflow.
- Enabled Storage only in the local demo Firebase setup. Added a real
  image picker and preview, authenticated image reads, durable upload
  tickets and retryable cleanup of detached objects.
- Added an idempotent local seed for the five original demo projects.
  Documented projects remain protected from standalone deletion.
- Recorded B4-02 acceptance, the B4-03 dependency exception, the project
  capacity gate, and the separate Chrome and physical Android checkpoint.
- Verified the local workflow through fresh Chrome app sessions and
  server reads, including checklist and media persistence, authorization,
  safe deletion and detached media cleanup. Managed project deletion
  remains gated by trusted operations and retention.
- Fixed Android emulator-mode startup by registering the demo project
  as the default Firebase app required by the native Firestore SDK.

### B4-02 — Private project structure and progress

- Added typed materials and quantities, tools, and ordered required or
  optional tutorial steps. Existing private drafts can add structure
  without a migration.
- Added a persistent checklist, required-step progress, explicit
  completion and reopening. Firestore Rules enforce workflow and
  revision constraints on every authenticated write.
- Removed the prototype selector's direct Completed choice. Completed
  demo examples remain available for viewing.
- Recorded Option A, partial B3-02 acceptance and the B4-02 dependency
  exception. Account deletion is still required for final release.

### B3-02 — Account profile and workspaces

- Added persistent edits for the signed-in user's display name and bio.
  Account settings use Firebase email verification and require password
  confirmation before requesting a password reset from a signed-in session.
  Live account deletion remains gated by the privacy and retention policy.
- Added a Community and Education workspace picker. Eligible users can
  choose Learning or Teaching and restore their last authorized choice
  from the owner-scoped profile.
- Added Education route guards based on independently refreshed Firebase
  Auth claims. The app shows activation requirements and keeps enrollment
  and educator approval behind their trusted service boundaries.
- Recorded product-owner acceptance of B4-01, P4-01, P4-02 and the
  early Practical 2 checkpoint. Full P4-07 remains pending.

### B4-01 — Private project CRUD and Practical 2 checkpoint

- Added Firestore-backed user and project repositories through the shared
  DatabaseHelper. The Firebase UID scopes private reads and writes.
- Connected My Projects, private draft creation, details, editing and
  confirmed deletion to server data. Added account-scoped pagination,
  loading and retry states, revision-conflict recovery and safe duplicate
  submission handling.
- Kept Community examples on the demo path. Added local Chrome checkpoint
  coverage, including fresh app sessions with the same emulator.
- Recorded product-owner acceptance of B3-01 and P3-01.

### B3-01 / P3-01 — Firebase identity

- Made `demo-upcycle` the default local authentication environment. Added
  email/password registration and sign-in, session restoration and logout,
  verification links and password reset requests.
- Protected routes now wait for Firebase UID and an idempotent private
  account bootstrap. UID changes reset account-scoped views and the
  in-memory project store. Signed-out deep links resume after authentication.
- Removed displayed demo credentials, password reveal controls and plaintext
  password storage. Added typed failures, input validation and submission
  locking. Prototype identity requires explicit selection.
- Extended the Chrome emulator check to exercise the app's identity
  flow alongside the existing Firebase SDK and Rules checks.

### Phase 2 closure and execution planning — 2026-12-13

- Recorded product-owner acceptance of P2-05 and closure of the approved
  local Phase 2 foundation. All five Phase 2 tasks are Verified.
- Recorded the accepted analyzer, Flutter regression, database, Firestore
  rules, Chrome SDK and Web build evidence in the task tracker.
- Grouped the 42 remaining original tasks into 19 execution batches and
  kept the Phases 1 and 2 task structures. The original task traceability,
  milestone gates and early Practical 2 checkpoint are preserved.

See the [closure and batch register](docs/06_TASK_TRACKER.md#phase-2-local-foundation-closure).

### P2-05 — Security rules and access foundation

- Added authenticated owner rules for private profiles and standalone
  private project drafts. Rules check field allowlists, server times,
  schema version and project revisions. Unsupported paths remain denied.
- Added owner-scoped project indexes for newest-first lists with optional
  progress filtering. Client-created draft IDs include the owner UID so
  the transactional create can check its own namespace.
- Added the private project media staging interface and automated
  Firestore Rules and Chrome SDK verification against `demo-upcycle`.

See the [P2-05 evidence](docs/06_TASK_TRACKER.md#p2-05-implementation-evidence).

### P2-04 — Database architecture

- Added the shared Firestore `DatabaseHelper` for separate create, read,
  query, update and delete operations. It owns structured pagination,
  server timestamps, revision checks and typed failures.
- Added the initial `users/{uid}` and `projects/{projectId}` record codecs,
  limited client write payloads, and feature repository interfaces. Project
  ownership is immutable at the helper boundary.
- Wired the helper to the P2-03 Firebase bootstrap through Riverpod. The
  Firebase Auth UID scopes account state and expires delayed results on
  session changes.
- Added 18 isolated contract tests. The standard suite and both shuffled
  runs each passed 73 tests. Chrome verified typed denials for all five
  helper operations in signed-out and synthetic signed-in sessions.

See the [P2-04 evidence](docs/06_TASK_TRACKER.md#p2-04-implementation-evidence).

### P2-03 — Local Firebase foundation

- Added emulator-only Firebase initialization through Riverpod. Prototype
  mode remains the default. Emulator mode validates local configuration,
  connects both SDK clients to `demo-upcycle`, and reports typed startup
  failures.
- Pinned `firebase_core` 5.2.0, `firebase_auth` 7.1.0 and
  `cloud_firestore` 7.2.0. The prototype account and project flows still
  use their existing stores.
- Configured loopback Auth and Firestore emulators, default-deny Firestore
  rules and a synthetic smoke test. The REST and browser SDK checks
  verified emulator access and Firestore permission denial.
- Documented startup, shutdown, alternate ports and hosted approval gates.
  The analyzer reported zero diagnostics. Standard and both shuffled
  widget test runs passed 55 of 55.

See the [P2-03 evidence](docs/06_TASK_TRACKER.md#p2-03-implementation-evidence).

### P2-02 — Application architecture and routing

- Added a Riverpod application scope, injectable prototype session adapter,
  and account-scoped project state. Locked `flutter_riverpod` at 3.4.3 and
  `go_router` at 17.2.3.
- Moved screen navigation to named GoRouter routes with a stateful shell
  that retains the existing Community pill and tab state. Added guarded
  Education, Learning, and Teaching route contracts.
- Fixed logout after demo account deletion, registration, and re-login
  (DEF-003). Each logout clears the protected navigation stack.
- Isolated account and project test fixtures (DEF-008). The standard
  suite and both shuffled runs passed all 43 tests, and the gallery
  regression passed in isolation.

Verification is recorded under P2-02 in
[the task tracker](docs/06_TASK_TRACKER.md#p2-02-implementation-evidence).

### P2-01 — Design system foundation

- Centralized the approved palette, semantic colors, platform text styles,
  component dimensions, spacing, elevation and interactive states in the
  light Material 3 theme. Plus Jakarta Sans remains the locally bundled
  target after license and asset verification.
- Added responsive page gutters and reusable loading, error and retry,
  empty and populated content presentation. Gallery and My Projects now
  reuse the empty presentation and the shared project card.
- Standardized the existing controls and project cards. Preserved the
  compact floating pill and added visible focus, selected tab semantics
  and an indicator.
- Applied the approved page-two onboarding copy (DEF-009), retained all
  three assets, and made short layouts scrollable with scaled text.

Verification and remaining findings are recorded under P2-01 in
[the task tracker](docs/06_TASK_TRACKER.md#p2-01-implementation-evidence).

### Documentation

- Prepared the initial product requirements, system architecture, UI/UX
  guidelines, database design, development roadmap, task tracker,
  decision log and testing guidelines (v1.0 drafts).
- Prepared root-level `AGENTS.md`, `README.md` and this changelog for
  adoption in the repository.
- Recorded the agreed product direction: Community and Education
  workspaces, unified visual identity, hybrid publishing, educator-only
  engagement classification, feature-based development and Firebase with
  a Python ML service.

### Phase 1 closure — 2026-12-13

- Synchronized the owner-approved architecture, two Education contexts,
  enrollment methods, project lifecycle rules and documentation governance.
- Recorded the approved sequencing, including early standalone deletion
  and the Practical 2 checkpoint, while preserving all 52 task IDs.
- Closed the audit and preparation phase with P1-01 through P1-05 Verified.
  P2-01 is Ready for separate authorization.

### Verification status

- Baseline `320a6df5d64bd4224229912cd989e0edd24debc4` records the prototype
  snapshot. P1-03 recorded zero analyzer diagnostics, widget results of
  14 passed / 1 failed in standard order and 11 passed / 4 failed when
  shuffled, an isolated gallery failure, and successful web and ARM64 debug
  builds. The default Android build failed on missing cached engine variants.
- Physical Android is the preferred native verification path and remains
  unverified. Emulator diagnosis and repair and Firebase configuration are
  deferred. No implementation, deployment or dependency change is claimed
  by this closure.

## Historical baseline — Practical 1 prototype

The existing Flutter prototype is the starting point for further
development. Previously reported functionality includes onboarding,
authentication UI, community gallery, project details and tutorials,
project creation/editing, personal project lists and profile/account
screens using prototype data. These are historical descriptions, not
newly verified release claims.

The tracker records the Phase 1 source, build and runtime evidence,
including the accepted prototype baseline. Historical release dates and
production availability remain unverified.

## Release policy

The planned milestones below are not released versions. Promote a
milestone to a dated release entry only after its roadmap exit gate is
verified and the product owner approves the release.

| Target | Milestone             |
|--------|-----------------------|
| V0.1   | Functional Foundation |
| V0.2   | Community Edition     |
| V0.3   | Education Edition     |
| V0.4   | Intelligent Edition   |
| V1.0   | Complete Product      |

Use `Added`, `Changed`, `Deprecated`, `Removed`, `Fixed`, `Security` and
`Documentation` headings as applicable. Keep entries concise and
user-relevant. Record task IDs and evidence references when useful.
Never include secrets, private student data or credentials.

Use actual release dates in YYYY-MM-DD format. Keep the newest release
first, below Unreleased. Version numbers must agree with the release
configuration and Git tags where applicable; do not modify
`pubspec.yaml` solely to match a planned milestone.

## Entry template

``` markdown
## [Unreleased]

### Added
- <actual change> (Task: <ID>)

### Fixed
- <actual fix> (Task: <ID>)

### Verification
- Evidence: <test report or tracker reference>
- Limitations: <remaining issues, if any>
```

For an approved release, move the relevant entries under
`## [version] - YYYY-MM-DD`, record the actual release commit/tag and
verification evidence, and retain a new Unreleased section. Do not mark
blocked or untested work as verified.

## Maintenance

Codex updates this file only for changes actually made within an
authorized task. The task tracker remains the source of task status and
detailed evidence. The decision log remains the source of approved
architectural and product decisions. During the audit, reconcile this
initial draft with any existing changelog rather than overwriting valid
historical records.
