# Upcycle Project Tracker & Education

## Decision Log

  -----------------------------------------------------------------------------------------------------
  Field                               Value
  ----------------------------------- -----------------------------------------------------------------
  Version                             1.0

  Status                              Phase 1 approvals synchronized; implementation and external gates tracked separately

  Date recorded                       2026-12-13

  Repository path                     `docs/07_DECISION_LOG.md`

  Related document                    `01_PRODUCT_REQUIREMENTS.md` v1.0

  Decision authority                  Product Owner
  -----------------------------------------------------------------------------------------------------

## 1. Purpose and status conventions

This register records product and architecture decisions made during conceptual planning. It is not an implementation report. The conceptual DEC entries retain their original recording history. The product owner approved the Phase 1 decisions and constraints below on 2026-12-13.

**Approved** means the product owner agreed to the direction during discussion. **Proposed** means a technical detail remains subject to review or audit. **Superseded** means a later approved decision replaces an earlier one. Approval of a roadmap does not establish that any feature is implemented.

## 2. Approved decision register

  ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
  ID             Decision                  Selected direction                                                                                                                   Alternative / rationale                                                                                                                                          PRD traceability
  -------------- ------------------------- ------------------------------------------------------------------------------------------------------------------------------------ ---------------------------------------------------------------------------------------------------------------------------------------------------------------- -----------------------------
  DEC-001        Product scope             Complete application integrating community, education and ML                                                                         Practical 2-only scope was not selected; retain the broader product vision while delivering academic milestones incrementally.                                   Sections 1, 2, 9

  DEC-002        Workspace architecture    Two switchable workspaces: Community and Education                                                                                   Unified navigation was not selected; contextual navigation reduces unrelated controls. Student and educator are education contexts, not additional workspaces.   ACC-07, section 6

  DEC-003        Account and activation    Single account, Community access by default; student activation through class membership, educator activation through verification   Role selection at registration was not selected; users can gain capabilities without creating another account.                                                   ACC-04--08

  DEC-004        Publication eligibility   Only completed projects may be published                                                                                             Publishing incomplete projects was not selected; private drafts remain available for work in progress.                                                           PRJ-07, COM-05, section 5.1

  DEC-005        Publishing policy         Hybrid publishing: community self-publishing, remake attribution, educational approval plus student consent                          Neither universal educator approval nor unrestricted educational self-publishing fits the two contexts.                                                          PRJ-08, EDU-08, COM-05

  DEC-006        Education scope           Mini LMS centered on upcycling and project-based learning                                                                            Limited project-only education was not selected; include classes, assignments, resources, attendance, discussion, quizzes and assessment.                        Section 4.4

  DEC-007        ML visibility             Engagement classification available only to authorized educators                                                                     Student-facing classification was not selected; students see their own activity, progress and feedback without classification labels.                            Section 4.5, NFR-02, NFR-10

  DEC-008        Visual identity           Unified visual identity with contextual layouts                                                                                      Different workspace color identities were not selected; retain a coherent product identity.                                                                      Section 6, NFR-05--06

  DEC-009        Development strategy      Feature-based development                                                                                                            UI-first development was not selected; integrate data, logic, interface and testing incrementally to reduce rework.                                              NFR-07, NFR-09, section 10

  DEC-010        Backend architecture      Hybrid Firebase application backend and Python ML service                                                                            A fully custom backend was not selected; Firebase provides application infrastructure while Python supports ML processing.                                       Section 8

  DEC-011        Delivery strategy         Nine development phases and five product milestones                                                                                  Deliver the complete product incrementally rather than treating Practical 2 as the final scope.                                                                  Section 9
  ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

All entries above are approved at the conceptual level. Alternatives are summarized from the planning discussion; they are not claims of measured technical superiority.

## 3. Implementation implications

### DEC-001, DEC-011 --- Scope and delivery

-   Preserve useful Practical 1 functionality and sample content. Audit before replacing existing code.
-   Deliver V0.1 Functional Foundation, V0.2 Community Edition, V0.3 Education Edition, V0.4 Intelligent Edition and V1.0 Complete Product.
-   Keep Practical 2 acceptance evidence traceable to the original assessment requirements. Do not represent planned functionality as working functionality.

