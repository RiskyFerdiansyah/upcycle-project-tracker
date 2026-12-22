# Upcycle Project Tracker & Education
## Product Requirements Document (PRD)

| Field | Value |
|---|---|
| Version | 1.0 |
| Status | Phase 1 decisions synchronized on 2026-12-13. Implementation and outstanding policies tracked separately. |
| Scope | Complete product: PMD and Machine Learning |
| Intended repository path | `docs/01_PRODUCT_REQUIREMENTS.md` |
| Date | 2026-12-13 |

## 1. Product vision

Enable people to transform reusable materials into useful creations, document their progress, share reproducible projects, and participate in structured sustainability education. Provide educators with learning activity analytics and validated engagement classification as decision support.

The product supports SDG 12 through reuse-oriented activities and SDG 4 through project-based learning. Environmental impact and educational effectiveness are intended outcomes, not demonstrated results.

## 2. Scope and approved decisions

- One application and one account, with Community and Education workspaces. Education has Learning and Teaching contexts, including support for users eligible for both.
- Community access by default; Education access activated through class membership or educator verification.
- Only completed projects may be published. Community projects use self-publishing; educational projects require educator approval and student consent.
- Education is a mini LMS centered on upcycling and project-based learning.
- Engagement classifications are visible only to authorized educators; never used for automatic grading.
- Unified visual identity with contextual dashboards and navigation.
- Feature-based development and hybrid Firebase/Python backend.

## 3. Users and permissions

| Role | Access |
|---|---|
| Community member | Discover, create, track, remake and publish personal projects; interact with public content. |
| Student | Community access plus learning activities and own submissions in joined classes. |
| Educator | Community access plus management, assessment and analytics for authorized classes. |
| Administrator | Educator verification, moderation and restricted operational management (proposed supporting role). |

Roles are not mutually exclusive. Class membership determines class-specific permissions. An educator may participate as a student in another class. UI visibility is not an authorization mechanism.

## 4. Functional requirements

Identifiers are stable planning references. Priority: E = essential for the relevant milestone; H = high priority for the complete product; F = future enhancement. Priorities and detailed acceptance rules are proposed for approval.

### 4.1 Account and workspace

| ID | Requirement | Priority | Acceptance condition |
|---|---|---|---|
| ACC-01 | Register, sign in and sign out | E | Valid accounts authenticate; invalid requests show useful errors. |
| ACC-02 | Email verification and password recovery | E | Supported verification and recovery flows work without exposing credentials. |
| ACC-03 | Profile and account management | E | Users can view and edit their own data and request account deletion. |
| ACC-04 | Community access by default | E | New accounts do not automatically receive educator privileges. |
| ACC-05 | Student activation | E | A valid multiple-use Class Join Code or single-use Individual Invitation creates authorized class membership after trusted validation. |
| ACC-06 | Educator verification | E | Only authorized approval grants educator capabilities. |
| ACC-07 | Workspace switching | E | Authorized users switch without signing in again; last authorized workspace is remembered. |
| ACC-08 | Multiple class roles | E | Permissions reflect membership in the selected class, not merely global role. |

### 4.2 Core project management

| ID | Requirement | Priority | Acceptance condition |
|---|---|---|---|
| PRJ-01 | Original project creation | E | User can save an incomplete private project. |
| PRJ-02 | Project CRUD | E | Owner can create, read, update and delete eligible projects; data persists after restart. |
| PRJ-03 | Materials and tools | E | User can manage materials, quantities and required tools. |
| PRJ-04 | Tutorial steps | E | User can create, reorder and complete steps. |
| PRJ-05 | Progress tracking | E | Checklist changes update progress and status consistently. |
| PRJ-06 | Progress documentation | E | User can attach notes and photos to project progress. |
| PRJ-07 | Completion | E | Explicit completion requires a valid, non-empty required checklist with all required items satisfied. Completed projects can be explicitly reopened. |
| PRJ-08 | Remake | E | A separate personal project is created with original creator and publication references. |
| PRJ-09 | Educational context | E | Projects can reference assignments without duplicating the core project model. |
| PRJ-10 | Existing sample projects | E | Existing prototype content is preserved where suitable and migrated to database-backed seed data. |

