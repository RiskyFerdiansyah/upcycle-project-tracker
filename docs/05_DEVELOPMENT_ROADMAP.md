# Upcycle Project Tracker & Education
## Master Development Roadmap

**Version:** 1.0 | **Status:** Phases 1 and 2 closed, execution batching approved 2026-12-13 | **Language:** English

**Companion documents:** `01_PRODUCT_REQUIREMENTS.md`, `02_SYSTEM_ARCHITECTURE.md`, `03_UI_UX_GUIDELINES.md`, `04_DATABASE_DESIGN.md`, `07_DECISION_LOG.md`.

## 1. Purpose and delivery principles

Deliver the approved complete product through feature-based increments, preserving the existing Flutter prototype wherever suitable. The target architecture is Flutter with Firebase and a separate Python ML service. Community and Education share one account and a unified visual identity. Education access is activated through membership or educator verification; predictions are restricted to authorized educators.

The roadmap is dependency-based. Phase 1 completed the audit and Phase 2
completed the local foundation on 2026-12-13. Apply security, privacy,
accessibility, reliability and regression checks during each feature.
Phase 9 consolidates verification for release.

## 2. Milestone register

| Version | Milestone | Phases | Release outcome |
|---|---|---|---|
| V0.1 | Functional Foundation | 1–4 | Authenticated database-backed project management and workspace foundation; Practical 2 evidence |
| V0.2 | Community Edition | 5 | Shared gallery, publication, remake and community interaction |
| V0.3 | Education Edition | 6 | Mini LMS, class-based authorization, assignments, submissions and learning activities |
| V0.4 | Intelligent Edition | 7 | Validated engagement inference and authorized analytics |
| V1.0 | Complete Product | 8–9 | Integrated supporting features, verified security, deployment and documentation |

## 3. Phase-by-phase implementation

### Phase 1 — Project Audit & Preparation
**Dependency:** approved conceptual direction and draft master documents.

| Work ID | Deliverable | Verification |
|---|---|---|
| P1-01 | Inventory screens, routes, models, widgets, assets and dependencies | Record actual paths, mock data and reusable components |
| P1-02 | Git baseline and working-tree review | Preserve user changes; identify baseline commit without destructive commands |
| P1-03 | Baseline build and tests | Record Flutter version, analyze/test results and existing failures |
| P1-04 | Requirements gap analysis | Map existing behavior to PRD IDs; classify verified, partial, missing or unknown |
| P1-05 | Architecture and readiness decisions, closure and synchronization | OPEN-001–015 disposition, approved sequencing, consistent master documents and intact baseline |

**Exit gate — completed 2026-12-13:** P1-01–P1-05 Verified, audit baseline preserved, approved decisions and sequencing synchronized. Native Android, Firebase and feature verification remain open.

### Phase 2 — Application Foundation
**Dependency:** Phase 1 exit. **Traceability:** NFR requirements, ACC-07, SUP-03; OPEN-001–006.

| Work ID | Deliverable | Verification |
|---|---|---|
| P2-01 | Shared theme, typography, components and responsive layouts | Phase 1 exit and separate authorization to start. Verify reusable components, contrast, text scaling and overflow |
| P2-02 | Feature-first modules and navigation shell | After P2-01, verify Riverpod scopes, GoRouter guards, onboarding copy, dual-context navigation and preserved back behavior with fixtures |
| P2-03 | Firebase environment and emulator configuration | After P2-02 and owner authorization. Verify the authorized local Auth and Firestore environment under OPEN-003. Hosted setup requires separate approval. |
| P2-04 | Shared database agent interfaces and typed serialization conventions | After P2-02, independently of P2-03 for contracts and tests with fakes. Centralize query execution via DatabaseHelper; leave concrete project repository for P4-01 |
| P2-05 | Initial security rules, indexes and media interfaces | After P2-03 and P2-04. Default-deny, owner access and cross-owner denial with operational evidence; private draft deletion eligibility enforced |

**Exit gate:** runnable foundation with verified theme, routing, shared database boundaries, operational development configuration and initial Rules/index/media evidence. Contract work alone leaves Firebase-dependent acceptance open.