### DEC-002, DEC-003 --- Workspace and authorization

-   Use shared identity and account management. Switching workspace must not require a second account or sign-in.
-   Class-specific permissions must be enforced by backend authorization; UI visibility is not sufficient.
-   A person may be an educator in one class and a student in another. The exact dual-role navigation and verification workflow remain open.

### DEC-004, DEC-005 --- Project lifecycle

-   Separate progress state (Not Started, In Progress, Completed) from publication state (Draft, Published, Archived).
-   Original and remake projects share the core project model; preserve remake attribution.
-   Educational publication requires educator approval and student consent. The PRD proposes version-specific approval and separate publication snapshots to protect private and assessed work.
-   Completion does not automatically publish a project. Keep academic records private.

### DEC-006, DEC-007 --- Education and intelligence

-   Build learning activities around upcycling projects rather than replicating a general-purpose LMS without scope control.
-   Restrict engagement classifications to educators authorized for the relevant class. Do not use classifications for automatic grading or expose them publicly.
-   The existing Moodle-derived model requires feature compatibility and validation before real Upcycle inference. Use descriptive analytics or explicitly labeled demonstration data until validation is sufficient.
-   Define the versioned learning activity event contract before the first Education emitter. Use synthetic fixtures until real student activity collection has separate privacy approval.

### DEC-008, DEC-009 --- Design and engineering

-   Maintain the established eco-friendly palette and shared design system. Community emphasizes discovery, student views emphasize tasks, educator views emphasize management and analytics.
-   Implement each feature with relevant requirements, data models, business logic, UI states, authorization and tests.
-   Use the approved incremental feature-first structure without broad rewrites. Preserve working behavior and document changes.

### DEC-010 --- Backend

-   Flutter/Dart remains the application frontend. Firebase handles application data and identity; Python handles ML processing.
-   Firestore is the approved primary database under OPEN-002. OPEN-003 authorizes the local Auth and Firestore foundation under P2-03. Hosted setup remains a separate decision.
-   FastAPI is the proposed ML API; Streamlit remains a separate academic demonstration. Confirm hosting, service authentication and data contracts before integration.

## 4. Phase 1 decision register and remaining gates

Approval and disposition date: **2026-12-13** (Product Owner). Approved entries authorize documentation synchronization. Preconditions and externally gated follow-up remain open.

