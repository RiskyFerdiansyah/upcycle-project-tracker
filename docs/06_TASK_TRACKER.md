# Upcycle Project Tracker & Education

## Development Task Tracker

**Version:** 1.0 \| **Status:** Phases 1 and 2 closed, execution batching approved 2026-12-13 \| **Language:** English

**Source:** `05_DEVELOPMENT_ROADMAP.md` v1.0; `01_PRODUCT_REQUIREMENTS.md` v1.0. Companion: architecture, UI/UX, database design and decision log.

## 1. Tracking rules

This tracker preserves the 52 original roadmap work IDs. Ready means
eligible after separate owner authorization. Task rows govern original
dependencies and acceptance. The [execution batch register](#9-execution-batch-register)
groups Phases 3–9 for implementation and review. Each original task keeps
its own status and evidence, including when a batch stops partway.

Statuses: Not Started, Ready, In Progress, Blocked, In Review, Verified, Deferred. Verified requires actual acceptance evidence; Deferred requires owner approval. Update the evidence and blocker fields as work proceeds.

## 2. Task register

PRD references are initial scope links, not proof of coverage. Refine broad ranges into exact requirement IDs during task kickoff. Each row inherits the phase dependency and exit gate. Within a phase, confirm task dependencies before editing; the listed predecessor is a conservative default, not a mandatory serial schedule.

### Phase 1 --- Project Audit & Preparation

**Dependency:** approved conceptual direction and draft master documents.

**Exit gate:** owner-approved audit, preserved Git baseline, recorded limitations and synchronized architecture and readiness decisions. Completion evidence is in P1-01–P1-05.

  --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
  Task ID    Deliverable                                                           PRD scope   Predecessor           Acceptance evidence required                                                       Status        Evidence / blockers
  ---------- --------------------------------------------------------------------- ----------- --------------------- ---------------------------------------------------------------------------------- ------------- ------------------------
  P1-01      Inventory screens, routes, models, widgets, assets and dependencies   All         Owner authorization   Record actual paths, mock data and reusable components                             Verified      P1-01 chat audit, sections 3-11. Static inventory of 22 Dart application files, 3 onboarding PNGs and 15 widget tests. Evidence from Get-Content, rg and the Git status scope check. Flutter execution belongs to P1-03. Product owner approved the source inventory on 2026-12-13. Runtime functionality remains unverified.

  P1-02      Git baseline and working-tree review                                  All         P1-01                 Preserve user changes; identify baseline commit without destructive commands       Verified      P1-02 audit accepted. P1-02B created local baseline 320a6df5d64bd4224229912cd989e0edd24debc4 on audit/p1-02-baseline. Annotated tag baseline/prototype-pre-foundation (object 819cae168352ebfb97115e8454a1713b3919eb4a) targets that commit. backup/practical-1-head and main remain at 5f3313f7aef6695d6689a7178da603142bba3365. Private backup read-back and SHA-256 verified 28 working files and two historical blobs. Approved staged paths, 11 master files, three onboarding images, and three local unstaged academic DOCXs verified. Staged content scan found no unexpected sensitive matches. Git reported 19 existing Markdown table-padding lines and targeted whitespace checks passed. Historical academic blobs remain reachable. No remote operations or runtime checks. Product owner accepted P1-02B execution evidence and the 19 existing Markdown table-padding diagnostics on 2026-12-13. P1-03 rechecked baseline, annotated tag and backup branch.

  P1-03      Baseline build and tests                                              All         P1-02                 Record Flutter version, analyze/test results and existing failures                 Verified      P1-03 report for baseline 320a6df5d64bd4224229912cd989e0edd24debc4. Flutter stable 3.44.0 and Dart 3.12.0. Analyze exit 0, no diagnostics. Expanded widget tests exit 1, 14 passed and 1 failed on onboarding copy. Isolated gallery filter failed and seed 103 yielded 11 passed and 4 failed, confirming shared-state test order dependence. Offline multi-ABI APK exit 1 (uncached armv7/x64), ARM64 debug APK exit 0. Standalone web build exit 0 and browser flows exercised. Confirmed post-deletion/re-registration/re-login logout defect and browser reload resets local state. No Android device or AVD. Baseline refs, index, app source, manifests, lockfile and local academic files verified unchanged. Product owner accepted P1-03 as an environment and runtime audit baseline on 2026-12-13. Acceptance covers the recorded evidence and limitations. Widget test failures, blocked native Android runtime, missing cached multi-ABI artifacts and production readiness remain unresolved.

  P1-04      Requirements gap analysis                                             All         P1-03                 Map existing behavior to PRD IDs; classify verified, partial, missing or unknown   Verified      P1-04 report reviewed AGENTS.md, all eight active specifications, P1-01 through P1-03 evidence and both original Practical 2 DOCX files. Traced all 66 PRD IDs: 10 partial, 7 prototype only, 39 not implemented, 8 conflicting, 2 blocked and zero fully implemented. Mapped eight rubric criteria and all ten specified technical findings to existing tasks. Recorded environment blockers, ML gating, roadmap coverage and proposed sequencing. No implementation or environment repairs performed. Product owner accepted the P1-04 requirements gap analysis on 2026-12-13. Acceptance covers the analysis and its recorded technical, environment and verification limitations.

  P1-05      Resolve audit-stage decisions                                         All         P1-04                 OPEN-001–015 dispositions, sequencing, Practical 2 and closure checks              Verified      P1-05 report reviewed all active master documentation and OPEN-001 through OPEN-015. Proposed Flutter and Firebase boundaries, lifecycle and authorization rules, Education and ML contracts, a 52-task-preserving dependency sequence, Practical 2 acceptance, and readiness gates. The four owner-reported emulator DLLs were found by read-only inventory. Emulator launch and cause remain unverified. No architecture, roadmap, environment or implementation changes were executed during preparation. On 2026-12-13 the product owner accepted the P1-05 report and approved the decision dispositions and sequencing in the Decision Log. Phase 1 closed after synchronizing the 11 master documents and verifying 66 PRD IDs, 52 task IDs, 15 OPEN IDs, all eight Practical 2 criteria, the early/full acceptance split and a clean current diff whitespace check. The baseline commit, backup branch, annotated tag and index were unchanged. SHA-256 matched all 160 files outside the documentation allowlist, including all historical files and the three local academic DOCXs. Acceptance covers audit and preparation. Native Android, Firebase, security rules and operational ML verification remain open.
  --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

### Phase 2 --- Application Foundation

**Dependency:** Phase 1 exit. **Traceability:** NFR requirements, ACC-07, SUP-03; OPEN-001--006.

**Exit gate:** runnable foundation with regression tests; routing/state-management choices recorded rather than imposed without audit.

| Task ID | Deliverable | PRD scope | Predecessor | Acceptance evidence required | Status | Evidence / blockers |
|---|---|---|---|---|---|---|
| P2-01 | Shared theme, typography, components and responsive layouts | NFR-05, NFR-06, NFR-07, NFR-09 | P1-05 | Material 3, token, typography, accessibility and responsive regression evidence | Verified | Product owner accepted the P2-01 report. 30 standard widget tests passed, including 15 isolated design-system tests. Analyzer and web build passed. DEF-009 resolved. DEF-008 and native Android verification remained open at acceptance. See [implementation evidence](#p2-01-implementation-evidence). |
| P2-02 | Feature-first modules and navigation shell | ACC-04, 07–08; NFR-05–07, 09 | P2-01 | Riverpod scopes, GoRouter guards, onboarding copy and workspace navigation verified | Verified | Product owner accepted the P2-02 report. Analyzer clean. Standard and both shuffled suites passed 43 / 43. Isolated gallery, targeted routing, web build and Chrome smoke passed. DEF-003 and DEF-008 resolved. See [implementation evidence](#p2-02-implementation-evidence). |
| P2-03 | Firebase environment and emulator configuration | ACC-01–02; NFR-01–04, 09 | P2-02 | Development connection verified; no production credentials committed | Verified | Product owner accepted P2-03. Auth and Firestore emulators, default-deny rules, REST and browser SDK verification passed. Analyzer clean. Standard and both shuffled test runs passed 55 / 55. Hosted decisions remain open under OPEN-003. See [implementation evidence](#p2-03-implementation-evidence). |
| P2-04 | Shared DatabaseHelper interfaces and serialization conventions | PRJ-02; NFR-03, 04, 07, 09 | P2-02 | Separate database and repository contracts; typed round-trip and error mapping tests with fakes | Verified | Product owner accepted P2-04. Shared CRUD, query, serialization and account-scope contracts implemented. Database tests passed 18 / 18, all three full runs passed 73 / 73, and local Chrome verified default-deny behavior. Concrete project persistence remains in P4-01. See [implementation evidence](#p2-04-implementation-evidence). |
| P2-05 | Initial security rules, indexes and media interfaces | PRJ-02; SUP-03; NFR-01–04, 09 | P2-03 + P2-04 | Operational default-deny, owner and cross-owner checks, initial indexes and media interface | Verified | Product owner accepted the local evidence on 2026-12-13. Local rules passed 22 / 22 cases and Chrome passed 8 / 8 SDK scenarios. Two owner indexes and the media interface are defined. All three full Flutter runs passed 74 / 74. See [implementation evidence](#p2-05-implementation-evidence). |

### Phase 3 --- Authentication & Workspace

**Dependency:** Phase 2 exit for full Phase 3. Early P3-01 Practical 2 identity work depends on operational P2-05. **Traceability:** ACC-01--08, SUP-04.

**Exit gate:** real authentication and profile persistence, safe workspace shell, and approved trusted account deletion. Phase 3 remains incomplete. Actual class joining and class-specific role workflows require Phase 6 class infrastructure; do not simulate successful activation in production.

| Task ID | Deliverable | PRD scope | Predecessor | Acceptance evidence required | Status | Evidence / blockers |
|---|---|---|---|---|---|---|
| P3-01 | Register, login, logout, verification and recovery | ACC-01--02 | P2-05 (early); Phase 2 exit (full) | Valid and invalid flows tested; no stored plaintext passwords | Verified | The product owner accepted the local ACC-01–02 evidence on 2026-12-13. See [P3-01 implementation evidence](#p3-01-implementation-evidence). |
| P3-02 | User profile, edit and account deletion workflow | ACC-03 | P3-01 + Phase 2 exit | Own-data access only; deletion policy resolved before enabling deletion | Blocked | Local profile editing and reauthenticated recovery passed. Live deletion awaits OPEN-011 and a trusted lifecycle operation. See [P3-02 evidence](#p3-02-implementation-evidence). |
| P3-03 | Workspace switcher and remembered authorized context | ACC-04; ACC-07 | P3-02 | New accounts default to Community; revoked access falls back safely | Verified | Owner accepted Option A. Synthetic dual-role selection, profile preference persistence and live revocation passed. See [P3-03 evidence](#p3-03-implementation-evidence). |
| P3-04 | Educator verification and student activation contracts | ACC-05–06; SUP-04; NFR-01–02 | P3-03 | No self-granted privileges; trusted approval and membership boundaries | Verified | Owner accepted Option A. Local activation and trusted claim boundaries passed. Reviewer policy remains OPEN-007 and live class enrollment remains P6-01. See [P3-04 evidence](#p3-04-implementation-evidence). |
| P3-05 | Role-aware routing and authorization tests | ACC-08; NFR | P3-04 | Multi-role user permissions scoped to class; direct unauthorized requests denied | Verified | Owner accepted Option A. Phase 3 shell authorization, direct-link denial, UID teardown and class default-deny passed. Class-specific permissions retain the Phase 6 gate. See [P3-05 evidence](#p3-05-implementation-evidence). |

### Phase 4 --- Core Project Management

**Dependency:** full Phase 3 gate for full Phase 4 acceptance. Early P4-01/P4-02 Practical 2 CRUD may proceed after operational P2-05 and verified P3-01 identity. Option A permits independent B4-02 development after verified P4-02 and OPEN-009. **Traceability:** PRJ-01--07, PRJ-09--10, SUP-03.

**Exit gate / V0.1:** owner-scoped CRUD works against persistent Firestore; unauthorized access denied; no mock records presented as live data. Workspace shell is not a completed Mini LMS. Capture assessment evidence from actual runs. All Phase 2–4 gates and full P4-07 regression remain required.

**Phase disposition — 2026-12-14.** Conditionally closed for sequencing
under the [owner's Option A](07_DECISION_LOG.md#option-a--conditional-phase-4-closure).
Full Phase 4 and V0.1 acceptance remain outstanding. Task statuses
continue to track original acceptance.

| Task ID | Deliverable | PRD scope | Predecessor | Acceptance evidence required | Status | Evidence / blockers |
|---|---|---|---|---|---|---|
| P4-01 | Typed User/Project models and concrete repository CRUD via DatabaseHelper | PRJ-01–02; NFR-01, 03–04, 07, 09 | P3-01 + P2-05 (early); Phase 3 exit (full) | Related collections, typed CRUD and Rules-guarded eligible standalone private-draft deletion | Verified | Owner accepted B4-01. See [P4-01 evidence](#p4-01-implementation-evidence). |
| P4-02 | Real-data create, edit, My Projects and eligible private-draft deletion UI | PRJ-01–02; NFR-01, 03–06, 09 | P4-01 | Four FutureBuilder states, UID isolation, confirmed CRUD refresh and restart evidence | Verified | Owner accepted B4-01. See [P4-02 evidence](#p4-02-implementation-evidence). |
| P4-03 | Materials, tools and ordered tutorial steps | PRJ-03--04 | P4-02 | Validation and reorder persistence | Verified | Owner accepted the local scope. Typed material, tool and tutorial structure persisted in Chrome and passed bounded Rules checks. See [P4-03 evidence](B4-02_PROJECT_STRUCTURE_EVIDENCE.md#p4-03--structured-project-content). |
| P4-04 | Checklist progress and completion | PRJ-05, 07 | P4-03 | Explicit completion with valid nonempty checklist; explicit reopening preserves snapshots | Verified | Owner accepted the local scope. Chrome confirmed checklist restart, completion and reopening. Rules denied direct bypass and protected snapshots. See [P4-04 and DEF-006 evidence](B4-02_PROJECT_STRUCTURE_EVIDENCE.md). |
| P4-05 | Notes and photo documentation | PRJ-06 | P4-04 | Authorized media access, upload failure handling and cleanup | In Review | Owner Android notes passed. [Prompt 38](evidence/p38/README.md) exercised native selection, cancellation, preview, upload and cold restart. Prompt 39 accepted these tested local workflows. Remaining media checks and managed deletion stay open. [Earlier checks](B4-03_CORE_PROJECT_EVIDENCE.md#p4-05--progress-documentation). |
| P4-06 | Seed migration and managed deletion integrity | PRJ-02, 09–10; NFR-01–04 | P4-05 | Repeatable seed; trusted deletion or retention for managed, referenced or published data and media | Blocked | Idempotent demo seed and standalone deletion safeguards passed. Managed deletion awaits an approved trusted project operation under OPEN-003 and retention disposition under OPEN-011. [P4-06 evidence](B4-03_CORE_PROJECT_EVIDENCE.md#p4-06--seed-and-project-deletion). |
| P4-07 | Practical 2 evidence and regression review | PRJ-02; SUP-03 | P4-02 (early); P4-06 + full gates (full) | Eight rubric criteria at early checkpoint; full Phase 4 regression and V0.1 acceptance remain | In Review | Partially accepted. The owner Verified the [early checkpoint](B4-01_PRACTICAL_2_CHECKPOINT.md), accepted the local corrective evidence and reported 12 Android passes. Full acceptance still requires P4-06, outstanding manual evidence and the Phase 2–4/V0.1 gates. [Evidence and remaining criteria](PHASE_4_CORRECTIVE_EVIDENCE.md#owner-acceptance-and-remaining-criteria). |

### Phase 5 --- Community Workspace

**Dependency:** V0.1 for full Phase 5 acceptance. The owner approved
a scoped [B5-01 development exception](B5-01_READINESS.md) under
conditional Phase 4 closure. Prompt 30 closes Phase 5 for synthetic local use only. Full release gates remain open. **Traceability:** COM-01--10, PRJ-08, SUP-04.

**Exit gate / V0.2:** two-account end-to-end discovery, publishing and remake tests; incomplete project publication rejected at backend. Educational publication remains gated until Phase 6.

| Task ID | Deliverable | PRD scope | Predecessor | Acceptance evidence required | Status | Evidence / blockers |
|---|---|---|---|---|---|---|
| P5-01 | Community dashboard, gallery and project details | COM-01–02, 04, 10 | V0.1 + P5-03 read contract | Published-only, multi-account discovery backed by P5-03 snapshots | Verified | [Two-account discovery and UI refinements](B5-01_LIFECYCLE.md). Local scope accepted. Owner acceptance on 2026-12-18. |
| P5-02 | Search, filters and categories | COM-03; NFR-08 | P5-01 | Structured filter and index evidence; documented search limitations | Verified | [Bounded queries and indexes](B5-01_EVIDENCE.md#discovery-and-search) and [search refinements](B5-01_LIFECYCLE.md). Hosted checks open. Owner acceptance on 2026-12-18. |
| P5-03 | Publish/archive commands and snapshots | COM-05, 10; PRJ-07–08; NFR-01–02 | V0.1 + P4-04 | Read contract before P5-01; trusted publish/archive, completion and snapshot isolation | Verified | [Ordinary local lifecycle and cleanup](B5-01_LIFECYCLE.md). Production closed. Owner acceptance on 2026-12-18. |
| P5-04 | Remake workflow | PRJ-08; COM-05, 10 | P5-01 + P5-03 | Independent project and preserved source attribution | Verified | [Independent copy, immutable credit, version and concurrency checks](evidence/b5-02/README.md). Owner accepted locally on 2026-12-20. |
| P5-05 | Bookmarks and collections | COM-06; NFR-01, 03 | P5-02 + P5-04 | Owner-scoped persistence | Verified | [Saved projects, collection lifecycle, restart and access checks](evidence/b5-02/README.md). Owner accepted locally on 2026-12-20. |
| P5-06 | Likes, comments, follows and creator portfolio | COM-07–08; NFR-01–02 | P5-05 | Authorized interactions; no private or academic data exposure | Verified | [Local test and Chrome evidence](evidence/b5-03/README.md). Owner accepted synthetic local scope in Prompt 30. |
| P5-07 | Reporting and moderation workflow | COM-09; SUP-04; NFR-01–02 | P5-06 | Restricted reviewer authority and audit history | Verified | [Local test and Chrome evidence](evidence/b5-03/README.md). Owner accepted synthetic local scope in Prompt 30. |

### Phase 6 --- Educational Workspace

**Dependency:** Phase 5 gate for full delivery, project lifecycle/snapshot contracts, and P6-09 event contract before the first emitter. **Traceability:** EDU-01--13, ACC-05--08, PRJ-09, ML-01.

**Exit gate / V0.3:** educator creates class and assignment, student joins and submits, educator reviews, student optionally publishes approved version. Learning activities emit validated events. Test cross-class isolation and role revocation. Define the versioned P6-09 event contract before the first emitting Education feature. Use synthetic data until authorized under OPEN-011.

| Task ID | Deliverable | PRD scope | Predecessor | Acceptance evidence required | Status | Evidence / blockers |
|---|---|---|---|---|---|---|
| P6-01 | Class CRUD, enrollment, memberships and archival | EDU-02–03; ACC-05–06, 08; NFR-01–02 | Phase 5 gate + P6-09 event contract if emitting | Both token modes, atomic redemption, expiry, limits, deduplication and authorized history | Verified | [Isolated authorization evidence](evidence/b6-01/README.md). Accepted locally in Prompt 31. OPEN-007 and OPEN-011 remain open. |
| P6-02 | Student/educator dashboards and context navigation | ACC-07–08; EDU-01 | P6-01 | Learning and Teaching contexts with independent backend class-scope enforcement | Verified | [Dashboard, revocation and route checks](evidence/b6-01/README.md). Accepted locally in Prompt 31. |
| P6-03 | Assignments and educational project linking | EDU-04–05; PRJ-09 | P6-02 | Original/remake/open assignments; instructions, deadlines and rubric validated | Verified | [Synthetic local evidence](evidence/b6-02/README.md). Owner accepted locally in Prompt 32. |
| P6-04 | Submission snapshots and revision history | EDU-06; NFR-01–04 | P6-03 | Submitted versions immutable; revision does not overwrite prior evidence | Verified | [Synthetic local evidence](evidence/b6-02/README.md). Owner accepted locally in Prompt 32. |
| P6-05 | Assessment and feedback | EDU-07; PRJ-09 | P6-04 | Educator-only grade writes; student sees own results | Verified | [Synthetic local evidence](evidence/b6-03/README.md). Prompt 33, provisional local policy. OPEN-010 held. |
| P6-06 | Educational publication approval and consent | EDU-08; COM-05, 10; NFR-01–02 | P6-05 + P5-03 | Approval and student consent of same eligible version; academic data excluded | Verified | [Synthetic local evidence](evidence/b6-03/README.md). Prompt 33, provisional local consent policy. |
| P6-07 | Resources, attendance and discussions | EDU-09–11; ML-01 | P6-06 + P6-09 event contract | Membership-scoped reads/writes; attendance authority enforced | Verified | [Local policies accepted provisionally in Prompt 34](evidence/b6-04/README.md). |
| P6-08 | Quizzes and attempts | EDU-12; ML-01 | P6-07 + P6-09 event contract | Resolve scoring/attempt policies; record valid attempts and completion | Verified | [Local trial accepted in Prompt 34](evidence/b6-04/README.md). OPEN-010 held. |
| P6-09 | Personal descriptive analytics and event instrumentation | EDU-13; ML-01; NFR-02, 09 | Contract before first emitter; full acceptance after P6-08 | Versioned contract, per-feature instrumentation, deduplication and descriptive analytics | Verified | [Version 1](P6-09_EVENT_CONTRACT.md) and [synthetic evidence](evidence/b6-04/README.md) accepted in Prompt 34. |

### Phase 7 --- Machine Learning & Analytics

**Dependency:** versioned learning events and suitable evaluation data. **Traceability:** ML-01--11 (ML-11 future enhancement).

**Exit gate / V0.4:** operational predictions enabled only after suitability validation and authorization tests. If suitable evidence is unavailable, deliver descriptive analytics and explicitly labeled demonstration mode; record ML operational release as blocked, not completed. Streamlit remains a separate academic demonstration. Retraining and personalized recommendations require a separate approved scope and evaluation.

| Task ID | Deliverable | PRD scope | Predecessor | Acceptance evidence required | Status | Evidence / blockers |
|---|---|---|---|---|---|---|
| P7-01 | Feature contract and aggregation pipeline | ML-01–02; NFR-10 | Phase 6 gate | Observation period, normalization, missing values and feature ordering match model | Verified | Prompt 35 accepted [v1 aggregation](P7-01_FEATURE_CONTRACT.md) locally. Order and scaler arithmetic checked. Training period, units and coverage parity unresolved. |
| P7-02 | Model evaluation and compatibility report | ML-03; NFR-10 | P7-01 | Evaluate domain shift from Moodle to Upcycle, leakage and constructed-label limitations | Verified | Prompt 35 accepted the local [compatibility review](evidence/b7-01/README.md). Candidate incompatible with raw counts. Representative evaluation and activation held under OPEN-011 and OPEN-012. |
| P7-03 | Python/FastAPI service and trusted integration | ML-04–05; NFR-01, 04, 10 | P7-02 | Authenticated server requests; model/version checks; timeout and failure handling | Verified | Prompt 36 accepted the [synthetic eligibility service](evidence/b7-02/README.md#p7-03-service) locally. Validated preprocessing, classification and hosted operation blocked. |
| P7-04 | Prediction persistence and history | ML-05, 08; NFR-01–03, 10 | P7-03 | Class context, observation period, model version and timestamp retained | Verified | Prompt 36 accepted [private history](evidence/b7-02/README.md#p7-04-history) locally for unavailable outcomes and server record time only. Actual predictions and their timestamps remain blocked. |
| P7-05 | Educator individual/class analytics | ML-06–08; NFR-01–02, 05, 10 | P7-04 | Coverage and insufficient-data states; observed activity distinguished from inference | Verified | Prompt 37 accepted [synthetic class, learner and history views](evidence/b7-03/README.md#p7-05) for the active class owner only. Predictions, classified distributions and prediction history remain blocked. |
| P7-06 | Activity breakdown and intervention support | ML-09–10; NFR-02, 10 | P7-05 | No automatic grading, punitive decisions or student-visible labels | Verified | Prompt 37 accepted local synthetic [observations and human review](evidence/b7-03/README.md#p7-06) only. No ranking, grading, punitive decision or label. ML-11 remains deferred. |

### Phase 8 --- Supporting Features & UI Polish

**Dependency:** stable feature contracts; supporting work may begin earlier. **Traceability:** SUP-01--04 and all NFRs.

**Exit gate:** consistent user experience and tested supporting features; no critical unresolved privacy or accessibility defects.

| Task ID | Deliverable | PRD scope | Predecessor | Acceptance evidence required | Status | Evidence / blockers |
|---|---|---|---|---|---|---|
| P8-01 | Notifications and preferences | SUP-01; NFR-01–02, 04 | Phase 7 gate | Authorized recipients; no sensitive grades or predictions in push payloads | Verified | Prompt 39 accepted [Recipient targeting and inbox](evidence/b8-01/README.md#p8-01) in the isolated suite. No push delivery under OPEN-003. |
| P8-02 | Settings and privacy controls | SUP-02; NFR-02–03 | P8-01 | Supported preferences persist; retention and deletion policies applied | Verified | Prompt 39 accepted [Settings, consent and retention](evidence/b8-01/README.md#p8-02) locally. OPEN-011 holds policy-dependent operations and deletion. |
| P8-03 | Cross-workspace visual and accessibility audit | NFR-05–07 | P8-02 | Unified tokens, responsive layouts, text scaling and semantic labels | Verified | Prompt 40 accepted [UI-009–011](evidence/b8-02/README.md#p8-03) across Community and Education. Local font and accessibility checks. |
| P8-04 | Performance and resilience | NFR-04, 08; SUP-03 | P8-03 | Pagination, media optimization, retries and clear offline/error states | Verified | Prompt 40 accepted [pagination, media bounds and recovery](evidence/b8-02/README.md#p8-04). Synthetic local evidence only. |

**Phase 8 closed for synthetic local use on 2026-12-22.** OPEN-003 and OPEN-011 remain in force.

### Phase 9 --- Testing & Deployment

Prompt 40 authorizes B9-01 only in the isolated synthetic environment. Earlier release gates remain open.

**Dependency:** prior milestone gates. **Traceability:** all applicable PRD requirements.

**Exit gate / V1.0:** all essential and approved high-priority requirements verified, no unresolved release-blocking defects, deployment and rollback rehearsed, owner approval recorded. Deferred requirements require explicit approval and must not be silently dropped.

  --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
  Task ID    Deliverable                                        PRD scope        Predecessor    Acceptance evidence required                                                    Status        Evidence / blockers
  ---------- -------------------------------------------------- ---------------- -------------- ------------------------------------------------------------------------------- ------------- ------------------------
  P9-01      Full regression suite                              All applicable   Phase 8 gate   Unit, widget, integration and emulator security tests                           In Progress   Prompt 40 local regression

  P9-02      Multi-user acceptance and ML review                All applicable   P9-01          Cross-account/class denial, publication integrity, prediction validation        Not Started   Pending / not assessed

  P9-03      Deployment configuration and operational runbook   All applicable   P9-02          Environment separation, secrets, monitoring, rollback and recovery              Not Started   Pending / not assessed

  P9-04      Final documentation and release evidence           All applicable   P9-03          Setup instructions, changelog, known limitations and requirement traceability   Not Started   Pending / not assessed
  --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

## 3. Baseline summary

Phase 1 audit and Phase 2 local foundation both closed on 2026-12-13.
P1-01–P1-05 and P2-01–P2-05 are Verified. The 52 original tasks include
44 Verified, 2 In Review, 2 Blocked, 1 In Progress and 3 Not Started.
8 original tasks await verification. P4-05 remains In Review with the
remaining media verification and deletion gates preserved.

Execution progress is **25 of 29 completed**. Ten individual tasks plus
B3-01, B4-01, B4-02, B5-01, B5-02, B5-03, B6-01 through B6-04, B7-01 through B7-03, B8-01 and B8-02 are Verified.
B3-02 and B4-03 are partially accepted. B9-01 is In Progress. B9-02 is Not Started.

The [recovery evidence](REPOSITORY_RECOVERY_EVIDENCE.md) preserves the
historical baseline. Prompt 30 closes Phase 5 locally. The current
totals include Phase 6 closure locally in Prompt 34 and owner acceptance
of [B7-01](evidence/b7-01/README.md) in Prompt 35 and [B7-02](evidence/b7-02/README.md)
in Prompt 36. Prompt 37 verified [B7-03](evidence/b7-03/README.md) and
closed Phase 7 development for synthetic local foundations only.

## 4. Practical 2 evidence checklist

The early sequence is P1-05 closure → P2-01 → P2-02 → P2-03 and P2-04
→ P2-05 → P3-01 → P4-01 → P4-02 → early P4-07. The local foundation
through P2-05 is Verified. The owner verified B3-01 and P3-01 and
authorized B4-01 under the academic-slice predecessor exception on
2026-12-13. Early P4-07 has a separate [checkpoint record](B4-01_PRACTICAL_2_CHECKPOINT.md).
Full P4-07 remains In Review with partial acceptance of the local
evidence. Full acceptance still requires P4-06, outstanding manual
verification and the Phase 2–4 prerequisites.

Record all eight original rubric criteria from the Testing Guidelines, including related Users/Projects, typed serialization, centralized structured CRUD, authenticated UI and four FutureBuilder states, eligible private-draft deletion, server-confirmed restart persistence, denied cross-account access, individual problem-solving and report screenshots. Confirm logistics and any alternate target externally under OPEN-013.

## 5. Task execution record template

Copy this record for each selected task or child task (e.g. P4-02.a).

``` text
Task ID / title:
Parent roadmap ID:
Exact PRD IDs:
Owner / reviewer:
Dependencies / open decisions:
Status:
Scope and exclusions:
Files affected:
Acceptance tests:
Commands and actual results:
Manual evidence / screenshot paths:
Commit or diff reference:
Blockers / limitations:
Next action:
Owner approval / date:
```

## 6. Execution and change control

Before editing, inspect affected code, confirm scope and dependencies, and resolve relevant OPEN decisions. Run applicable analyze, unit, widget, integration and security tests; record failures and unrun checks. Do not mark a task Verified until its acceptance evidence is reviewed. Update this tracker, decision log and changelog together. Do not commit secrets or destructive changes. Collect security, privacy, accessibility and reliability evidence while implementing each feature.

For ML, descriptive analytics or a labeled demo does not satisfy operational prediction validation. Record the operational release as Blocked if suitability is unproven.

### P2-01 implementation evidence

- **Baseline.** Started from `audit/p1-02-baseline` at
  `320a6df5d64bd4224229912cd989e0edd24debc4`. The baseline tag peeled to
  that commit and the backup branch pointed to
  `5f3313f7aef6695d6689a7178da603142bba3365`. Preflight recorded the
  approved Phase 1 master-document changes and three local academic DOCXs.
  Verification used Flutter 3.44.0 stable and Dart 3.12.0.
- **Foundation.** `lib/theme/app_theme.dart`, `lib/theme/app_tokens.dart`
  and `lib/theme/app_typography.dart` define the theme and standard
  Material component styles. `lib/layouts/page_gutter.dart` supports
  600 and 840 logical pixel breakpoints with 16 and 24 pixel gutters.
  Typography uses the platform defaults. Plus Jakarta Sans remains the
  target after license and asset verification.
- **Integration.** `lib/widgets/async_content.dart` provides loading,
  error with retry, empty with optional action and populated UI. Gallery
  and My Projects share the empty presentation. The affected existing
  screens are login, registration, Home, Gallery, My Projects, splash and
  onboarding page two under `lib/screens/`. The existing project card,
  onboarding template and floating pill under `lib/widgets/` use the
  shared system. The prototype routes, account and project data continue
  to use their existing implementations.
- **Acceptance.** `test/design_system_test.dart` verifies theme roles
  and line heights, measured contrast, width thresholds, five
  onboarding viewports at 200% text, safe insets, keyboard navigation
  and focus, chip and button targets, navigation selection semantics,
  long project titles, keyboard insets, and all four async states with
  controlled futures. Onboarding images retained their original hashes
  and use contained scaling. Normal-text examples include white/Forest
  at 7.82:1, muted/off-white at 5.85:1, on-surface/Sage at 4.60:1 and
  on-surface/Warm Orange at 7.15:1. The input outline on off-white is
  3.86:1 and the selected pill indicator on Mint is 6.33:1.
- **Commands and results.** `flutter analyze --no-pub` reported zero
  diagnostics before and after. `flutter test --no-pub` went from 14
  passed / 1 failed to 30 passed / 0 failed. The targeted design system
  run passed 15 / 15 and the existing onboarding selection passed 4 / 4.
  With `--test-randomize-ordering-seed=12345`, baseline was 10 passed /
  5 failed and P2-01 was 26 passed / 4 failed, including 15 new tests.
  The isolated gallery search test still fails its existing edited-title
  assertion. `flutter build web --no-pub --no-web-resources-cdn
  --no-wasm-dry-run` passed.
- **Findings.** DEF-009 is resolved by the approved page-two copy.
  UI/UX guideline §5.1 and the roadmap scheduled the copy with P2-02.
  The owner explicitly included this copy in P2-01. DEF-008 remains
  open. The shuffled failures still involve demo login, recreation,
  project creation and gallery filtering. Existing test assertions and
  business logic were preserved.
- **Visual and device evidence.** Flutter's test renderer captured the
  existing app at 320 × 568, 390 × 844, 768 × 1024, 1280 × 800 and 568 ×
  320, plus a scrolled 200% landscape example, Home, Gallery and isolated
  interface states. Logs, fixture and PNGs are in the external
  `P2-01` evidence directory under the chat's visualizations folder.
  The headless Chrome launch timed out. The ARM64 debug APK attempt hit
  a Gradle lock permission error, and the isolated offline retry was
  blocked creating a Kotlin DSL cache directory. ADB could not start in
  the session. A physical Android run and native screen-reader
  verification remain pending.

### P2-02 implementation evidence

- **Baseline and approval.** The owner accepted P2-01 at P2-02 kickoff.
  P2-01 is Verified with its original evidence and limitations preserved.
  P2-02 began from `audit/p1-02-baseline` at
  `320a6df5d64bd4224229912cd989e0edd24debc4` with the approved working
  files and an empty index. The baseline tag and backup branch match the
  P2-01 preflight.
- **Bootstrap and dependencies.** `lib/main.dart` installs the root
  ProviderScope. `lib/app/app.dart`, `lib/app/app_configuration.dart`,
  `lib/app/router.dart` and `lib/app/destinations.dart` provide app
  configuration, the P2-01 theme and named routes. `pubspec.yaml` and
  `pubspec.lock` pin `flutter_riverpod` 3.4.3 and `go_router` 17.2.3
  with eight required transitive packages. Verification used Flutter
  3.44.0 stable and Dart 3.12.0.
- **Session and routes.** `lib/features/auth/domain/session_repository.dart`
  defines the session contract and typed sign-in errors using
  `lib/core/errors/app_failure.dart`.
  `lib/features/auth/application/session_controller.dart` injects the
  local adapter in `lib/features/auth/data/demo_account.dart`.
  `lib/features/projects/application/project_providers.dart` owns the
  account-scoped lifetime of the in-memory store in
  `lib/features/projects/data/prototype_project_store.dart`. Session
  changes revalidate routes. Logout and account replacement discard the
  prior account's project and tab state.
- **Workspace contracts.** Community has a stateful Home, Explore,
  Projects and Profile shell. Named project and account routes support
  in-app back and direct navigation. Signed-out protected links go to
  login and can resume a local destination. The default demo session is
  Community-only. Test sessions cover both Education contexts,
  independent eligibility and revocation. Learning and Teaching render
  route notices pending their scheduled feature work. Future backend
  authorization governs class access.
- **Regression evidence.** `flutter analyze` reported zero diagnostics.
  `flutter test` and shuffled tests with seeds 12345 and 103 each passed
  43 / 43. The isolated gallery test passed 1 / 1. The routing and
  session suite passed 13 / 13 and the design-system suite passed 15 /
  15. `test/widget_test.dart` arranges its own prior project data where
  required, using `test/support/test_app.dart` for independent scopes.
  `test/routing_session_test.dart` covers session and routing behavior.
  DEF-008 is resolved. The deletion, registration, sign-in and logout
  regression passed, resolving DEF-003.
- **Build and visual checks.** `flutter build web --no-pub
  --no-web-resources-cdn --no-wasm-dry-run` passed. Chrome
  158.0.8127.108 verified onboarding navigation, protected direct access,
  post-login resumption, project URLs, browser Back, the Community-only
  Education guard, and invalid routes. Captures at 390 × 844 and 1280 ×
  800 used the installed Flutter font cache in the browser harness. Logs
  and five PNGs are in the external `P2-02` chat evidence directory.
  The prior ARM64 Gradle and ADB limitations remain recorded in P2-01.
  Android verification was deferred for this task.

### P2-03 implementation evidence

- **Baseline and approval.** The owner accepted P2-02 and authorized
  the local Auth and Firestore foundation. P2-02 is Verified with its
  original evidence preserved. Branch `audit/p1-02-baseline`, HEAD
  `320a6df5d64bd4224229912cd989e0edd24debc4`, baseline tag, backup
  branch and empty index match preflight.
- **Tooling and dependencies.** Verified Flutter 3.44.0, Dart 3.12.0,
  Node.js 24.20.0, npm 11.7.0, installed Android Studio OpenJDK 21.0.10,
  Firebase CLI 15.18.0 and workspace-local FlutterFire CLI 1.5.0.
  The Firebase CLI downloaded Firestore emulator 1.21.0.
  `pubspec.yaml` and `pubspec.lock` pin `firebase_core` 5.2.0,
  `firebase_auth` 7.1.0 and `cloud_firestore` 7.2.0. Flutter regenerated
  its macOS and Windows plugin registrants.
- **Bootstrap.** `lib/main.dart`, `lib/app/firebase_bootstrap.dart`,
  `lib/core/firebase/firebase_environment.dart` and
  `lib/core/firebase/firebase_services.dart` select the environment and
  initialize both clients before Riverpod exposes them. Prototype mode is
  the default. Emulator mode uses `demo-upcycle`, configurable ports,
  loopback on Web and the host alias on native Android. Typed startup
  errors are sanitized. Prototype authentication and project behavior
  retain the P2-02 implementations.
- **Emulators and isolation.** `firebase.json` binds Auth and Firestore
  to 127.0.0.1 on ports 9099 and 8080. `firestore.rules` denies all
  reads and writes. Running `firebase emulators:exec --project
  demo-upcycle --only auth,firestore "node tool/firebase_emulator_smoke.mjs"`
  started and stopped the suite and verified synthetic Auth signup,
  sign-in and cleanup. Firestore denied signed-out and signed-in reads
  and writes with HTTP 403. The Chrome SDK probe used the app's provider
  boundary. It observed nine loopback Auth requests and six loopback
  Firestore requests, three static Firebase SDK requests, and zero hosted
  Firebase service requests.
- **Verification.** `flutter analyze` returned zero diagnostics.
  The standard suite and shuffled seeds 12345 and 103 each passed 55 /
  55. The isolated gallery test passed 1 / 1.
  `test/firebase_initialization_test.dart` passed 12 / 12.
  The emulator-mode web build passed using `flutter build web
  --no-pub --no-web-resources-cdn --no-wasm-dry-run
  --dart-define=UPCYCLE_FIREBASE_ENV=emulator`. Chrome 158.0.8127.108
  verified startup to prototype login and real SDK access against the
  emulators. Logs and a capture are in the external `P2-03` evidence
  directory.
- **Remaining work.** `README.md` records startup, shutdown, alternate
  ports and conditional hosted setup steps. Hosted ownership, project IDs,
  region, app registration, providers, Firestore setup, billing and
  deployment remain open under OPEN-003. P2-04 and P2-05 retain their
  scopes. Native Android was deferred given the existing tooling limitations.

### P2-04 implementation evidence

- **Baseline.** Product owner accepted P2-03. Its evidence and limitations
  are preserved. Branch `audit/p1-02-baseline`, HEAD
  `320a6df5d64bd4224229912cd989e0edd24debc4`, baseline tag, backup branch
  and empty index match preflight.
- **Database contract.** `lib/core/database/database_helper.dart` and
  `firestore_database_helper.dart` expose separate CRUD and query methods.
  The adapter runs conditional creates and revision-guarded edits and
  deletes in transactions. `database_types.dart` defines validated
  document keys, bounded structured queries, opaque pagination and typed
  failures. Reads preserve cache and pending-write metadata.
- **Model and repository contracts.** `lib/core/database/database_record.dart`
  normalizes the model metadata contract. `lib/features/profile/domain/`
  and `lib/features/projects/domain/` contain the initial record codecs,
  repository interfaces and client write payloads. Project ownership
  links to `users/{uid}` and the helper rejects owner edits.
  `lib/core/database/database_providers.dart` injects the P2-03 client
  and invalidates account-scoped operations when the Firebase Auth UID
  changes or signs out.
- **Contract verification.** `flutter analyze` returned zero diagnostics.
  `flutter test` and `flutter test --test-randomize-ordering-seed` with
  values `12345` and `103` each passed 73 / 73. The two database test
  files passed 18 / 18 in isolation. They cover fake-based CRUD, record
  round trips, malformed input, pagination, revision conflicts, SDK
  error mapping, Riverpod overrides and stale account results. Firebase
  initialization passed 12 / 12 and the isolated gallery test passed 1 / 1.
- **Web and emulator verification.** The emulator-mode web build passed.
  Chrome 158.0.8127.108 reached prototype login and exercised the
  injected helper against local `demo-upcycle`. The unchanged rules
  denied all five helper operations in signed-out and synthetic signed-in
  sessions. The REST smoke test independently observed HTTP 403 for
  signed-out and signed-in Firestore reads and writes. The browser probe
  observed six loopback Auth and 16 loopback Firestore requests and zero
  hosted Firebase service requests. Synthetic accounts were removed and
  the CLI shut down the emulators. Logs, commands and the Chrome capture
  are in the external `P2-04` evidence directory.
- **Remaining work.** P2-05 retains application authorization and
  indexes. P4-01 retains concrete project repositories, the full project
  model and live CRUD. Practical 2 still requires authorized
  server-confirmed persistence and database-backed `FutureBuilder` UI
  evidence. Native Android and hosted Firebase decisions remain pending.

### P2-05 implementation evidence

- **Authorization.** The owner accepted P2-04. Its evidence and limitations
  are preserved above. `firestore.rules` authorizes UID-scoped private
  profiles and owner-scoped project operations. A standalone draft starts
  as original and `not_started` with zero steps and revision 1. Rules
  validate fields, types, version and server timestamps, protect ownership
  and privileged attributes, and deny owner mutation of managed, referenced,
  completed or published projects. Profile deletion and future collections
  remain denied.
- **Queries and media.** `firebase.json` loads `firestore.indexes.json`.
  It defines owner and owner-plus-progress composite indexes sorted by
  updated time descending and document ID ascending. Project lists require
  an owner constraint and a limit of 1–100. The initial media contract is
  `lib/features/projects/domain/project_media_store.dart`. Its Storage
  adapter and operational verification belong to the media workflow.
- **DatabaseHelper compatibility.** `lib/core/database/database_types.dart`
  adds `DocumentKey.standaloneProject` for the owner-scoped create
  transaction. `test/database_contracts_test.dart` covers key construction.
  Foreign missing and existing IDs both deny access. The transaction
  adapter, prototype screens and existing repositories stay at their
  accepted P2-04 implementations.
- **Rules and client verification.** `node --test tool/firebase_emulator_smoke.mjs`
  passed 22 / 22 within `firebase emulators:exec --project demo-upcycle
  --only auth,firestore`. Chrome passed eight real SDK scenarios using
  `tool/database_sdk_probe.dart` and `tool/database_web_smoke.mjs`.
  The probe checked positive CRUD, pagination, duplicates, stale revisions,
  permission denials and UID change isolation. Chrome observed 14 local Auth
  and 52 local Firestore requests. Synthetic identities and documents were
  removed and both emulator runs shut down.
- **Regression.** `flutter analyze` reported zero diagnostics. The standard
  suite and shuffled seeds 12345 and 103 each passed 74 / 74. The two
  isolated database suites passed 19 / 19. The emulator-mode app and SDK
  probe Web builds passed and Chrome reached prototype login. Commands,
  logs and browser capture are recorded in the external `P2-05` evidence
  directory and referenced by the testing guidelines.
- **Phase 2 readiness.** P2-01 through P2-04 retain owner verification.
  P2-05 supplies the local rules, index definitions and media interface
  evidence for the foundation exit gate. The owner accepted P2-05 on
  2026-12-13.
  The early Practical 2 path proceeds through P3-01 identity, P4-01
  concrete repositories, P4-02 UI CRUD and early P4-07 evidence. Hosted
  Firebase, hosted index verification, production authorization and native
  Android require separate work. Feature-level CRUD and restart
  persistence remain later acceptance evidence.

### Phase 2 local foundation closure

The product owner accepted P2-05 and closed Phase 2 for the approved local
development scope on **2026-12-13**. P2-01 through P2-05 are Verified.

| Task | Accepted capability |
|---|---|
| P2-01 | Shared Material 3 design system, typography, components and responsive layouts |
| P2-02 | Riverpod dependency and account scopes, GoRouter and workspace navigation foundation |
| P2-03 | Local Firebase Authentication and Firestore emulators in `demo-upcycle` |
| P2-04 | Centralized DatabaseHelper, typed User and Project contracts and repository interfaces |
| P2-05 | Local Firestore authorization rules, two owner query index definitions and the project media interface |

The accepted final foundation run reported zero analyzer diagnostics.
Standard tests passed **74 / 74**. Shuffled seeds **12345** and **103**
each passed **74 / 74**. Targeted database tests passed **19 / 19**,
Firestore REST rules tests **22 / 22**, and Chrome Firebase SDK scenarios
**8 / 8**. The emulator-mode app and probe Web builds passed. See
[P2-05 implementation evidence](#p2-05-implementation-evidence) for
commands, scope, and evidence locations.

Open items include hosted Firebase configuration and index enforcement,
production security, native Android runtime, real application
authentication, and feature-level persistent CRUD. Keep the remaining
prototype defects and limits from the accepted audit in scope for their
assigned remediation and regression work. DEF-003, DEF-008 and DEF-009
retain their recorded resolutions. Reviewer authority, Practical 2
submission logistics, assessment policy, privacy and ML validation remain
governed by the Decision Log.

### P3-01 implementation evidence

- **ACC-01.** Firebase Auth handles validated synthetic email/password
  registration and sign-in. The app reports invalid credentials, duplicate
  registration and network unavailability, and locks submission while a
  request is pending. Chrome delayed a signup, repeated the action and
  observed one signup POST. Signed-out deep links resumed after
  authentication. Reload restored the same UID and existing profile.
  Logout returned to onboarding and a protected direct link required
  login after reload.
- **ACC-02.** Account details requested a verification code and displayed
  the verified state after the Auth emulator accepted the code. The
  recovery form gave account-neutral feedback. The emulator accepted
  its reset code, rejected the previous password and accepted the
  replacement through the app. Email delivery was emulated.
- **Identity and defects.** Riverpod restores the Firebase UID and
  uses DatabaseHelper for the minimum owner-scoped `users/{uid}`
  document. The app preserves existing records and waits for
  restoration before opening protected routes. Web Auth binds its
  emulator before the SDK's initial account lookup. DEF-001 is
  resolved. A second UID received a fresh set of views and a project
  store, was denied the first private profile, and could not enter
  Teaching. The DEF-002 session-isolation and DEF-003 logout regressions
  passed. Persistent project isolation remains P4-01/P4-02 evidence.
  Password input stays masked. Account views and profile records carry
  no credentials. Profile editing and deletion remain P3-02 work.
- **Implementation paths.** `lib/app/{destinations,firebase_bootstrap,router}.dart`,
  `lib/core/firebase/{firebase_environment,firebase_services,firebase_emulator_app,firebase_emulator_app_web}.dart`,
  `lib/features/auth/{application,data,domain}/`,
  `lib/features/projects/application/project_providers.dart`,
  `lib/screens/auth/{auth_submit_button,login_screen,register_screen}.dart`,
  `lib/screens/profile/{account_details_screen,user_profile_screen}.dart`,
  `web/index.html`, `pubspec.yaml` and `pubspec.lock`.
- **Task checks.** Targeted Flutter tests passed 40/40 and the Chrome
  identity scenarios passed 8/8 on Chrome 158.0.8127.108. The auth,
  startup, password-exposure and DEF-003 checks use
  `test/{firebase_initialization,routing_session,widget}_test.dart` and
  `test/support/test_app.dart`. The isolated gallery and database
  tests inject their own fixtures. The browser suite is
  `tool/database_web_smoke.mjs`. See `.dart_tool/p301-evidence/targeted.log`
  and `.dart_tool/p301-evidence/chrome.log`.

### P4-01 implementation evidence

- `FirestoreUserRepository` uses the Firebase UID's typed profile in
  `users/{uid}`. `FirestoreProjectRepository` uses `projects/{projectId}`
  with the same UID as `ownerUid`. Both call the centralized DatabaseHelper.
- The project repository applies the owner query, ordering and continuation
  contract, permitted draft fields and the existing timestamp and revision
  semantics. Six focused repository tests cover the concrete mappings,
  duplicate create, stale edits and deletes, scope expiry, cursor and
  metadata propagation, and managed-record eligibility.
- Authorization passed all 22 Rules cases using the existing Rules and
  indexes. The Chrome SDK passed all eight scenarios. See the
  [security and schema evidence](B4-01_PRACTICAL_2_CHECKPOINT.md).

### P4-02 implementation evidence

- Firebase My Projects uses a repository-backed FutureBuilder with a
  cached Future per UID. Details have a Future per UID and document.
  Loading, error with retry, empty and populated states are distinct.
  Cached or pending responses cannot establish a confirmed result.
- The private flow validates and saves drafts, opens details, edits only
  permitted fields, reloads stale revisions and confirms eligible deletion.
  Mutation controls prevent repeat submissions and successful writes
  refresh list and detail Futures. Community tutorials use the demo data.
- Chrome verified owner UI CRUD, all four states, stale edit recovery,
  signed-out and cross-UID denial, and two fresh app sessions confirming
  persistence and deletion while the emulator remained running.
- See [Chrome runtime evidence and screenshots](B4-01_PRACTICAL_2_CHECKPOINT.md)
  for the acceptance scenarios and [B4-01](#b4-01--private-crud-and-early-practical-2)
  for the batch review.

### P3-02 implementation evidence

- The owner edits a validated display name and bio through the existing
  `UserRepository` and DatabaseHelper. Riverpod applies the saved profile
  to the active UID only after a server read confirms it. Account details
  retains the Firebase email and verification controls.
- Chrome confirmed the edited fields in a fresh browser profile. A wrong
  password failed reauthentication and a valid password requested an
  emulator reset link. Firestore denied foreign profile reads and writes,
  protected fields and owner profile deletion.
- The permitted scope is ready for review. Live deletion awaits the
  approved privacy and retention policy and a trusted cleanup workflow.
  The live app shows that gate and exposes no deletion action.

### P3-03 implementation evidence

- Community is the default. The picker persists the owner's selected
  workspace and Education context after a confirmed write. Restoration
  checks current Auth eligibility before opening Education.
- Chrome switched between Learning and Teaching for one synthetic dual-role
  UID, restored Teaching on reload and returned to Community after live
  revocation. The stored Teaching preference remained present and conveyed
  no access after revocation.

### P3-04 implementation evidence

- The Education access screen describes the Class Join Code and Individual
  Invitation contracts and the educator review boundary. Independent
  trusted Auth claims enable Learning and Teaching. The app exposes
  no enrollment, application submission or approval write.
- Chrome exercised separate learner and educator fixtures. The emulator
  rejected the ordinary account's Auth claim change, and Firestore Rules
  denied changes to student eligibility, educator eligibility, reviewer
  fields and account status. Synthetic claims were set only through the
  emulator's fixture administration context.
- Reviewer policy remains OPEN-007. Trusted class activation and operational
  enrollment remain P6-01.

### P3-05 implementation evidence

- GoRouter guards Education direct links and rechecks when eligibility
  changes. Account-scoped state clears on logout or UID replacement.
  Shared account settings remain available from both workspaces.
- Chrome and targeted Flutter tests confirmed direct-link denial, live
  revocation, the second account's independent profile and safe fallback.
  Both workspace claims still received Firestore denial for class and
  membership reads. Class routes and operational class-scoped grants
  retain the Phase 6 gate.

### Phase 4 corrective maintenance

MT-001 through MT-008 and TD-001 are tracked as maintenance within the
existing Phase 4 scope. The owner accepted their verified local results
on 2026-12-14. The [corrective evidence](PHASE_4_CORRECTIVE_EVIDENCE.md)
records manual owner results and automated checks separately. This entry
creates no requirement, original task or planned execution unit.

[Prompt 38](evidence/p38/README.md) corrected the signed-in private editor
and cover display on 2026-12-22. The owner exercised the native Android
picker against local emulators. The gallery screenshot stays with the owner.
Prompt 39 accepted the tested Prompt 38 workflows locally as corrective
maintenance. No new task or unit. P4-05 remains In Review. P4-06 remains Blocked.

### Technical debt from B5-03

- **TD-002 — Resolved locally, 2026-12-22.** The Admin app alone left one Firestore client. Explicit fixture termination closed the pool. Two consecutive 57/57 runs exited naturally before removal of the force-exit flag. The original intermittent stall was not reproduced. [Retest](evidence/b9-01/README.md#defects-and-limits).
- **TD-003 — Open, 2026-12-22.** CLI 15.18.0 repeated its latest-version advisory. The installed Functions 7.4.0 supports the local Node 24 and Admin 14.6.0 combination. No dependency change. Review a pinned candidate and retest the isolated backend before accepting an update.

Neither maintenance item changes the task or execution denominator.

## 7. Next action

Prompt 40 verified [P8-03, P8-04 and B8-02](evidence/b8-02/README.md) locally. OPEN-003 and OPEN-011 hold FCM and policy-dependent operations.
[Operational V0.4](B7-03_READINESS.md)
remains blocked under OPEN-011 and OPEN-012.
Hold B9-02. V0.3 is closed only for synthetic local use.
V0.1, V0.2, hosted release and operational V0.4 gates remain open.

## 8. Revision history

  -----------------------------------------------------------------------------------------------------------------------
  Version                             Change
  ----------------------------------- -----------------------------------------------------------------------------------
  1.0                                 Initial roadmap-aligned task register; proposed dependencies and PRD scope links.

  -----------------------------------------------------------------------------------------------------------------------

## 9. Execution batch register

**Approved on 2026-12-13.** Phases 1 and 2 retain their original
individual tasks. This register assigns each of the 42 remaining tasks
to one of 19 batches for review. Section 2 remains the canonical
task register. The tables below repeat its requirement coverage and
acceptance evidence for each task. Phase gates, full acceptance criteria,
and testing requirements apply to every assignment.

Start a batch only when its scope is authorized and its entry
prerequisites are satisfied. The listed order governs task execution.
Collect evidence for an internal predecessor before starting its
dependent task. Gates that require verified evidence or explicit owner
approval still apply.
If a prerequisite, test, external decision or execution limit blocks
work, stop at a safe checkpoint and continue only independent
authorized work. Record evidence and status for each original task.
The owner reviews one batch report and accepts each original task on its
evidence. Count a batch complete after all its assigned tasks meet
their acceptance and have owner verification.

B3-01, B4-01 and B4-02 are Verified. B3-02 is partially accepted.
B4-03 is partially accepted. B5-01 is Verified locally. B5-02 is Verified locally.
B5-03, B6-01 through B6-04, B7-01 through B7-03 and both Phase 8 units are Verified locally.
Only two prerequisite artifacts are scheduled early within another
batch. B4-01 captures the early P4-07 evidence after P4-02, and B6-01
defines the P6-09 event contract before any emitter. The original
tasks and full acceptance remain assigned to B4-03 and B6-04 respectively.

### B3-01 — Firebase identity

**Status.** Verified. The owner accepted B3-01 and P3-01 on 2026-12-13.

**Prerequisites.** Verified P2-05 and local Phase 2 exit. Separate owner authorization to start.

**Scope and order.** P3-01. Implement registration, sign-in/out, verification and recovery within P3-01. Exercise email action flows locally and record identity evidence for the early slice.

| Original task | PRD coverage | Acceptance evidence required |
|---|---|---|
| P3-01 | ACC-01--02 | Valid and invalid flows tested; no stored plaintext passwords |

**Required tests.** Auth emulator valid and invalid flows, duplicate/invalid registration, verification and recovery actions, session teardown, protected-route sign-out and account-switch regression.

**External dependencies.** OPEN-003 for hosted setup or real delivery. OPEN-013 for the academic target. Physical Android evidence is pending.

**Stop conditions.** Stop when Firebase, identity or session assertions cannot pass, or when further verification depends on an unapproved environment.

**Deliverables.** Auth flows, sanitized emulator evidence and owner review of verified identity for B4-01.

**Batch evidence.** The local Phase 2 regression baseline was preserved
with Flutter 3.44.0, Dart 3.12.0, Firebase CLI 15.18.0 and Java 21.0.10.

| Check | Result |
|---|---|
| `flutter analyze --no-pub` | Zero diagnostics |
| `flutter test --no-pub` | Standard 74/74, seeds 12345 and 103 each 74/74 |
| `flutter test --no-pub test/database_contracts_test.dart test/firestore_database_helper_test.dart` | 19/19 |
| `firebase emulators:exec --project demo-upcycle --only auth,firestore "node --test tool/firebase_emulator_smoke.mjs"` | 22/22 Firestore Rules tests |
| `flutter build web --no-pub --no-web-resources-cdn --no-wasm-dry-run --dart-define=UPCYCLE_FIREBASE_ENV=emulator` | App and SDK probe builds passed |
| `firebase emulators:exec --project demo-upcycle --only auth,firestore "node tool/database_web_smoke.mjs .dart_tool/p301-web-app .dart_tool/p301-web-probe"` | 8/8 app identity scenarios, 8/8 database SDK scenarios. Chrome observed 43 local Auth and 78 local Firestore requests and three static Firebase SDK requests. No hosted Firebase service requests. |

Rules, indexes and emulator configuration stayed at the accepted Phase 2
versions. Fixture teardown succeeded and both emulator runs stopped.
Evidence is in `.dart_tool/p301-evidence/`. The repository retained all 66
requirements, 52 original tasks and 29 execution units at HEAD
`320a6df5d64bd4224229912cd989e0edd24debc4`, with no staged changes.
The owner accepted B3-01 and P3-01 and authorized B4-01 on 2026-12-13.
Hosted Firebase and email delivery remain open. Native Android runtime
remains pending.

### B3-02 — Profile, workspace and role boundaries

**Status.** Partially accepted under Option A. P3-03, P3-04 and P3-05 are Verified. P3-02 is Blocked pending OPEN-011 and trusted account cleanup. Phase 3 is incomplete. Account deletion is mandatory before final release.

**Prerequisites.** Verified P3-01 and Phase 2 exit. Each task follows its original predecessor.

**Scope and order.** P3-02 → P3-03 → P3-04 → P3-05. Implement private profile/edit and the authorized deletion workflow, then remembered workspace, activation contracts and role-aware routing. Keep live enrollment in Phase 6.

| Original task | PRD coverage | Acceptance evidence required |
|---|---|---|
| P3-02 | ACC-03 | Own-data access only; deletion policy resolved before enabling deletion |
| P3-03 | ACC-04; ACC-07 | New accounts default to Community; revoked access falls back safely |
| P3-04 | ACC-05–06; SUP-04; NFR-01–02 | No self-granted privileges; trusted approval and membership boundaries |
| P3-05 | ACC-08; NFR | Multi-role user permissions scoped to class; direct unauthorized requests denied |

**Required tests.** Emulator own/other profile access, deletion and reauthentication tests when authorized, preference persistence, revoked-role fallback, direct route denial and dual-role/class-scope fixtures.

**External dependencies.** OPEN-011 for deletion and retention, OPEN-007 for reviewer policy, P6-01 for live enrollment.

**Stop conditions.** Pause policy-dependent operations and their dependents at the unmet gate. Record independent profile or routing evidence only where the original prerequisites are met.

**Deliverables.** Profile and workspace changes, activation and role boundary evidence, and a full Phase 3 gate review.

**Batch verification.** Evidence is under `.dart_tool/b302-evidence/`.

| Check | Result |
|---|---|
| `flutter analyze --no-pub` | Zero diagnostics |
| Targeted workspace, routing, Firebase startup and identity widgets | 43/43 |
| `flutter test --no-pub` in standard order and with `--test-randomize-ordering-seed=12345` and `103` | 84/84 on every run, including the 81-test baseline |
| `flutter test --no-pub test/database_contracts_test.dart test/firestore_database_helper_test.dart test/firestore_repositories_test.dart` | 25/25 |
| `firebase emulators:exec --project demo-upcycle --only auth,firestore "node --test tool/firebase_emulator_smoke.mjs"` | 22/22, with added assertions for protected eligibility fields and context preferences |
| `flutter build web --no-pub --no-web-resources-cdn --no-wasm-dry-run --dart-define=UPCYCLE_FIREBASE_ENV=emulator` | Application and database probe builds passed |
| `tool/database_web_smoke.mjs .dart_tool/b302-web-app .dart_tool/b302-web-probe --workspace` under `emulators:exec` | Chrome identity and SDK 8/8 each. All five workspace and profile cases passed. Observed 88 local Auth and 137 local Firestore requests, with zero hosted Firebase service requests. |
| Same Chrome harness with `--private-crud` under `emulators:exec` | B4-01 app CRUD passed through a fresh Chrome profile, including persisted edits, conflict recovery, cross-UID denial and confirmed deletion after restart. Chrome identity and SDK passed 8/8 each. Observed 74 local Auth and 133 local Firestore requests, with zero hosted Firebase service requests. |

The initial Chrome runs exposed harness issues. The workspace selector
sometimes clicked a containing semantics node. A stalled CRUD connection
also timed out on Retry, and a forced reset triggered a blocked WebChannel
connectivity probe. The harness now targets the individual choice and
restores the local SDK connection before exercising Retry. The outbound
origin assertion remains strict. [Firebase SDK issue](https://github.com/firebase/firebase-js-sdk/issues/6777)
Firestore authorization code, indexes and emulator configuration
were preserved during the completion work. Synthetic fixtures were
removed, emulator shutdown succeeded and all five listeners were
confirmed closed. HEAD remains `320a6df` with an empty index. All 66
requirements, 52 original tasks and 29 execution units were retained.

**Files affected.** `lib/app/{destinations,router}.dart`,
`lib/features/auth/{domain/session_repository,data/demo_account,data/firebase_session_repository}.dart`,
`lib/features/profile/application/account_profile_controller.dart`,
`lib/features/workspace/{application/workspace_access_provider,data/firebase_workspace_access}.dart`,
`lib/screens/{home/home_dashboard,profile/account_details_screen,profile/user_profile_screen,workspace/workspace_screen}.dart`,
`test/{routing_session,workspace_access}_test.dart`,
`tool/{database_web_smoke,firebase_emulator_smoke}.mjs`,
`CHANGELOG.md`, `README.md` and the affected architecture, UI, database,
tracker and testing documents.

**Exit review.** The owner accepted P3-03 through P3-05 under Option A.
Phase 3 remains incomplete because live account deletion requires OPEN-011
and trusted cleanup. Reviewer approval and operational class permissions
retain their policy and Phase 6 gates. The B4-02 exception is limited to
P4-03 and P4-04.

### B4-01 — Private CRUD and early Practical 2

**Status.** Verified. The owner accepted P4-01, P4-02, B4-01 and the early Practical 2 checkpoint. Analyzer clean. Focused checks passed 7/7, each full Flutter run passed 81/81, database tests passed 25/25, Rules passed 22/22, and Chrome identity and SDK checks passed 8/8 each. Both web builds and the live private CRUD journey passed. See the [batch results and Practical 2 checkpoint](B4-01_PRACTICAL_2_CHECKPOINT.md).

**Prerequisites.** Operational P2-05 and verified P3-01 identity for the early slice. Full Phase 3 gate applies to full Phase 4 acceptance.

**Scope and order.** P4-01 → P4-02. Implement related typed repositories through DatabaseHelper, then the private project UI. Run the early P4-07 checkpoint after P4-02 and record its evidence on P4-07.

| Original task | PRD coverage | Acceptance evidence required |
|---|---|---|
| P4-01 | PRJ-01–02; NFR-01, 03–04, 07, 09 | Related collections, typed CRUD and Rules-guarded eligible standalone private-draft deletion |
| P4-02 | PRJ-01–02; NFR-01, 03–06, 09 | Four FutureBuilder states, UID isolation, confirmed CRUD refresh and restart evidence |

**Required tests.** Codec and repository tests, authorized emulator CRUD and negative owner checks, eligible draft deletion, all four FutureBuilder states, post-mutation refresh, UID isolation and clean app restart against the server.

**External dependencies.** OPEN-013 for submission logistics/alternate target. Native Android verification remains pending. Use the authorized backend.

**Stop conditions.** Stop the checkpoint if any of the eight rubric criteria, UI CRUD, restart persistence or authorization evidence is missing.

**Deliverables.** Working repository and UI evidence, schema and helper explanation, individual problem-solving and four CRUD screenshots for the Practical 2 report. P4-07 remains open for full review.

### B4-02 — Tutorial and checklist lifecycle

**Status.** Verified within the local implementation scope. The owner
accepted the TD-001 replacement within its verified local bound. See the
[B4-02 evidence](B4-02_PROJECT_STRUCTURE_EVIDENCE.md) and
[capacity and publication risks](B5-01_READINESS.md#td-001-evidence-and-limits).

**Prerequisites.** Verified P4-02, approved project lifecycle under OPEN-009 and the owner-approved Option A exception to the full Phase 3 predecessor for this batch only. See the [decision log](07_DECISION_LOG.md#option-a--partial-b3-02-acceptance-and-b4-02-exception).

**Scope and order.** P4-03 → P4-04. Implement validated materials, tools and ordered steps, followed by checklist progress, explicit completion and reopening.

| Original task | PRD coverage | Acceptance evidence required |
|---|---|---|
| P4-03 | PRJ-03--04 | Validation and reorder persistence |
| P4-04 | PRJ-05, 07 | Explicit completion with valid nonempty checklist; explicit reopening preserves snapshots |

**Required tests.** Input validation, reorder persistence, revision conflicts, required nonempty checklist, completion and reopen verification, snapshot preservation and backend denial of unauthorized mutations.

**External dependencies.** Approved lifecycle and bounded schema. Any live backend work uses the authorized environment.

**Stop conditions.** Pause if persisted ordering, checklist invariants, authorization or snapshot isolation cannot be demonstrated.

**Deliverables.** Typed tutorial and checklist workflows with persisted ordering and verifiable lifecycle transitions.

### B4-03 — Project media, seed and V0.1 evidence

**Status.** Partially accepted for the implemented local scope. P4-06 still
has a blocked trusted deletion criterion. The [batch evidence](B4-03_CORE_PROJECT_EVIDENCE.md#b4-03--review-and-gates)
records the results, including [DEF-010](B4-03_CORE_PROJECT_EVIDENCE.md#def-010--project-image-picker).
The [Android startup retest](B4-03_CORE_PROJECT_EVIDENCE.md#physical-android-firebase-startup-retest)
passed on the connected device. The [Android authentication retest](B4-03_CORE_PROJECT_EVIDENCE.md#physical-android-authentication-retest)
passed the installed-app registration, login, logout and session
restoration checks after starting the stopped local emulator suite. The
owner accepted those diagnostics and reported 12 passing manual Android
checks. The remaining [manual criteria](PHASE_4_CORRECTIVE_EVIDENCE.md#owner-acceptance-and-remaining-criteria)
stay open under conditional Phase 4 closure.

**Prerequisites.** Verified P4-04. The owner approved independent B4-03
development while P3-02 is Blocked. Full Phase 3, Phase 4 and manual
acceptance remain separate from the B5-01 development exception.

**Scope and order.** P4-05 → P4-06 → P4-07. Implement authorized notes and photo documentation, validated staged media, idempotent seed and managed deletion or retention. Finish full P4-07 using affected early evidence and current regressions.

| Original task | PRD coverage | Acceptance evidence required |
|---|---|---|
| P4-05 | PRJ-06 | Authorized media access, upload failure handling and cleanup |
| P4-06 | PRJ-02, 09–10; NFR-01–04 | Repeatable seed; trusted deletion or retention for managed, referenced or published data and media |
| P4-07 | PRJ-02; SUP-03 | Eight rubric criteria at early checkpoint; full Phase 4 regression and V0.1 acceptance remain |

**Required tests.** Media access, upload and cleanup failures, repeatable seeded results, referenced and published deletion denial, trusted cleanup/retention tests, full V0.1 regression and Practical 2 retests.

**External dependencies.** OPEN-003 for Storage and trusted services, OPEN-011 for retention, OPEN-013 for academic logistics, OPEN-014 for native runtime.

**Stop conditions.** Hold protected deletion, operational media or full acceptance when required approvals or evidence are missing. Preserve the early checkpoint independently.

**Deliverables.** Media and migration artifacts, deletion/retention evidence, full P4-07 record and V0.1 acceptance evidence.

### B5-01 — Publication snapshots and gallery

**Status.** Verified within the synthetic local scope on 2026-12-18.
The owner accepted P5-03, P5-01 and P5-02 including the
[lifecycle checks](B5-01_LIFECYCLE.md). Production remains prohibited.

**Prerequisites.** P4-04 and the verified local TD-001 scope are accepted.
Under [Option A](07_DECISION_LOG.md#option-a--conditional-phase-4-closure),
independent development can start after owner review and implementation
authorization, using synthetic data in the local emulator. Full V0.1,
manual and production gates remain open. Define the P5-03 read contract
before P5-01 and verify against implemented local snapshots.

**Scope and order.** P5-03 → P5-01 → P5-02. Implement trusted publish/archive and sanitized snapshots, integrate the dashboard/gallery/detail reads, then add structured search, filters and categories.

| Original task | PRD coverage | Acceptance evidence required |
|---|---|---|
| P5-03 | COM-05, 10; PRJ-07–08; NFR-01–02 | Read contract before P5-01; trusted publish/archive, completion and snapshot isolation |
| P5-01 | COM-01–02, 04, 10 | Published-only, multi-account discovery backed by P5-03 snapshots |
| P5-02 | COM-03; NFR-08 | Structured filter and index evidence; documented search limitations |

**Required tests.** Completed-only backend publication, archive and owner denial, snapshot isolation, two-account discovery, index/query behavior, pagination and search limitation checks.

**External dependencies.** OPEN-003 authorization for trusted services and any hosted index verification. OPEN-009 publication and attribution.

**Stop conditions.** Only the explicitly isolated ordinary-account
review and fixture suites can publish. Keep production and educational
publication gated. Stop if snapshots are unavailable, private data leaks
or an ineligible project can publish.

**Deliverables.** Snapshot contract and commands, gallery/read integration, indexed query evidence and documented search limits.

### B5-02 — Remakes and saved collections

**Verified locally, 2026-12-20.** Owner acceptance under Prompt 29 covers P5-04 and P5-05. The owner verified B5-01 including P5-01,
P5-02 and P5-03 for synthetic local use. Prompt 28 explicitly authorized
both tasks in sequence with joint owner review. Four focused P5-04
backend checks passed before P5-05 began. [Evidence](evidence/b5-02/README.md)

**Scope and order.** P5-04 → P5-05. Create independent attributed remakes, then implement owner-scoped bookmarks and collections using published content access.

| Original task | PRD coverage | Acceptance evidence required |
|---|---|---|
| P5-04 | PRJ-08; COM-05, 10 | Independent project and preserved source attribution |
| P5-05 | COM-06; NFR-01, 03 | Owner-scoped persistence |

**Required tests.** Two-account remake isolation and immutable attribution, duplicate bookmark prevention, collection persistence, and cross-account read/write denial.

**External dependencies.** OPEN-009 and approved snapshot contract. Authorized Firestore environment.

**Stop conditions.** Pause if attribution breaks across archive or revisions, or saved data exposes another account's private records.

**Deliverables.** Remake and saved-content workflows with two-account and persistence evidence.

### B5-03 — Community interactions and moderation

**Status.** Verified. The owner accepted P5-06, P5-07 and B5-03 locally on 2026-12-20 in Prompt 30.
Seven focused P5-06 backend scenarios passed before P5-07 began.
[Evidence](evidence/b5-03/README.md) covers synthetic accounts only.
Production authority, appeals and retention remain open.

**Scope and order.** P5-06 → P5-07. Implement authorized likes, comments, follows and creator portfolios, then reporting and restricted moderation/audit workflows.

| Original task | PRD coverage | Acceptance evidence required |
|---|---|---|
| P5-06 | COM-07–08; NFR-01–02 | Authorized interactions; no private or academic data exposure |
| P5-07 | COM-09; SUP-04; NFR-01–02 | Restricted reviewer authority and audit history |

**Required tests.** Two-account interactions and discovery/publish/remake regression, reviewer allow/deny checks and audit history, sanitized portfolio and private/academic data leak checks.

**External dependencies.** OPEN-007 for reviewer authority, evidence and appeals. OPEN-011 for applicable retention.

**Stop conditions.** Keep moderation gated until reviewers are approved. V0.2 acceptance requires the applicable Community and moderation evidence.

**Deliverables.** Community interaction and moderation workflows, reviewer audit evidence and V0.2 regression record.

### B6-01 — Enrollment and class workspaces

**Status.** Verified locally under Prompt 31 on 2026-12-21.
[Contract](P6-09_EVENT_CONTRACT.md) and focused P6-01 checks preceded
P6-02. [Evidence and limitations](evidence/b6-01/README.md). Both
original tasks and the unit are counted complete in synthetic local scope.

**Prerequisites.** Phase 5 gate and project/publication contracts. Define the P6-09 versioned event contract first and before any emitter.

**Scope and order.** P6-01 → P6-02. Define the P6-09 contract as prerequisite work, then class CRUD, two enrollment modes, memberships and archive, followed by Learning/Teaching dashboards and class-scoped navigation.

| Original task | PRD coverage | Acceptance evidence required |
|---|---|---|
| P6-01 | EDU-02–03; ACC-05–06, 08; NFR-01–02 | Both token modes, atomic redemption, expiry, limits, deduplication and authorized history |
| P6-02 | ACC-07–08; EDU-01 | Learning and Teaching contexts with independent backend class-scope enforcement |

**Required tests.** Trusted enrollment expiry, use limits, concurrency and duplicate redemption, role revocation, archived history, dual-role routes, cross-class denial and synthetic event-schema checks.

**External dependencies.** OPEN-008 enrollment, OPEN-011 privacy and archived access, and the original P3-04/P3-05 boundaries.

**Stop conditions.** Hold collecting real activity until privacy approval. Stop emitting features if the event contract or relevant authorization is unavailable.

**Deliverables.** Versioned event contract evidence on P6-09, class membership workflows and validated dashboards.

### B6-02 — Assignments and submission snapshots

**Status.** Verified. Prompt 32 accepted P6-03 and P6-04 on 2026-12-21 in synthetic local scope, including their provisional implementation choices. [Evidence](evidence/b6-02/README.md). Standalone resources remain P6-07.

**Prerequisites.** Verified P6-02 and existing project/snapshot rules. P6-04 follows P6-03. Event contract precedes applicable emitters.

**Scope and order.** P6-03 → P6-04. Implement assignment variants and educational project linking, then immutable submissions and revision history.

| Original task | PRD coverage | Acceptance evidence required |
|---|---|---|
| P6-03 | EDU-04–05; PRJ-09 | Original/remake/open assignments; instructions, deadlines and rubric validated |
| P6-04 | EDU-06; NFR-01–04 | Submitted versions immutable; revision does not overwrite prior evidence |

**Required tests.** Original/remake/open variants, instructions, deadlines and rubric validation, membership denial, immutable snapshots and resubmission history, and synthetic event verification.

**External dependencies.** OPEN-010 for applicable deadline and revision rules, OPEN-009 for snapshot integrity, OPEN-011 for real activity and retention.

**Stop conditions.** Hold policy-dependent behavior without decisions. Stop if an edit can overwrite prior assessment evidence or bypass class scope.

**Deliverables.** Assignment and project-linking workflows, immutable submission history, policy and authorization evidence.

### B6-03 — Assessment and publication consent

**Status.** Verified. Prompt 33 accepted P6-05 and P6-06 locally on 2026-12-21 with provisional assessment and consent choices. [Evidence and provisional decisions](evidence/b6-03/README.md). OPEN-010 continues to hold real assessment.

**Prerequisites.** Verified P6-04 for assessment. P6-06 follows P6-05 and the P5-03 publication command.

**Scope and order.** P6-05 → P6-06. Implement authorized assessment and feedback, then same-version educator approval and student consent for educational publication.

| Original task | PRD coverage | Acceptance evidence required |
|---|---|---|
| P6-05 | EDU-07; PRJ-09 | Educator-only grade writes; student sees own results |
| P6-06 | EDU-08; COM-05, 10; NFR-01–02 | Approval and student consent of same eligible version; academic data excluded |

**Required tests.** Role-scoped grade writes and own-result reads, same-version approval, revoked consent and stale revision rejection, sanitized public snapshots and cross-class denial.

**External dependencies.** OPEN-010 grading/revision policy, OPEN-009 publication and consent, OPEN-011 privacy handling.

**Stop conditions.** Hold assessment if policy is unresolved. Block publishing if approval and consent are absent or target different versions.

**Deliverables.** Assessment and feedback workflow, explicit consent and publication evidence, and academic data isolation checks.

### B6-04 — Learning activities and descriptive analytics

**Status.** Verified in Prompt 34. [Prompt 33 evidence](evidence/b6-04/README.md) closes Phase 6 locally. Resource, attendance, discussion and quiz policies are provisional. OPEN-010 and OPEN-011 remain open.

**Prerequisites.** Verified P6-06 and the early P6-09 event contract. P6-08 follows P6-07. Complete P6-09 after P6-08.

**Scope and order.** P6-07 → P6-08 → P6-09. Implement resources, attendance and discussions, then quizzes/attempts and the remaining event emitters and personal descriptive analytics.

| Original task | PRD coverage | Acceptance evidence required |
|---|---|---|
| P6-07 | EDU-09–11; ML-01 | Membership-scoped reads/writes; attendance authority enforced |
| P6-08 | EDU-12; ML-01 | Resolve scoring/attempt policies; record valid attempts and completion |
| P6-09 | EDU-13; ML-01; NFR-02, 09 | Versioned contract, per-feature instrumentation, deduplication and descriptive analytics |

**Required tests.** Membership reads/writes and attendance authority, quiz scoring/attempt and completion cases, event schema/deduplication and descriptive analytics, multi-account and role-revocation V0.3 regression.

**External dependencies.** OPEN-010 quiz policy and OPEN-011 approval before using real learning activity.

**Stop conditions.** Keep real data out until approved. Hold affected quiz or analytics acceptance while policy, event correctness or class isolation is unresolved.

**Deliverables.** Learning activities, valid quiz attempts and versioned synthetic event evidence, descriptive views and V0.3 review.

### B7-01 — Feature contract and model validation

**Status.** Verified for synthetic local use with P7-01 and P7-02 in Prompt 35.
[Prompt 34 evidence](evidence/b7-01/README.md) records a negative transfer
decision. Operational V0.4 is blocked.

**Prerequisites.** Phase 6 gate, versioned learning events, and P7-01 feature contract before P7-02 evaluation.

**Scope and order.** P7-01 → P7-02. Implement feature aggregation and assess model compatibility with Upcycle, including the candidate Moodle-derived model.

| Original task | PRD coverage | Acceptance evidence required |
|---|---|---|
| P7-01 | ML-01–02; NFR-10 | Observation period, normalization, missing values and feature ordering match model |
| P7-02 | ML-03; NFR-10 | Evaluate domain shift from Moodle to Upcycle, leakage and constructed-label limitations |

**Required tests.** Observation window, normalization, missing-data and feature-order tests, preprocessing parity, leakage and domain-shift assessment, representative evaluation and constructed-label limitations.

**External dependencies.** OPEN-012 for sufficiency and operational approval, OPEN-011 for authorized real data and approved evaluation access.

**Stop conditions.** Hold operational ML if evidence is unsuitable. Preserve descriptive analytics and explicitly labeled demonstration mode.

**Deliverables.** Versioned feature contract, aggregation test evidence and model compatibility/evaluation report.

### B7-02 — Inference service and prediction history

**Status.** Verified with P7-03 and P7-04 in Prompt 36 for synthetic local foundations only.
[Prompt 35 evidence](evidence/b7-02/README.md) covers synthetic eligibility
and unavailable-result history only. OPEN-011 and OPEN-012 block real data,
validated inference and classified history. OPEN-003 and separate hosting
approval remain open.

**Prerequisites.** Verified P7-02. Operational inference requires separate OPEN-012 approval. P7-04 follows P7-03.

**Scope and order.** P7-03 → P7-04. Implement authenticated server-side FastAPI integration, then versioned persistence and queryable private prediction history.

| Original task | PRD coverage | Acceptance evidence required |
|---|---|---|
| P7-03 | ML-04–05; NFR-01, 04, 10 | Authenticated server requests; model/version checks; timeout and failure handling |
| P7-04 | ML-05, 08; NFR-01–03, 10 | Class context, observation period, model version and timestamp retained |

**Required tests.** Authorized/rejected calls, payload/model validation, timeouts, replay and retries, insufficient/incompatible responses, persistence/history and cross-class backend denial.

**External dependencies.** OPEN-012 operational approval and OPEN-003/separate hosting and service authorization.

**Stop conditions.** Keep operational inference disabled if compatibility, server trust, authorized hosting or data integrity is unverified.

**Deliverables.** Versioned service and prediction data path, trusted integration checks and failure/persistence evidence.

### B7-03 — Educator analytics and intervention support

**Status.** Verified with P7-05 and P7-06 in Prompt 37 for synthetic local foundations only.
[Prompt 36 evidence](evidence/b7-03/README.md) covers synthetic descriptive
analytics and human-led review. [V0.4 readiness](B7-03_READINESS.md)
records operational release as Blocked. Local foundation development is closed.

**Prerequisites.** Verified P7-04 and operational-release gates for classified views. P7-06 follows P7-05.

**Scope and order.** P7-05 → P7-06. Build educator class and individual views, then observed activity breakdown and human-led intervention support.

| Original task | PRD coverage | Acceptance evidence required |
|---|---|---|
| P7-05 | ML-06–08; NFR-01–02, 05, 10 | Coverage and insufficient-data states; observed activity distinguished from inference |
| P7-06 | ML-09–10; NFR-02, 10 | No automatic grading, punitive decisions or student-visible labels |

**Required tests.** Educator and class scope, insufficient-data and coverage states, observed/inferred labels, student denial, no automatic grading and applicable V0.4 regression.

**External dependencies.** OPEN-012 for operational release, OPEN-011 for privacy and real data.

**Stop conditions.** Keep classification disabled when validation or authorization is missing. Record operational release as Blocked if evidence is insufficient.

**Deliverables.** Authorized analytics views, descriptive or labeled demo evidence as applicable, and V0.4 verification record. ML-11 remains deferred.

### B8-01 — Notifications, settings and privacy

**Status.** Verified with P8-01 and P8-02 by the owner under Prompt 39
for synthetic local use. [Evidence](evidence/b8-01/README.md) covers the
isolated inbox, preferences, privacy and enforcement of existing restrictions.
No operational ML, FCM, new retention policy or deletion authority.

**Prerequisites.** Phase 7 gate for P8-01 and stable feature contracts. P8-02 follows P8-01.

**Scope and order.** P8-01 → P8-02. Implement safe notifications and persisted preferences, then settings and policy-backed privacy controls.

| Original task | PRD coverage | Acceptance evidence required |
|---|---|---|
| P8-01 | SUP-01; NFR-01–02, 04 | Authorized recipients; no sensitive grades or predictions in push payloads |
| P8-02 | SUP-02; NFR-02–03 | Supported preferences persist; retention and deletion policies applied |

**Required tests.** Recipient targeting, sanitized payloads, preference restoration, consent/retention/deletion checks and denied cross-user access.

**External dependencies.** OPEN-003 for FCM and trusted services, OPEN-011 for privacy/retention and deletion authorization.

**Stop conditions.** Hold sensitive payload delivery and policy-dependent controls until their authorization and data handling are verified.

**Deliverables.** Notification and settings flows, preference persistence and privacy evidence.

### B8-02 — Accessibility, performance and resilience

**Status.** Verified by the owner under Prompt 40 with P8-03 and P8-04.
[Phase 8](evidence/b8-02/README.md) is closed for synthetic local use only.

**Prerequisites.** Verified P8-02 and stable cross-workspace features. P8-04 follows P8-03.

**Scope and order.** P8-03 → P8-04. Audit and fix shared accessibility and responsive behavior, then close verified performance and reliability gaps.

| Original task | PRD coverage | Acceptance evidence required |
|---|---|---|
| P8-03 | NFR-05–07 | Unified tokens, responsive layouts, text scaling and semantic labels |
| P8-04 | NFR-04, 08; SUP-03 | Pagination, media optimization, retries and clear offline/error states |

**Required tests.** Representative breakpoints, text scaling, semantics, keyboard focus and accessible target checks, then pagination, media bounds, retry/offline/empty/error scenarios and cross-workspace regression.

**External dependencies.** OPEN-005 font licensing if applicable. OPEN-014 for native device evidence.

**Stop conditions.** Stop Phase 8 closure with unresolved critical privacy/accessibility gaps or repeatable core resilience failures.

**Deliverables.** Cross-workspace audit, applied fixes, performance/resilience evidence and Phase 8 gate assessment.

### B9-01 — End-to-end verification

**Prerequisites.** Phase 8 gate and prior milestones. P9-02 follows P9-01.

**Scope and order.** P9-01 → P9-02. Run the full suite across supported environments and then verify real multi-user journeys, publication integrity and applicable ML authorization/evidence.

| Original task | PRD coverage | Acceptance evidence required |
|---|---|---|
| P9-01 | All applicable | Unit, widget, integration and emulator security tests |
| P9-02 | All applicable | Cross-account/class denial, publication integrity, prediction validation |

**Required tests.** Unit, widget, integration, emulator rules, multi-user/class authorization, accessibility regression, production-relevant prediction validation and runtime smoke as applicable.

**External dependencies.** OPEN-003 for hosted verification, OPEN-012 for ML outcomes and OPEN-014 for physical native runtime evidence.

**Stop conditions.** Hold release for failed essential tests, unresolved release-blocking defects or missing mandatory release evidence.

**Deliverables.** Traceable test matrix, multi-user acceptance evidence and dated defect/limitation record.

### B9-02 — Deployment, recovery and release evidence

**Prerequisites.** Verified P9-02 and prior milestone gates. P9-04 follows P9-03.

**Scope and order.** P9-03 → P9-04. Rehearse authorized deployment and rollback, confirm monitoring and recovery, then reconcile setup, changelog, acceptance and known limitations.

| Original task | PRD coverage | Acceptance evidence required |
|---|---|---|
| P9-03 | All applicable | Environment separation, secrets, monitoring, rollback and recovery |
| P9-04 | All applicable | Setup instructions, changelog, known limitations and requirement traceability |

**Required tests.** Environment separation and secret handling, deployment smoke and rollback/restore rehearsal, monitoring validation, release documentation and requirement traceability checks.

**External dependencies.** OPEN-003 hosted approval, operational access and billing; applicable privacy, native, ML and academic evidence gates.

**Stop conditions.** Hold deployment or V1.0 acceptance when hosting authorization, recovery proof, mandatory verification or owner approval is missing.

**Deliverables.** Validated operational runbook, release and rollback evidence, final traceability and V1.0 owner-review package.