Project fields include owner, title, description, category, materials and quantities, tools where needed, difficulty, optional estimated duration, ordered steps, cover and final result images, progress records, timestamps and applicable source/assignment references. Drafts may be incomplete; publication requires complete public-facing content.

### 4.3 Community workspace

| ID | Requirement | Priority | Acceptance condition |
|---|---|---|---|
| COM-01 | Community dashboard | E | Shows relevant project summaries and discovery content. |
| COM-02 | Shared gallery | E | Displays published projects from authorized creators across devices. |
| COM-03 | Search, categories and filters | E | Users can narrow published results by supported criteria. |
| COM-04 | Project details and tutorials | E | Public content includes materials, steps, difficulty and attribution where relevant. |
| COM-05 | Publish and archive | E | Only eligible completed projects can be published; archived content leaves discovery. |
| COM-06 | Bookmarks and collections | H | Saved projects persist and can be organized by owner. |
| COM-07 | Likes and comments | H | Authenticated users can interact with public content subject to moderation. |
| COM-08 | Creator profile and follow | H | Public portfolios exclude private and academic records. |
| COM-09 | Content reporting | H | Users can report content for authorized review. |
| COM-10 | Publication snapshots | E | Private edits do not silently modify an existing published tutorial. |

**Implementation trace, 2026-12-15.** COM-01–05 and COM-10 have
[initial local evidence](B5-01_EVIDENCE.md) accepted for synthetic review.
COM-05 now supports ordinary synthetic owners in an isolated environment.
The [approved policy](B5-01_POLICY.md) and
[lifecycle checks](B5-01_LIFECYCLE.md) leave production and educational
publication gated. The owner verified B5-01 locally on 2026-12-18.

**B5-02 trace, 2026-12-18.** PRJ-08 links the private remake to the
approved COM-05 and COM-10 snapshot. COM-06 stores owner-only references
that resolve only while a publication is active. [Local evidence](evidence/b5-02/README.md)
was verified by the owner on 2026-12-20.

**B5-03 trace, 2026-12-20.** [Local evidence](evidence/b5-03/README.md)
covers COM-07 and COM-08, Community reporting under COM-09, restricted
review under SUP-04 and in-app Community events under SUP-01. P5-06
and P5-07 were Verified with B5-03 in Prompt 30 for synthetic local use.
The 66 requirements are unchanged.

### 4.4 Education workspace

| ID | Requirement | Priority | Acceptance condition |
|---|---|---|---|
| EDU-01 | Student and educator dashboards | E | Each context displays authorized, relevant tasks and summaries. |
| EDU-02 | Class CRUD and archive | E | Educator manages own classes; archived classes retain authorized historical access. |
| EDU-03 | Class membership | E | Students may join multiple classes through either approved enrollment method. Authorized staff manage memberships. Archival preserves authorized historical access subject to privacy and retention. |
| EDU-04 | Assignment management | E | Educator creates original, remake or open project assignments with instructions, objectives, deadline and submission requirements. |
| EDU-05 | Educational project workspace | E | Student tracks assigned project independently of public publishing. |
| EDU-06 | Submission and revision | E | Student submits a project snapshot; revision preserves previous submission history. |
| EDU-07 | Assessment and rubrics | E | Educator records grades and feedback; student views own results. |
| EDU-08 | Educational publication approval | E | Completed reviewed projects require explicit educator approval and matching student consent for the same eligible submission version before publication. |
| EDU-09 | Learning resources | E | Educator shares resources; authorized students access them. |
| EDU-10 | Attendance | E | Educator manages sessions and attendance records. |
| EDU-11 | Class discussion | E | Authorized members participate in class-specific discussions. |
| EDU-12 | Quizzes | E | Educator creates quizzes; student attempts and completes them; attempts are recorded. |
| EDU-13 | Personal learning analytics | H | Student views own activity and progress without engagement classification labels. |