| ID | Original topic | Status | Approved direction and remaining conditions | Requirement and task references |
|---|---|---|---|---|
| OPEN-001 | State management and routing | Approved | Riverpod for state and dependency injection, GoRouter for auth-driven declarative routes, and isolated provider scopes and fixtures. Select compatible versions during authorized work. | ACC-07–08, NFR-07, 09; P2-02, P3-05 |
| OPEN-002 | Database structure | Approved | Firestore with bounded documents and appropriate subcollections. Centralized client DatabaseHelper constructs and executes queries. Feature repositories are separate. Typed models implement `toMap()` and `fromMap()`. Initial related collections are Users and Projects. Validate concrete schema and indexes during implementation. | PRJ-02, NFR-03, 07, 09; P2-04–05, P4-01–02 |
| OPEN-003 | Firebase services | Local development authorized; hosted decisions open | On 2026-12-13 the owner lifted the deferral for local Firebase Authentication and Firestore Emulator Suite setup under P2-03. Use the `demo-upcycle` project and synthetic data. Hosted project ID, ownership/access, region, app registration, providers, billing and deployment require separate approval. Storage, trusted Functions and FCM retain their roadmap gates. Operational P2-05 and downstream Auth/CRUD still require their own acceptance evidence. | ACC-01–02, SUP-01, 03, NFR-01–04; P2-03–05, P3-01, P4-01–02 |
| OPEN-004 | Folder structure | Approved | Incremental feature-first presentation/domain/data boundaries. Preserve reusable Practical 1 components, with abstraction added where needed. | NFR-07, 09; P2-01–02, P2-04 |
| OPEN-005 | UI details | Approved | Material 3 and approved palette; local/platform type first, then locally bundled Plus Jakarta Sans subject to licensing and asset verification. Use the active onboarding copy, shared template and illustrations, compact floating pill navigation and approved spacing, breakpoints, accessibility and async states. | NFR-05–07, 09; P2-01–02, P8-03 |
| OPEN-006 | Multi-role navigation | Approved | Community and Education remain the two primary workspaces. Education offers Learning and Teaching contexts to eligible users, including dual-role users. Class-scoped authorization is independent of navigation. | ACC-04–08, EDU-01; P2-02, P3-03–05, P6-02 |
| OPEN-007 | Verification and moderation | Proposed; reviewer policy pending | Preserve designated reviewer and trusted approval boundaries. Confirm reviewer authority, evidence requirements, appeals and retention before enabling the workflow. | ACC-06, SUP-04, NFR-01–02; P3-04, P5-07 |
| OPEN-008 | Class lifecycle | Approved | Multiple-use Class Join Code with configurable expiry and usage limit; single-use Individual Invitation with seven-day default expiry and one successful redemption. Both are revocable and server-validated, with secure token generation, rate limits, transactional redemption, duplicate-enrollment prevention, membership validation and audit evidence. Preserve authorized archived access subject to privacy and retention. This supersedes the earlier single-use-only proposal. | ACC-05, 08, EDU-02–03, NFR-01–02; P3-04, P6-01 |
| OPEN-009 | Project integrity | Approved | Independent progress, publication, submission and assessment states. Explicit completion with a valid nonempty required checklist and explicit reopening. Independent publication snapshots and original/remake attribution. Educational publication requires same-version educator approval and matching student consent. Rules-guarded deletion only for eligible standalone private drafts; trusted deletion for managed, referenced or published projects with retention and attribution. | PRJ-02, 05, 07–09, COM-05, 10, EDU-06–08; P4-01–04, P4-06, P5-03–04, P6-04–06 |
| OPEN-010 | Assessment policy | Proposed; detail deferred | Preserve bounded educator-configurable assessment. Final grading scales, deadline exceptions, revision policy and quiz rules remain pending for the related Education work. | EDU-04, 06–07, 12; P6-03–05, P6-08 |
| OPEN-011 | Privacy | Proposed; policy pending | Preserve record-specific privacy, consent, retention and access controls. Final notice, retention and deletion policy require approval. No authorization to collect real student learning activity. | NFR-01–02, ACC-03, ML-01; P3-02, P6-01, P6-09, P8-02 |
| OPEN-012 | ML contract | Approved validation constraint; operational approval pending | Require versioned features and model, compatibility, preprocessing parity, representative evaluation, and explicit insufficient or incompatible data states. Keep operational classification disabled until evidence and separate approval. ML-11 remains deferred. | ML-01–11, NFR-10; P6-09, P7-01–06 |
| OPEN-013 | Academic compliance | Approved database approach and checkpoint; external confirmation pending | Firestore, all eight original criteria and the early P4-07 checkpoint are approved. Full P4-07 and V0.1 acceptance remain separate. Confirm submission logistics and any alternate demonstration target with the lecturer. | PRJ-02, NFR-03, 09; P2-03–05, P3-01, P4-01–02, P4-07 |
| OPEN-014 | Existing implementation | Approved audit baseline | Accept the audited prototype and record defects and limits. Native Android remains unverified; prefer a physical device. USB debugging, ADB authorization/detection, APK installation and runtime checks are pending. Emulator DLL loader issue is unresolved and diagnosis/repair deferred. Windows desktop tooling is optional. | NFR-04, 09; P1-01–05, P4-07, P9-01–02 |
| OPEN-015 | Documentation details | Approved | Preserve 11 master documents, historical Practical 1 materials and traceable requirement, decision, task and testing links. Record material changes only after approval. | All applicable IDs; P1-05, P9-04 |

### Option A — Partial B3-02 acceptance and B4-02 exception

The product owner approved Option A on 2026-12-13. P3-03, P3-04 and P3-05
are Verified within their local scope. P3-02 remains Blocked pending the
OPEN-011 privacy and retention decision and a trusted account cleanup
operation. B3-02 is partially accepted and Phase 3 remains incomplete.
Account deletion is mandatory before final release.