**Exit result — completed 2026-12-13:** P2-01 through P2-05 are Verified
for the approved local scope. The owner accepted the Material 3 system,
Riverpod/GoRouter, Firebase Auth and Firestore emulators, DatabaseHelper
and typed repositories, Firestore rules and index definitions, and project
media interface. See [the closure record](06_TASK_TRACKER.md#phase-2-local-foundation-closure)
for accepted results and open production dependencies.

### Phase 3 — Authentication & Workspace
**Dependency:** Phase 2 exit for the full phase. The early Practical 2 P3-01 identity slice follows operational P2-05 as specified in §5. **Traceability:** ACC-01–08, SUP-04.

| Work ID | Deliverable | Verification |
|---|---|---|
| P3-01 | Register, login, logout, verification and recovery | Valid and invalid flows tested; no stored plaintext passwords |
| P3-02 | User profile, edit and account deletion workflow | Own-data access only; deletion policy resolved before enabling deletion |
| P3-03 | Workspace switcher and remembered authorized context | New accounts default to Community; revoked access falls back safely |
| P3-04 | Educator verification and student activation contracts | No self-granted privileges; trusted approval and membership boundaries |
| P3-05 | Role-aware routing and authorization tests | Multi-role user permissions scoped to class; direct unauthorized requests denied |

**Exit gate:** real authentication and profile persistence, safe workspace shell. Actual class joining and class-specific role workflows require Phase 6 class infrastructure; do not simulate successful activation in production.

### Phase 4 — Core Project Management
**Dependency:** full Phase 3 gate for the full Phase 4 path. The early P4-01/P4-02 slice uses the verified identity and database prerequisites in §5. **Traceability:** PRJ-01–07, PRJ-09–10, SUP-03.

| Work ID | Deliverable | Verification |
|---|---|---|
| P4-01 | Typed User/Project models and concrete project repository CRUD via DatabaseHelper | Related Users/Projects, owner-scoped separate CRUD methods and Rules-guarded deletion of eligible standalone private drafts |
| P4-02 | Real-data create, edit, My Projects and standalone private-draft deletion UI | Repository-backed FutureBuilder with four states, refresh after confirmed CRUD and isolation by UID |
| P4-03 | Materials, tools and ordered tutorial steps | Validation and reorder persistence |
| P4-04 | Checklist progress and completion | Explicit completion with a valid, nonempty required checklist. Explicit reopening preserves public snapshots |
| P4-05 | Notes and photo documentation | Authorized media access, upload failure handling and cleanup |
| P4-06 | Seed migration and managed deletion integrity | Repeatable seed without duplicates and trusted deletion or retention for managed, referenced or published content and media |
| P4-07 | Practical 2 evidence and full Phase 4 regression review | Early checkpoint after P4-02; full acceptance after P4-06 with all Phase 2–4 gates and regression evidence |

**Exit gate / V0.1:** owner-scoped CRUD works against persistent Firestore; unauthorized access denied; no mock records presented as live data. Workspace shell is not a completed Mini LMS. Capture assessment evidence from actual runs. Also verify the full Phase 2–4 gates, including authentication, the authorized workspace shell, shared theme and routing, and the complete P4-07 regression review.

**Disposition on 2026-12-14.** Conditional Phase 4 closure for sequencing.
Full Phase 4 and V0.1 acceptance remain outstanding. The
[owner-approved exception](07_DECISION_LOG.md#option-a--conditional-phase-4-closure)
allows independent local B5-01 after a favorable readiness assessment
and owner review. The original release gates remain in force.

### Phase 5 — Community Workspace
**Dependency:** V0.1 for full Phase 5 acceptance. The owner authorized
local B5-01 under Option A. The synthetic `demo-upcycle` implementation
followed P5-03 → P5-01 → P5-02. The owner [verified B5-01](B5-01_LIFECYCLE.md)
on 2026-12-18 and authorized P5-04 then P5-05 in Prompt 28.
The owner verified [B5-02](evidence/b5-02/README.md) on 2026-12-20.
Prompt 30 verifies P5-06, P5-07 and [B5-03](evidence/b5-03/README.md)
on 2026-12-20 and closes Phase 5 for synthetic local development.
Full V0.1 and V0.2 release gates remain. The existing Phase 5 traceability
covers COM-01–10, PRJ-08 and SUP-04.
[Readiness matrix](B5-01_READINESS.md) · [Approved local policy](B5-01_POLICY.md)

| Work ID | Deliverable | Verification |
|---|---|---|
| P5-01 | Community dashboard, gallery and project details | Integrate after the P5-03 read contract. Verify published-only, multi-account discovery against the live snapshot implementation |
| P5-02 | Search, filters and categories | Supported query/index behavior; documented search limitations |
| P5-03 | Publish/archive commands and snapshots | Define the read contract before P5-01 integration. Trusted command work follows V0.1 and P4-04; completed-only, attribution and snapshot isolation verified |
| P5-04 | Remake workflow | Independent project and preserved source attribution |
| P5-05 | Bookmarks and collections | Owner-scoped persistence |
| P5-06 | Likes, comments, follows and creator portfolio | Authorized interactions; no private or academic data exposure |
| P5-07 | Reporting and moderation workflow | Restricted reviewer authority and audit history |

**Exit gate / V0.2:** two-account end-to-end discovery, publishing and remake tests; incomplete project publication rejected at backend. Educational publication remains gated until Phase 6.

### Phase 6 — Educational Workspace

Prompt 30 authorizes [B6-01](evidence/b6-01/README.md) only, under the
synthetic local exception. The [P6-09 v1 contract](P6-09_EVENT_CONTRACT.md)
precedes P6-01 and P6-02. Prompt 31 verified both and B6-01 locally
and authorized [B6-02](evidence/b6-02/README.md) only. Prompt 32
verified P6-03, P6-04 and B6-02 locally. [B6-03](evidence/b6-03/README.md),
P6-05 and P6-06 were verified locally in Prompt 33. [B6-04](evidence/b6-04/README.md)
and P6-07, P6-08 and P6-09 were verified by Prompt 34. This closes
Phase 6 and V0.3 for synthetic local use only. Resource, attendance,
discussion and quiz policies are provisional.

**Dependency:** Phase 5 gate for full Education delivery, core lifecycle and publication contracts, and the P6-09 event contract before any emitting feature. **Traceability:** EDU-01–13, ACC-05–08, PRJ-09, ML-01.

| Work ID | Deliverable | Verification |
|---|---|---|
| P6-01 | Class CRUD, enrollment, memberships and archival | Verify multiple-use Class Join Code and single-use Individual Invitation, trusted atomic redemption, expiry, role checks, removal and archived access |
| P6-02 | Student/educator dashboards and context navigation | Correct class-scoped access including dual-role accounts |
| P6-03 | Assignments and educational project linking | Original/remake/open assignments; instructions, deadlines and rubric validated |
| P6-04 | Submission snapshots and revision history | Submitted versions immutable; revision does not overwrite prior evidence |
| P6-05 | Assessment and feedback | Educator-only grade writes; student sees own results |
| P6-06 | Educational publication approval and consent | Approval tied to exact version; explicit student consent; academic data excluded |
| P6-07 | Resources, attendance and discussions | Membership-scoped reads/writes; attendance authority enforced |
| P6-08 | Quizzes and attempts | Resolve scoring/attempt policies; record valid attempts and completion |
| P6-09 | Personal descriptive analytics and event instrumentation | Define the versioned event contract early, integrate with emitters and verify after P6-08. Use synthetic data until privacy approval; no student engagement labels |

**Exit gate / V0.3:** educator creates class and assignment, student joins and submits, educator reviews, student optionally publishes approved version. Learning activities emit validated events. Test cross-class isolation and role revocation. The versioned event contract precedes the first emitting Education feature. OPEN-011 gates all real student learning activity collection.

### Phase 7 — Machine Learning & Analytics

Prompt 35 verified [B7-01](evidence/b7-01/README.md) locally.
Prompt 36 verified [B7-02](evidence/b7-02/README.md) for synthetic service
checks and private unavailable-result history. [B7-03](evidence/b7-03/README.md)
was verified by the owner in Prompt 37, closing Phase 7 development for
synthetic local foundations only.
[Operational V0.4](B7-03_READINESS.md) remains blocked.
OPEN-011 and OPEN-012 gate real activity, representative evaluation and
operational use. Hosting requires separate authorization. Prompt 40 extends local verification through B9-01 only.

**Dependency:** versioned learning events and suitable evaluation data. **Traceability:** ML-01–11 (ML-11 future enhancement).

| Work ID | Deliverable | Verification |
|---|---|---|
| P7-01 | Feature contract and aggregation pipeline | Observation period, normalization, missing values and feature ordering match model |
| P7-02 | Model evaluation and compatibility report | Evaluate domain shift from Moodle to Upcycle, leakage and constructed-label limitations |
| P7-03 | Python/FastAPI service and trusted integration | Authenticated server requests; model/version checks; timeout and failure handling |
| P7-04 | Prediction persistence and history | Class context, observation period, model version and timestamp retained |
| P7-05 | Educator individual/class analytics | Coverage and insufficient-data states; observed activity distinguished from inference |
| P7-06 | Activity breakdown and intervention support | No automatic grading, punitive decisions or student-visible labels |

**Exit gate / V0.4:** operational predictions enabled only after suitability validation and authorization tests. If suitable evidence is unavailable, deliver descriptive analytics and explicitly labeled demonstration mode; record ML operational release as blocked, not completed. Streamlit remains a separate academic demonstration. Retraining and personalized recommendations require a separate approved scope and evaluation.

### Phase 8 — Supporting Features & UI Polish

Prompt 39 verified P8-01, P8-02 and [B8-01](evidence/b8-01/README.md)
for synthetic local use. Prompt 40 verified P8-03, P8-04 and [B8-02](evidence/b8-02/README.md), closing Phase 8 locally.
FCM, retention policy and deletion authorization remain open. Hold B9-02.

**Dependency:** stable feature contracts; supporting work may begin earlier. **Traceability:** SUP-01–04 and all NFRs.

| Work ID | Deliverable | Verification |
|---|---|---|
| P8-01 | Notifications and preferences | Authorized recipients; no sensitive grades or predictions in push payloads |
| P8-02 | Settings and privacy controls | Supported preferences persist; retention and deletion policies applied |
| P8-03 | Cross-workspace visual and accessibility audit | Unified tokens, responsive layouts, text scaling and semantic labels |
| P8-04 | Performance and resilience | Pagination, media optimization, retries and clear offline/error states |

**Exit gate:** consistent user experience and tested supporting features; no critical unresolved privacy or accessibility defects.

### Phase 9 — Testing & Deployment
**Dependency:** prior milestone gates. **Traceability:** all applicable PRD requirements.

| Work ID | Deliverable | Verification |
|---|---|---|
| P9-01 | Full regression suite | Unit, widget, integration and emulator security tests |
| P9-02 | Multi-user acceptance and ML review | Cross-account/class denial, publication integrity, prediction validation |
| P9-03 | Deployment configuration and operational runbook | Environment separation, secrets, monitoring, rollback and recovery |
| P9-04 | Final documentation and release evidence | Setup instructions, changelog, known limitations and requirement traceability |

**Exit gate / V1.0:** all essential and approved high-priority requirements verified, no unresolved release-blocking defects, deployment and rollback rehearsed, owner approval recorded. Deferred requirements require explicit approval and must not be silently dropped.

## 4. Dependency and parallel-work map

```mermaid
flowchart TD
  A[Audit] --> B[Foundation]
  B --> C[Authentication and workspace shell]
  C --> D[Core project CRUD]
  D --> E[Community]
  D --> F[Education]
  E --> F
  F --> G[ML validation and integration]
  G --> H[Supporting features and polish]
  H --> I[Release verification]
  F -. Event instrumentation .-> G
```

Define P5-03's snapshot read contract before P5-01 gallery integration and verify the live read path against P5-03. P5-02 consumes the gallery and does not gate the snapshot producer. Define P6-09's versioned event contract before the first Education emitter, even if that is enrollment in P6-01. Instrument feature work using synthetic fixtures and complete P6-09 after relevant features and P6-08. Security, privacy, accessibility and reliability evidence accrues within each feature. ML contract analysis may proceed independently; operational inference requires validated data and OPEN-012 approval.

## 5. Practical 2 delivery track

Early evidence sequence: **P1-05 closure → P2-01 → P2-02 → P2-03 and P2-04 → P2-05 → P3-01 → P4-01 → P4-02 → early P4-07 checkpoint**. P2-04 contracts and fake-backed tests may proceed after P2-02 without P2-03. P2-03 is authorized for local Auth and Firestore. Operational P2-05 Rules/index evidence and the live Auth/CRUD chain depend on authorized Firebase configuration.

The early P3-01 identity slice may proceed after operational P2-05 without waiting for unrelated foundation polish. The early P4-01 slice may proceed after verified P3-01 authentication without waiting for P3-02–P3-05. These exceptions apply only to the Practical 2 slice. All Phase 2–4 work and the full P4-07 regression review still apply at the V0.1 exit.

Use all eight original rubric criteria in the Testing Guidelines. Capture database selection, related Users/Projects schema, typed serialization, centralized structured CRUD methods, authenticated owner-scoped UI CRUD including eligible standalone draft deletion, FutureBuilder states, server-confirmed restart persistence, cross-account isolation, individual problem-solving and screenshots. The early checkpoint does not close P4-07. OPEN-013 retains external confirmation for logistics and alternative demonstration targets. Physical Android is the preferred native path. The owner reported 12 passing Android checks, with the remaining criteria recorded in the [Phase 4 evidence](PHASE_4_CORRECTIVE_EVIDENCE.md). Android Emulator repair remains deferred.

The approved early execution order is `B3-01 → B4-01` after owner
acceptance of the P3-01 identity evidence. B4-01 captures early P4-07
evidence after P4-02. P4-07 has a single task record and its full
verification is assigned to B4-03. B3-02 can remain pending through the
academic checkpoint. Option A also permits B4-02 to proceed with verified
P4-02 and OPEN-009 while P3-02 awaits OPEN-011 and trusted cleanup. On
2026-12-14 the owner also authorized B4-03 independently of P3-02 after
accepting the local B4-02 evidence.
The full Phase 3 gate still applies to V0.1 acceptance. Account deletion
is mandatory before final release. The owner accepted 12 passing
Android manual checks and approved deferring the remaining image
selection and upload check. [Prompt 38](evidence/p38/README.md) later
exercised that flow on physical Android. Prompt 39 accepted the tested local correction. P4-05 stays In Review.
The owner accepted TD-001's versioned
structure and trusted validator within their verified local scope.
Outstanding manual and V0.1 criteria remain open under conditional Phase
4 closure. Local sequencing approval extends through B9-01. Before publishing, verify the P5-03 snapshot, media,
attribution and lifecycle contracts against the readiness matrix.

## 6. Implementation workflow and definition of done

1. Select a bounded work item and its PRD IDs; inspect affected code and dependencies.
2. Resolve relevant open decisions and define acceptance tests before editing.
3. Implement the smallest complete feature slice (UI, logic, persistence, security).
4. Run `flutter analyze`, relevant `flutter test` suites and applicable emulator/integration checks; record exact outcomes and limitations.
5. Review diff, verify regression behavior and obtain user acceptance where required.
6. Update task tracker, decision log and changelog; commit only within authorized scope.

A work item is done only when its applicable acceptance conditions, validation, authorization, persistence, responsive behavior, UI states and documentation are verified. Unrun tests are not passes. Do not bypass security rules to make a demo work.

For Phases 3–9, plan and review the work in the approved
[execution batches](06_TASK_TRACKER.md#9-execution-batch-register).
Use the task and batch protocol in `AGENTS.md` for incremental checks,
per-task evidence, intermediate stops, and owner review.

## 7. Tracking and change control

Use the original task IDs above in `06_TASK_TRACKER.md`. Each task keeps
its requirements, dependencies, owner, status, acceptance evidence,
blockers and next action. The tracker records phase closures and task
status separately from execution batch progress.

| Phase | Original tasks | Validated execution units |
|---|---:|---:|
| 1 | 5 | 5 individual tasks |
| 2 | 5 | 5 individual tasks |
| 3 | 5 | 2 batches |
| 4 | 7 | 3 batches |
| 5 | 7 | 3 batches |
| 6 | 9 | 4 batches |
| 7 | 6 | 3 batches |
| 8 | 4 | 2 batches |
| 9 | 4 | 2 batches |
| Total | 52 | 29 |

All phase counts meet the approved optimization targets. The Phase 5
snapshot prerequisite and the Phase 6 event contract prerequisite are
ordered within their respective batches. The Phase 4 early evidence
checkpoint shares verification with the early CRUD slice.

The PRD defines product requirements. The Decision Log records approved directions and open gates. Architecture, UI and database specifications detail approved choices and pending implementation decisions. Resolve conflicts through owner approval and update affected documents together. Do not let Codex silently change product scope or approved decisions.

## 8. Risks and release controls

| Risk | Control |
|---|---|
| Existing code differs from design | Audit before refactor; preserve working components |
| Firebase configuration or billing unavailable | Contract work can proceed independently. Operational work requires separately authorized Firebase development configuration |
| Cross-user or cross-class data exposure | Default-deny rules and negative authorization tests |
| Scope expansion | Bounded work items and milestone gates |
| ML domain mismatch | Validate before enabling operational predictions |
| Data loss during migration/deletion | Repeatable seed, integrity checks, explicit retention and recovery plan |

## 9. Document status

This roadmap retains the approved nine phases, five milestones and all 52
original task IDs. The product owner approved Phase 2 closure and the
execution strategy on 2026-12-13. See the tracker for work status and
acceptance evidence.
