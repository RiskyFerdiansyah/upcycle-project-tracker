# AGENTS.md — Upcycle Project Tracker & Education

**Provenance.** Reconstructed on 2026-12-14. The latest approved file
was absent from the reachable recovery baseline and the verified backup.
This guide uses the current master specifications and owner decisions,
with the historical Git copy as a reference for workflow structure.

## Product and authority

Develop the existing Flutter app into a Community upcycling project
platform and a project-based Education workspace. Preserve accepted
features, original assets and historical academic material. Practical 2
is an intermediate milestone.

Follow explicit owner authorization and [approved decisions](docs/07_DECISION_LOG.md).
Use the [PRD](docs/01_PRODUCT_REQUIREMENTS.md) for requirements,
[architecture](docs/02_SYSTEM_ARCHITECTURE.md) for component boundaries,
[UI/UX guidelines](docs/03_UI_UX_GUIDELINES.md) for interface behavior and
[database design](docs/04_DATABASE_DESIGN.md) for data contracts. Use the
[roadmap](docs/05_DEVELOPMENT_ROADMAP.md) for milestone gates, the
[tracker](docs/06_TASK_TRACKER.md) for original task acceptance and batch
sequencing, and the [testing guidelines](docs/08_TESTING_GUIDELINES.md)
for evidence. Draft proposals require approval when they change product
scope, policy, or architecture. Resolve discrepancies with the owner
when they affect authorized work. Historical Practical 1 material
records the prototype.

## Architecture, safety and privacy

- Use Material 3 and the shared tokens, eco palette, onboarding
  illustrations and accessible responsive components. Preserve the
  Community destinations Home, Explore, Projects and Profile.
- Use Riverpod for state and dependency injection and GoRouter for
  guarded navigation. Keep feature presentation, domain and data
  boundaries. Use Screen → Controller or Provider → Repository →
  DatabaseHelper or service adapter. Keep Firestore query construction
  in the database agent and use typed records and explicit serialization.
- Use Firebase Auth UID for account scope. Community is the default
  workspace. Education offers Learning and Teaching for eligible users,
  including dual-role users. Backend class membership governs access.
  Use the approved class code and individual invitation contracts and
  trusted educator verification. Clear private state on logout and UID
  change.
- Keep projects private by default. Progress, publication, submission
  and assessment are independent states. Validate explicit completion
  against a nonempty satisfied required checklist and allow explicit
  reopening. Preserve revision guards, ownership and legacy/versioned
  compatibility. Keep private projects, versioned publication
  snapshots, and submission evidence separate. Remakes retain creator
  and source attribution. Educational publication requires educator
  approval and student consent for the same eligible version.
- Keep default-deny Firestore and Storage Rules. Enforce access and
  validate privileged fields on the backend. Keep account and managed
  deletion behind approved trusted operations and record-specific
  retention. Limit standalone deletion to eligible private drafts.
  Keep live academic and private media restricted and use synthetic
  data on the local emulator. Hosted services, billing, and deployment
  require separate owner authorization. Keep secrets out of Git,
  screenshots, evidence and logs.
- Python owns ML preprocessing and inference. Keep Streamlit separate
  from the operational app. Require validated parity, sufficiency,
  versioned outcomes and approved access before enabling inference.
  Students see their progress and feedback. Only authorized educators
  may see engagement classifications for their own classes. Never use
  the labels as automatic grades or collect real student activity
  without approved policy.

## Batches, verification and evidence

1. Confirm the authorized task IDs, scope, dependencies, Git state and
   prior evidence. Inspect relevant files and preserve unrelated changes.
2. Use the approved batch register for Phases 3–9 and the individual
   tasks for Phases 1 and 2. Implement authorized tasks in dependency
   order. Stop at a safe boundary when a prerequisite is missing.
3. Use focused changes and reuse existing contracts. Verify actual
   behavior, including denied authorization, lifecycle, persistence,
   failure states, and responsive accessibility. Run `flutter analyze`
   and applicable unit, widget, emulator and integration checks.
   Record commands, results, and checks left unverified. Reuse accepted
   evidence where the covered implementation is unchanged.
4. Preserve the early Practical 2 order `P3-01 → P4-01 → P4-02 →
   early P4-07`. Capture real owner-scoped CRUD, server-confirmed restart
   persistence, typed records, centralized data access, and the
   repository-backed FutureBuilder with loading, error, empty and
   populated states. Cache its Future outside builds and refresh after
   confirmed mutations. Keep the early academic checkpoint distinct
   from full P4-07 and V0.1 acceptance.
5. Update the tracker, changelog and affected documents. Maintain the
   original 66 requirements, 52 tasks and 29 execution units. Apply the
   task vocabulary from the tracker: **Not Started** for work not begun,
   **Ready** for eligible work pending authorization, **In Progress**
   for active work, **Blocked** for unmet prerequisites, **In Review**
   for work awaiting acceptance, **Verified** for evidenced and
   owner-approved acceptance, and **Deferred** for owner-approved delay.
   Record partial acceptance and phase-level dispositions separately.
6. Inspect the diff and report scope, acceptance, evidence and gaps.
   Wait for owner approval before starting another batch. Do not stage,
   commit, push, merge, switch branches, or rewrite history without
   explicit authorization. Never discard user changes or change
   historical academic documents during ordinary feature work.

## Current approved sequencing

P3-02 remains Blocked under OPEN-011 and trusted account cleanup.
B3-02 is partially accepted and Phase 3 is incomplete. P4-05 and P4-07
remain In Review. P4-07 and B4-03 are partially accepted and the early
Practical 2 checkpoint is separately Verified. P4-06 remains Blocked
on managed deletion and retention. Phase 4 is conditionally closed for
sequencing and full V0.1 acceptance remains open.

The owner verified [B5-01](docs/B5-01_LIFECYCLE.md) locally on
2026-12-18 and B5-02 locally on 2026-12-20. Prompt 30 verified P5-06,
P5-07 and B5-03 locally on 2026-12-20 and closes Phase 5 locally.
Prompts 31 through 33 verified B6-01 through B6-03 locally on 2026-12-21.
Prompt 34 verified B6-04 and closed Phase 6 for synthetic local use only.
Prompt 35 verified P7-01, P7-02 and B7-01 for synthetic local use only.
Prompt 36 verified P7-03, P7-04 and B7-02 for synthetic local foundations only.
Prompt 37 verified P7-05, P7-06 and B7-03, closing Phase 7 for synthetic
local foundations only. Prompt 39 verified P8-01, P8-02 and B8-01 locally and
accepted the tested Prompt 38 Android corrections without closing P4-05.
Prompt 40 verified P8-03, P8-04 and B8-02, closing Phase 8 locally.
Only B9-01 is authorized, P9-01 then P9-02 in the synthetic local scope.
Hold B9-02, push, policy-dependent controls, real data,
operational inference and model activation.
Use the P6-09 synthetic contract. Keep educator grants
and enrollment synthetic and isolated. No real activity or inference. Review authority is restricted
to designated synthetic accounts in isolated tests. Keep publication restricted to the synthetic local
suite. Preserve the public demo. Keep account deletion, managed deletion, broader
retention, hosted deployment and outstanding manual verification as
release gates. See the [readiness assessment](docs/B5-01_READINESS.md).