Verified P4-02 and the OPEN-009 lifecycle are sufficient to start B4-02
independently of the outstanding Phase 3 gate. The exception covers
P4-03 and P4-04. The B4-03, full P4-07 and V0.1 prerequisites continue
to apply.

### B4-03 dependency exception and Phase 5 gates

On 2026-12-14 the product owner accepted B4-02, P4-03 and P4-04
within the verified local scope and authorized B4-03 independently of
P3-02. P3-02 remains Blocked under OPEN-011 and needs trusted account
cleanup. B3-02 is partially accepted, Phase 3 is incomplete, and account
deletion remains mandatory before final release.

Keep the temporary structure cap at four entries per section and five
overall during B4-03. Before Phase 5 publication, approve and validate a
scalable layout for ordered content and a trusted lifecycle validator that
reads the authoritative required checklist, preserves stable IDs and revisions,
and enforces completion and relationship protections atomically. The owner
will also conduct manual Chrome and physical Android testing after B4-03
and before authorizing Phase 5. Automated checks and technical readiness
are recorded separately. Local Storage emulation is authorized in
`demo-upcycle` for the B4-03 media workflow.

### Phase 4 corrective maintenance and Android image deferral

On 2026-12-14 the product owner reported 12 of 13 Android manual checks
passed and authorized continuing development with manual Android image
selection and upload deferred. On 2026-12-22 the owner authorized the
[Prompt 38 correction](evidence/p38/README.md). The owner exercised native
selection and upload against the local emulators. Prompt 39 accepted those
tested corrective workflows. P4-05 remains In Review.
Cross-account and managed-deletion manual checks remain separate gaps.
P3-02 and the unresolved portion of P4-06 remain Blocked.

The owner authorized the Phase 4 correction and local emulator-first
TD-001 work. The implemented command is scoped to private project
structure and its checklist lifecycle.
See the [corrective evidence](PHASE_4_CORRECTIVE_EVIDENCE.md).

### Option A — Conditional Phase 4 closure

On 2026-12-14 the owner accepted MT-001 through MT-008, TD-001 and the
Android Firebase startup and authentication corrections within their
verified local scope, including the reported 12 of 13 manual Android
passes. That decision deferred Android image selection and upload.
Prompt 38 subsequently exercised these on a new debug build. This does
not sign off the earlier corrective APK, remaining cross-account and
managed-deletion manual checks, or the full owner Chrome checkpoint.

Phase 4 is conditionally closed for sequencing under a scoped exception
to the full Phase 3, Phase 4 and V0.1 predecessor and earlier manual
checkpoint gates. These remain required for full acceptance. Phase 3
is incomplete and B3-02 remains partially accepted. P3-02 and P4-06
are Blocked. P4-07 is partially accepted and remains In Review.
B4-03 is partially accepted. The early Practical 2 checkpoint retains
its separate Verified disposition. Hosted Firebase and production
deployment remain unverified.

The owner authorized progression subject to a successful B5-01 dependency
and security assessment. The [readiness assessment](B5-01_READINESS.md)
finds independent B5-01 development Conditionally Ready after owner
review and authorization to start. The exception applies only to
emulator-first P5-03 → P5-01 → P5-02 using synthetic data. Existing
Education restrictions and protected deletion denials stay in force.
Publication activation requires approved publication media and archive
policy, and tested trusted commands, storage access, snapshot isolation
and lifecycle protection. Account deletion, managed deletion,
required manual acceptance, security, privacy, record-specific retention
and authorized production verification remain release gates.

### Repository recovery after DIAG-001

On 2026-12-14 the product owner authorized the rebase abort,
workspace-only JDK 21 setting, documentation reconciliation and local
verification. The restored branch retains the accepted Phase 4 code.
B5-01 stays Not Started and Conditionally Ready subject to separate
implementation authorization. The [recovery record](REPOSITORY_RECOVERY_EVIDENCE.md)
documents results. Publication approval, outstanding manual acceptance
and final release gates continue under the Phase 4 closure decision.