Class fields include name, description, institution, cover image, academic period and active/archived status. The multiple-use Class Join Code has configurable expiry and usage limits. The single-use Individual Invitation defaults to seven days and permits one successful redemption. Both are revocable and require secure generation, trusted validation, rate limits, transactional redemption, duplicate-enrollment prevention, membership validation and restricted audit evidence. Authorized historical access after archival is subject to privacy and retention. Assignment fields include class, type, instructions, objectives, deadline, rubric and submission requirements.

**B6-01 trace, 2026-12-21.** [Local evidence](evidence/b6-01/README.md)
for EDU-01–03 and ACC-05–08 was verified locally in Prompt 31. Only protected synthetic
accounts participate. The [P6-09 contract](P6-09_EVENT_CONTRACT.md)
defines events without enabling collection. Real verification authority
and retention still require OPEN-007 and OPEN-011 decisions.

**B6-02 trace, 2026-12-21.** [P6-03 and P6-04](evidence/b6-02/README.md)
are Verified locally for EDU-04–06, PRJ-09 and NFR-01–04. The student confirms a
private project version for class review. This does not publish the project
to Community. The owner confirmed EDU-09 resources belong to P6-07.
The 66 requirements are unchanged.

**B6-03 trace, 2026-12-21.** [P6-05 and P6-06](evidence/b6-03/README.md)
were verified locally in Prompt 33 for EDU-07–08, PRJ-09, COM-05, COM-10 and NFR-01–02.
The educator returns feedback or releases a rubric result on one version.
Approval, learner consent and confirmation of the Community preview
are separate decisions. OPEN-010 holds real assessment policy.

**B6-04 trace, 2026-12-21.** [P6-07 through P6-09](evidence/b6-04/README.md)
are Verified locally for EDU-09–13, ML-01 and NFR-02, 09. Class resources,
attendance, discussion, quizzes and own progress use protected synthetic
accounts only. All eight v1 signals are descriptive. Missing observations
do not establish inactivity. OPEN-010–012 still apply.

### 4.5 Machine learning and analytics

**Prompt 34 trace.** [B7-01](evidence/b7-01/README.md) covers ML-01–03
and NFR-10 within the synthetic scope accepted in Prompt 35. The [feature contract](P7-01_FEATURE_CONTRACT.md)
retains descriptive counts. Matching column order and scaler arithmetic
leaves course exposure, observation period and label validity unresolved.
ML-02 end-to-end parity and ML-03 representative validation remain open.

**Prompt 35 trace.** Prompt 36 verified [B7-02](evidence/b7-02/README.md) for
the local foundations of ML-04, ML-05, ML-08 and NFR-01–04, 10.
Authenticated checks distinguish insufficient from incompatible data.
Only the active class educator can query these synthetic outcomes through
the backend. The validated model pipeline, classifications, prediction
timestamps and operational history remain blocked under OPEN-011 and OPEN-012.

**Prompt 37 trace.** The owner verified [B7-03](evidence/b7-03/README.md) for
the synthetic descriptive portions of ML-06–10 and NFR-01–02, 05, 10.
The active educator can inspect class coverage, per-learner observations
and saved availability checks. Review guidance is read-only. ML-06–08
retain their operational prediction, distribution and history gates.
See [V0.4 readiness](B7-03_READINESS.md). ML-11 remains deferred.

| ID | Requirement | Priority | Acceptance condition |
|---|---|---|---|
| ML-01 | Activity logging | E | Authorized learning events are recorded with user, class context where applicable, event type and timestamp. |
| ML-02 | Feature extraction | E | Feature definitions, aggregation windows, normalization and preprocessing are versioned and match the selected model. |
| ML-03 | Model validation | E | Model suitability for Upcycle data is evaluated before operational predictions are enabled. |
| ML-04 | Python inference service | E | Authenticated backend requests use the validated preprocessing/model pipeline. |
| ML-05 | Engagement classification | E | Eligible records receive Low, Medium or High; insufficient or incompatible data is not forced into a class. |
| ML-06 | Individual analytics | E | Authorized educator can inspect student activity and eligible predictions within their class. |
| ML-07 | Class analytics | E | Class-level summaries show observation period and data coverage. |
| ML-08 | Engagement history | H | Historical results retain model version, observation period and prediction timestamp. |
| ML-09 | Activity breakdown | H | Observed activity is distinguished from model predictions. |
| ML-10 | Intervention support | H | Indicators support educator review, not automated grading or punitive decisions. |
| ML-11 | Model retraining and recommendations | F | Future work requires suitable data and separate evaluation. |