### B5-01 local development authorization and activation hold

On 2026-12-15 the owner confirmed acceptance of DIAG-001 recovery
and the disappearance of the red Explorer indicators. The owner
authorized synthetic local P5-03 → P5-01 → P5-02 only. Phase 3,
Phase 4 and V0.1 retain their earlier dispositions. The new work
is [In Review](B5-01_EVIDENCE.md). No next batch is authorized.

The local implementation exercises independent copies, protected
history, stable attribution, a separate result slot and version-bound
authenticated access. These [policy recommendations](B5-01_POLICY.md)
remain proposed. The owner has not approved activation, history
visibility, deleted-creator treatment, cleanup authority or retention.
OPEN-003 hosting and OPEN-011 privacy and deletion gates remain open.
No change to the approved scope of OPEN-009.

### B5-01 owner decision on 2026-12-15, recorded before lifecycle implementation

The owner accepted the technical implementation and visual design within
the synthetic scope of [the first review](B5-01_EVIDENCE.md). The owner
approved independent immutable snapshots and copies, authenticated exact
version delivery, immediate archive revocation, stable IDs and new versions,
separate photos, preview and explicit sharing permission, client compression
and authoritative validation. The [local policy](B5-01_POLICY.md) records
the approved provisional periods, neutral deleted-creator attribution,
restricted authority and fenced 24-hour staging cleanup. The
[UI register](03_UI_UX_GUIDELINES.md#approved-community-improvements)
is approved with only UI-004–006 and UI-012 in this scope.

Ordinary synthetic accounts may exercise the lifecycle only in an explicitly
authorized isolated emulator suite. Production remains disabled. OPEN-011
remains mandatory for real data. Final lifecycle acceptance is pending and
no later batch is authorized.

### 2026-12-16 · Standalone public demonstration

The owner authorized an additional [v0.1.0-beta.1 checkpoint](BETA_01_DEPLOYMENT.md)
on free static Hosting. Use the dedicated `upcycle-beta-1` site with
`UPCYCLE_FIREBASE_ENV=demo`, a fixed synthetic visitor, read-only public
examples from the workshop sheet and browser-local project storage. A
visible notice discloses persistence and the in-memory fallback. Public
visitors cannot authenticate, upload, publish or use the Education workspace.

This exception covers only the static demonstration. Backend deployment,
production data and billing remain closed. Retain OPEN-003, OPEN-011,
account and managed deletion, retention, security and manual verification
gates. The owner reported Prompt 26 complete. The existing lifecycle record
and tracker still show B5-01 In Review. This deployment changes no acceptance
status or counts in the 52 tasks and 29 execution units. No later batch began.

### Prompt 28 acceptance and sequencing on 2026-12-18

The owner accepts P5-01, P5-02, P5-03 and B5-01 as Verified within the
synthetic local scope. This brings the totals to 21 of 52 tasks and 14 of
29 execution units. The owner authorizes B5-02 in order, P5-04 then
P5-05, with UI-001 and UI-007. Collect local evidence for P5-04 before
P5-05 and hold both for owner review. Existing release gates, partial
acceptances, public demo configuration and later batch boundaries stand.

**Local implementation decisions for review.** The remake key combines
the new owner with a hash of the publication ID and version. Retrying
reopens the copy without resetting changes. This limits the owner to
one copy per version. A newer version can start a separate project.
Bookmarks follow the active version of a stable publication ID. Keeping
references avoids retaining a second copy of archived content. A member
may still remove an unavailable entry. Unsaving clears memberships.
Deleting a collection keeps the bookmarks. The local limits of 30 groups
per account and 200 members per group keep changes atomic, including
a full collection deletion. Larger limits would need a different deletion
contract and contention tests. [B5-02 evidence](evidence/b5-02/README.md)

### Prompt 29 acceptance and local authorization on 2026-12-20

The owner verified P5-04, P5-05 and B5-02 within the synthetic scope,
bringing progress to 23 of 52 tasks and 15 of 29 units. P5-06 precedes
P5-07. Both require review. Include relevant in-app Community events
only. Cross-workspace preferences and push remain future work. Limit
reviewer grants to controlled synthetic fixtures. OPEN-007 and OPEN-011
remain gates for production authority, appeals, evidence and retention.

**Local decisions pending review.** Pin likes and comments to a version,
keep follows tied to the creator, and suppress notifications to oneself.
An identical active comment by the same author on the same version is
a duplicate. Store transactional counters separately from the immutable
card. Close changed targets as stale. A reviewer cannot decide their
own complaint or their own content. Takedown closes the head and its
link without deleting the private original or protected history. No
restoration or purge is authorized. The reviewer designation here is
a protected emulator fixture, independent of all Education privileges.

### Prompt 30 acceptance and local authorization on 2026-12-20

The owner verified P5-06, P5-07 and B5-03 and closed Phase 5 within
the synthetic local scope. Progress is 25 of 52 tasks and 16 of 29 units.
Full V0.1 and V0.2, deletion, retention, authority, hosted, manual and
production gates remain open. TD-002 and TD-003 record the legacy process
teardown and SDK warning. Prompt 30 authorizes the P6-09 contract, P6-01
and P6-02 only. Hold B6-01 for owner review.

**Local choices pending review.** Require a protected synthetic grant
and verified Auth claim together for Teaching. Limit class administration
to the educator owner. Bind individual invitations to a private learner
reference. Join codes last 1–90 days with 2–200 seats. Limit attempts
to ten per minute per account, with separate issue and redeem counters.
Both methods require an authorized issuer at redemption. Removal
blocks re-entry to the same class. Only an unused class that
has never issued a credential can be deleted. Archive preserves read-only
history. Use bundled covers. These choices do not decide OPEN-007,
OPEN-010, OPEN-011 or OPEN-012. No real activity, predictions or purge.

### Prompt 31, 2026-12-21

The owner verified P6-01, P6-02 and B6-01 in local synthetic scope
and authorized P6-03 then P6-04. Progress is 27/52 and 17/29.
The owner retained standalone resources in P6-07, B6-04.
Hold [B6-02](evidence/b6-02/README.md) for owner acceptance. No B6-03.

Local choices pending review include editable drafts, fixed published
briefs, one project per assignment per learner and one assignment per
project. Remakes retain attribution. Open accepts either origin.
Use 1–8 objectives and 1–8 unscored criteria. No deadline exceptions.
Only a protected synthetic revision request and a newer project
revision allow resubmission. Preserve OPEN-009 without deciding OPEN-010.
OPEN-007, OPEN-011, OPEN-012, release gates and TD-002/TD-003 stay open.

### Prompt 32, 2026-12-21

The owner verified B6-02, P6-03 and P6-04 locally and provisionally
accepted the documented choices. Progress reached 29/52 tasks and
18/29 units. Hold [P6-05, P6-06 and B6-03](evidence/b6-03/README.md)
In Review. B6-04 has no authorization.

For synthetic testing only, an educator chooses an integer maximum
of 1–100 for each fixed criterion, awards 0 to that maximum and writes
feedback. Sum points without a pass threshold. One immutable release per
version. A feedback-only return permits a newer revision before the
deadline. Permit grading after closure in an active class. No late
exception, automatic grade, appeal or override. OPEN-010 remains open.

For the local OPEN-009 workflow require completed, reviewed originals
on the current revision. Preserve the P5-03 restriction on remake
publication. No score threshold. Approval and consent can be revoked.
Withdrawal archives the matching live snapshot. Membership removal
blocks class reads and new publishing. The owner retains a private
withdrawal control for a previously consented copy. Protected history
remains subject to OPEN-011. No real activity, predictions, activation
or deployment. Preserve OPEN-007, OPEN-012, TD-002, TD-003 and all gates.

### Prompt 33, 2026-12-21

The owner verified B6-03, P6-05 and P6-06 locally with provisional
assessment and consent decisions. Progress reached 31/52 tasks and
19/29 units. Hold [B6-04 and P6-07 through P6-09](evidence/b6-04/README.md)
and the V0.3 review for owner acceptance. Phase 7 has no authorization.

Local trial choices only. Publish standalone UTF-8 text up to 64 KiB.
Attendance opens immediately, closes manually and allows revision-checked
corrections until closure. Authors may withdraw contributions. The class
owner may lock a discussion or remove a contribution. Removal hides the
content and retains protected history pending OPEN-011.

For OPEN-010 test one resumable attempt on a published quiz. The educator
selects a single correct option per question and 1–100 whole points.
Use exact choices, no partial credit, no pass threshold or effect on
assignment grades. Manual closure stops submissions. A completed result
is final. These provisional rules leave real grading and quiz policy open.

Use only protected synthetic users on reserved loopback ports. Follow
the [v1 event contract](P6-09_EVENT_CONTRACT.md). No real learning data,
engagement labels, model work or release activation. Preserve OPEN-007,
OPEN-010, OPEN-011, OPEN-012, TD-002, TD-003 and all existing release gates.

### Prompt 34, 2026-12-21

The owner verified P6-07, P6-08, P6-09 and B6-04. Phase 6 is closed
locally at 34/52 tasks and 20/29 execution units. Prompt 33 resource,
attendance, discussion and quiz policies are provisional for synthetic
local use. Preserve OPEN-007, OPEN-010, OPEN-011, OPEN-012, TD-002,
TD-003 and all other existing release gates.

Only [B7-01](evidence/b7-01/README.md) is authorized. Hold P7-01 and
P7-02 In Review. Use separate account and class scopes, closed observation
windows with an exclusive end and explicit missingness. These local
verification conventions set no production window or sufficiency threshold.
The academic index uses its own inputs to construct targets. Per-course
preprocessing and independent transfer validity are unproven. Hold
operational ML. No real-data access, classification, B7-02 or deployment.

### Prompt 35, 2026-12-21

The owner verified P7-01, P7-02 and B7-01 for synthetic local use only.
Totals are 36/52 verified tasks and 21/29 completed execution units.
Only [B7-02](evidence/b7-02/README.md) is authorized. P7-03 and P7-04
remain In Review. The negative transfer finding still governs.

Local implementation choices include an enrollment-to-cutoff class window,
single-worker service identity and an immutable history of unavailability.
These set no operational cadence, threshold, privacy or retention policy.
Record creation time cannot stand in for a prediction timestamp. No model
activation, representative evaluation, classified history, real collection,
B7-03 or deployment. Preserve OPEN-003, OPEN-007, OPEN-010, OPEN-011,
OPEN-012, TD-002, TD-003, ML-11 deferral and all existing release gates.

### Prompt 36, 2026-12-22

The owner verified P7-03, P7-04 and B7-02 for synthetic local foundations
only. Progress is 38/52 verified tasks and 22/29 completed execution units.
P7-05, P7-06 and [B7-03](evidence/b7-03/README.md) remain In Review.

Local implementation choices include a bounded whole-class snapshot,
enrollment-specific starts, an exclusive cutoff, denominators per activity
and explicit unavailability. These establish no production window or
minimum engagement threshold. Saved checks retain their original meaning.
Keep educator check-ins voluntary and human-led. No ranking, automatic
grading, punitive action, student labels or real data. [Operational V0.4](B7-03_READINESS.md)
is blocked. All prior release gates, technical debt and ML-11 deferral
remain. No Phase 8 or deployment.

### Prompt 37, 2026-12-22

The owner verified P7-05, P7-06 and [B7-03](evidence/b7-03/README.md),
closing Phase 7 for synthetic local foundations only. Progress is 40/52
verified tasks and 23/29 completed execution units. Operational V0.4
remains blocked. Only [B8-01](evidence/b8-01/README.md) was authorized.
P8-01, P8-02 and B8-01 entered review at that checkpoint.

The accepted local implementation has five opt-out in-app
event types, generic Education notices, optional masking of Community
previews and explicit account saves. Retain prior records when muted.
Consent is still per eligible version. No new policy, blanket consent,
real learning data, operational predictions, FCM or deployment.
Preserve OPEN-003, OPEN-007, OPEN-010, OPEN-011, OPEN-012, TD-002,
TD-003 and all earlier gates. B8-02 was outside Prompt 37.

### Prompt 39 · Phase 8 local acceptance and B8-02

On 2026-12-22 the owner verified [P8-01, P8-02 and B8-01](evidence/b8-01/README.md)
for synthetic local use. The owner also accepted the [tested Android
corrections](evidence/p38/README.md) as maintenance. No new task or unit.
P4-05 remains In Review with remaining media and deletion gates preserved.
Progress is 42/52 verified tasks and 24/29 completed units.

[B8-02](evidence/b8-02/README.md) is In Review for P8-03 then P8-04.
OPEN-005 permits the verified local Plus Jakarta Sans asset. Retain
the floating pill, role boundaries and original routes. Hold Phase 9,
production, demo redeployment, operational ML, push and policy-dependent
deletion or retention. No change to existing release gates.

### Prompt 40 · Phase 8 closure and B9-01

On 2026-12-22 the owner verified [P8-03, P8-04 and B8-02](evidence/b8-02/README.md)
and closed Phase 8 for synthetic local use. This brings progress to 44/52
verified tasks and 25/29 completed execution units. The owner authorized
P9-01 followed by P9-02 within that scope. Earlier release gates remain
open. This decision grants no authority for B9-02, deployment, push,
account or managed deletion, real data collection or operational ML.

## 5. Change control

1.  Identify the affected decision ID and requirement IDs.
2.  Record the proposed change, rationale, alternatives, risks and affected milestones.
3.  Obtain product owner approval before changing approved product scope or business rules.
4.  Add a new decision entry and mark replaced decisions as Superseded; preserve history.
5.  Update the PRD, architecture, database design, UI guidelines, roadmap, task tracker and tests as applicable.
6.  Implement only the authorized task; record verification results and remaining limitations.

Codex may make routine local implementation choices within approved requirements. It must surface conflicts, material architecture changes and unresolved business rules instead of silently choosing a new product direction. Security defects should be reported and addressed within authorized scope; approval is not a reason to bypass security.

## 6. Decision entry template

``` text
Decision ID:
Title:
Status: Proposed | Approved | Superseded | Rejected
Recorded date:
Approval date (if known):
Decision owner:
Context:
Options considered:
Selected option:
Rationale:
Consequences and risks:
Affected requirements and documents:
Supersedes / superseded by:
Verification or follow-up:
```

## 7. Revision history

  ----------------------------------------------------------------------------------------------------------------------------------
  Version                 Date recorded           Change
  ----------------------- ----------------------- ----------------------------------------------------------------------------------
  1.0                     2026-12-13              Initial register of approved conceptual directions and open technical decisions.

  ----------------------------------------------------------------------------------------------------------------------------------

2026-12-13 Phase 1 closure records the product owner's actual approval date, synchronized scope and remaining gates in §4.

## 8. Phase 2 closure and execution strategy approval

On **2026-12-13**, the product owner accepted P2-05, closed Phase 2 for
the verified local development scope, and approved execution batches for
Phases 3–9. The approval covers documentation and planning. Phase 3
implementation requires separate authorization.

The strategy reduces separate kickoffs and review reports by grouping
dependent tasks that share implementation context and tests. The validated
plan retains Phases 1 and 2 as ten individual tasks and groups the
remaining 42 tasks into 19 batches. Original requirement IDs, task IDs,
acceptance criteria, milestones, and the original DEC and OPEN registers
continue to govern scope. Owners accept each original task against its
evidence. A blocked task retains its status, and execution can stop at a
safe checkpoint.

P2-05 now has accepted operational evidence for the local Rules and
index definitions described under OPEN-003. Hosted configuration, hosted
index enforcement and production verification remain open. The early
Practical 2 predecessor exceptions remain in force under OPEN-013.
Reviewer, assessment, privacy, native Android and ML gates retain their
existing dispositions.

See the [phase closure record](06_TASK_TRACKER.md#phase-2-local-foundation-closure),
[batch register](06_TASK_TRACKER.md#9-execution-batch-register) and
[batch verification procedure](08_TESTING_GUIDELINES.md#batch-verification).