Candidate core signals: login activity, course/class viewing, attendance, resource downloads, assignment submissions, forum participation, quiz attempts and quiz completion. Upcycle-specific signals include project creation, milestones, progress documentation, material preparation, completion, revisions and remakes. The latter are initially descriptive analytics, not inputs to the existing model.

The existing Moodle-derived engagement model is not automatically valid for Upcycle. Constructed engagement labels do not independently establish true engagement. Feature mapping, observation scope, leakage prevention and validation are required. Until then, use descriptive analytics or clearly labeled demonstration data. Streamlit remains a separate academic demonstration; Flutter integration uses the proposed Python API.

### 4.6 Supporting features

| ID | Requirement | Priority | Acceptance condition |
|---|---|---|---|
| SUP-01 | Notifications | H | Relevant community and education events reach authorized recipients. |
| SUP-02 | Settings | H | Users manage supported preferences and privacy options. |
| SUP-03 | Media storage | E | Authorized image/file upload and retrieval work with validation and access controls. |
| SUP-04 | Moderation and verification | H | Authorized reviewers can process reports and educator requests with audit history. |

**B8-01 local scope, Verified in Prompt 39.** SUP-01 covers likes, comments, follows,
confirmed submissions to class owners and released reviews to submitting
learners. SUP-02 covers account preferences, Community preview visibility
and access to existing project consent controls. [Local evidence](evidence/b8-01/README.md)
covers NFR-01–04. OPEN-003 holds push. OPEN-011 holds real data,
policy-dependent controls, account cleanup and managed deletion.

## 5. Business rules and lifecycle

### 5.1 Project lifecycle

Progress states are Not Started, In Progress and Completed. Publishing states are Draft, Published and Archived. Progress, publication, submission and assessment are independent. A project completes explicitly after a valid non-empty required checklist is satisfied. Reopening is explicit and leaves prior publication snapshots intact.

Publication requires completed status, title, description, category, difficulty, materials, tutorial, cover and final result. Preserve original and remake attribution. Community owners self-publish independent snapshots. Educational publication requires educator approval and matching student consent for the same eligible submitted version. Academic grades, memberships and private documentation stay private.

### 5.2 Assignment lifecycle

Assignment publication is separate from each student's project and submission state. Proposed student workflow: Not Started → In Progress → Submitted → Under Review → Revision Required (if needed) → Resubmitted → Graded. Publishing eligibility is separate from grades and submission status. Submission snapshots prevent unilateral changes to assessed work.

### 5.3 Authorization and data integrity

- Owners control private projects; authorized educators may access educational records in their classes.
- Public content is separate from private working data and academic records.
- Class membership and educator verification must be enforced by backend authorization.
- Students cannot modify grades, attendance decisions or predictions directly.
- Prediction access is restricted to authorized educators and necessary backend processing.
- Rules may allow hard deletion of an eligible standalone private draft. Managed, referenced or published projects require trusted operations that respect retention, protected history, media cleanup and attribution.

## 6. Information architecture and design

| Context | Primary navigation |
|---|---|
| Community | Home, Explore, Projects, Profile |
| Education — Learning | Home, Classes, Tasks, Profile |
| Education — Teaching | Home, Classes, Analytics, Profile |

Shared account, notifications, settings and workspace switching remain accessible. Education users can reach the shared gallery through an authorized navigation path. Existing splash, onboarding, authentication and prototype screens should be retained or refined where suitable.

The unified identity uses Material 3, the approved Forest Green #245C43, Sage #6D9B75, Mint #DDEBDD, Off-white #F7F7F0 and Warm Orange #E8A95B palette, and compact floating pill navigation. Use the verified, locally bundled Plus Jakarta Sans font with platform fallback. Follow the UI/UX guidelines for spacing, accessibility, breakpoints and asynchronous states.

## 7. Non-functional requirements

| ID | Requirement | Verification |
|---|---|---|
| NFR-01 | Security | Test authentication, ownership, class boundaries and backend rules, including denied operations. |
| NFR-02 | Privacy | Minimize learning data, restrict access, document collection purposes and define retention/deletion. |
| NFR-03 | Persistence | Verify writes and reads after restart and across authorized devices. |
| NFR-04 | Reliability | Handle failed requests, offline/cache states and retry without misleading success indicators. |
| NFR-05 | Accessibility | Verify contrast, scalable text, labels and touch targets. |
| NFR-06 | Responsive layout | Test supported screen sizes and overflow conditions. |
| NFR-07 | Maintainability | Modular feature structure, reusable components and centralized database access. |
| NFR-08 | Performance | Paginate growing lists and measure responsiveness; numerical targets to be defined after baseline audit. |
| NFR-09 | Testability | Relevant unit, widget, integration and security tests for each feature. |
| NFR-10 | ML accountability | Versioned model, preprocessing, data coverage and limitations; no automated academic decisions. |

## 8. Technical direction

The approved architecture is Flutter/Dart with Riverpod and GoRouter, incremental feature-first presentation, domain and data boundaries, Firebase Authentication and Cloud Firestore for app data, and a separate Python ML service. A centralized DatabaseHelper owns client Firestore queries, feature repositories expose domain operations, and typed models serialize explicitly. Firebase development and emulator configuration are deferred. ML operation requires compatibility, preprocessing parity and representative validation with separate approval.

## 9. Delivery milestones

| Milestone | Outcome |
|---|---|
| V0.1 Functional Foundation | Audit, application foundation, authentication/workspace and core project CRUD. |
| V0.2 Community Edition | Shared gallery, publishing, remakes and community interactions. |
| V0.3 Education Edition | Mini LMS, classes, assignments, submissions and learning activities. |
| V0.4 Intelligent Edition | Validated ML integration and authorized analytics. |
| V1.0 Complete Product | Supporting features, polish, security, testing and deployment readiness. |

Define the learning activity event contract before the first emitting Education feature. Verify security, privacy, accessibility and reliability during feature implementation. Final data policies and approval are required before collecting real student learning activity.

### Practical 2 acceptance mapping

Demonstrate related Users and Projects in Firestore, model serialization, centralized separate CRUD methods, owner-scoped real UI CRUD, a repository-backed `FutureBuilder` with all four states, and server persistence after restart. The early P4-07 checkpoint covers all eight original rubric criteria and is distinct from the full P4-07 and V0.1 exit. Submission logistics and alternate demonstration targets remain subject to lecturer confirmation.

## 10. Definition of done

A feature is complete only when applicable requirements and acceptance conditions are met, UI is consistent, business logic and persistence work, input validation and authorization are tested, UI states and responsive behavior are verified, `flutter analyze` and relevant tests pass, regressions are checked, and changes are documented. Mock or untested functionality must be explicitly identified.

## 11. Open decisions and dependencies

- Confirm reviewer authority, evidence requirements, appeals and retention.
- Resolve assessment scales, exceptions, revision rules, and quiz details before their Education features.
- Approve record-specific privacy, consent, retention and deletion policies before collecting real learning activity or enabling affected operations.
- Validate ML compatibility, preprocessing parity and representative evaluation before operational approval. ML-11 remains deferred.
- Authorize Firebase development and emulator configuration separately, including ownership, region, service activation and billing where applicable.
- Confirm submission logistics and any alternative assessment target with the lecturer. Native Android verification remains pending on a physical device.

## 12. Document governance

This document records approved product scope and the Phase 1 architecture decisions synchronized on 2026-12-13. Implementation and verification are tracked separately. Changes to approved scope require owner approval and scoped updates to the Decision Log and affected documents.
