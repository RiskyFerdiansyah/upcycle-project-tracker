# Upcycle Project Tracker & Education

## System Architecture Document (SAD)

  -----------------------------------------------------------------------------------------------------
  Field                               Value
  ----------------------------------- -----------------------------------------------------------------
  Version                             1.0

  Status                              Phase 1 architecture decisions approved 2026-12-13; implementation pending

  Date                                2026-12-13

  Repository path                     `docs/02_SYSTEM_ARCHITECTURE.md`

  References                          `01_PRODUCT_REQUIREMENTS.md` v1.0; `07_DECISION_LOG.md` v1.0

  Authority                           Product Owner
  -----------------------------------------------------------------------------------------------------

## 1. Purpose and architectural drivers

This document translates the approved product direction into an implementation-oriented architecture. DEC-002, DEC-003, DEC-007, DEC-009 and DEC-010 establish two switchable workspaces, one account with activated capabilities, educator-only engagement classifications, feature-based delivery and a hybrid backend. OPEN-001, OPEN-002 and OPEN-004 approve the Flutter and data architecture. OPEN-003 retains Firebase as the target with configuration deferred. OPEN-012 approves the validation gate for ML; operational classification remains disabled pending evidence and approval. Migrate incrementally from the audited Practical 1 prototype.

The architecture must support shared community discovery, private project tracking, class-scoped education, versioned submissions and publications, secure multi-user persistence, and independently validated ML inference. Prefer managed infrastructure and a modular monolith on the client over unnecessary microservices. Security, accessibility and testing are continuous requirements (NFR-01--10).

## 2. System context and trust boundaries

``` mermaid
flowchart TD
  U[Community member / Student / Educator] --> F[Flutter application]
  F --> A[Firebase Authentication]
  F -->|Authorized reads and ordinary writes| D[Cloud Firestore]
  F -->|Authorized media operations| S[Cloud Storage]
  F -->|Authenticated privileged commands| C[Cloud Functions]
  C --> D
  C --> S
  C --> N[Firebase Cloud Messaging]
  N --> F
  C -->|Service-authenticated inference request| M[Python FastAPI service]
  M --> P[Versioned preprocessing and model]
  M -->|Validated result| C
  T[Streamlit academic demonstration] --> Q[Separate demo model pipeline]
```

Flutter is an untrusted client. Firebase Security Rules protect direct Firestore and Storage operations; privileged server operations must perform their own authorization because Admin SDK access bypasses rules. The Python service is a separate restricted trust boundary, not a public prediction endpoint for students. Streamlit is independent of production identity and student data. The diagram represents logical dependencies, not deployed infrastructure.

## 3. Technology and component responsibilities

  ----------------------------------------------------------------------------------------------------------------------------------------------------------------
  Component               Selected / candidate technology   Responsibility / adoption gate
  ----------------------- --------------------------------- ------------------------------------------------------------------------------------------------------
  Mobile UI               Flutter/Dart, Material 3          Preserve existing screens and reusable assets; apply unified theme

  State                   Riverpod                          Approved for state and dependency injection; use isolated ProviderScopes and fixtures in tests

  Routing                 GoRouter                          Approved for auth-driven redirects, nested workspace navigation and route guards

  Identity                Firebase Authentication           Account identity, email verification, password reset, session lifecycle

  Primary database        Cloud Firestore                   Related documents, authorized queries, persistence and synchronization

  Media                   Cloud Storage                     Project images and learning files; access and upload validation

  Privileged operations   Cloud Functions                   Membership, verification, publication, assessment and other cross-record invariants

  Messaging               FCM                               Optional push delivery; durable notification records remain authoritative

  ML service              Python/FastAPI                    Validated feature processing and inference

  ML pipeline             Scikit-learn / TensorFlow-Keras   Select evaluated artifact, not an assumed winning algorithm

  Academic demo           Streamlit                         Separate demonstration; not a Flutter integration dependency

  Version control         Git/GitHub                        Reviewable commits, documentation and rollback
  ----------------------------------------------------------------------------------------------------------------------------------------------------------------

Select and verify compatible dependency versions during authorized implementation. OPEN-003 authorizes local Firebase Auth and Firestore configuration for P2-03. Hosted project creation, region, billing, hosted service enablement and credentials require separate authorization. Use separate development/test and production environments. Keep service account keys out of Flutter and Git.

## 4. Flutter application architecture

Use feature-first modules with a lightweight separation of presentation, state/application logic and data access. Widgets render state and dispatch actions; application controllers coordinate workflows; repositories expose domain operations; the centralized database agent owns Firestore queries. Auth, Storage and privileged command adapters handle their own service boundaries. Avoid direct SDK calls in widgets and avoid a generic database agent that allows arbitrary user-controlled collection paths.

``` text
lib/
  main.dart
  app/
    app.dart
    router.dart
    theme.dart
  core/
    database/
      database_helper.dart
    services/
      auth_service.dart
      storage_service.dart
      command_service.dart
    errors/
    utils/
  shared/
    widgets/
    layouts/
    models/
  features/
    onboarding/
    auth/
    workspace/
    profile/
    projects/
    community/
    education/
    analytics/
    notifications/
```

Complex feature modules may contain `models/`, `repositories/`, `providers/`, `screens/` and `widgets/`. Education may be subdivided into classes, assignments, submissions, resources, attendance, discussions and quizzes as complexity grows. Do not create empty layers merely to match this tree. Existing onboarding and auth files may be migrated incrementally after audit. Keep assets and tests outside `lib/`. Use feature-first presentation (screens, widgets and Riverpod controllers), domain (typed models, business rules and repository contracts) and data (feature repository implementations and serialization/adapters). Introduce a boundary when it has a concrete responsibility. Reuse suitable audited onboarding, layouts and other Practical 1 components.

Dependency direction: Screen → Controller/Provider → Repository → DatabaseHelper or service adapter → SDK/backend. Models use explicit serialization (`toMap` / `fromMap`), typed enums, null handling and server timestamp conversion. Repositories translate SDK failures into domain errors. Inject adapters for tests; do not initialize Firebase inside individual screens. Use Riverpod overrides in a fresh provider scope and fresh fixtures per test. GoRouter observes authentication and authorized context; backend rules and trusted operations enforce scope. Deny unauthorized deep links and revalidate context on session or membership changes.

For Practical 2, expose a repository-backed Future to a `FutureBuilder` on the project list, with loading, error, empty and data states. Cache the Future outside build and refresh after successful mutations. Riverpod may coordinate refresh and other state but must not remove this assessment evidence. Live streams may be added where appropriate without replacing the required demonstration. Use the eight-criterion checklist from the original rubric. Confirm submission logistics and any alternate demonstration target under OPEN-013.

P2-04 implements `DatabaseHelper` under `lib/core/database/`.
`FirestoreDatabaseHelper` is the client adapter and owns Firestore paths,
filters, ordering, pagination and transaction construction. The
`databaseHelperProvider` consumes the initialized Firestore client from
the P2-03 bootstrap. It is unavailable in prototype mode. Presentation
consumes typed repositories without an SDK dependency. B4-01 connects
FirestoreUserRepository and FirestoreProjectRepository to DatabaseHelper.
The initial project record covers standalone private drafts.

Database account scopes are derived from Firebase Auth UID. A scope
expires on sign-out or account change and drops results that arrive after
expiry. Riverpod keys the list Future by Firebase UID and detail Futures
by UID and project ID. My Projects renders a FutureBuilder with retry,
empty and populated states, and invalidates affected Futures after a
confirmed mutation. A fresh first page resets the pagination cursor.
Private views require server-confirmed results and show retry guidance
for cached or pending snapshots. The prototype store supplies Community
demo tutorials and the explicit in-memory demonstration mode.

## 5. Identity, workspace and routing

Firebase UID is the canonical account identifier. Profile records are not credential stores. All accounts start with Community capability; student access derives from valid class membership, educator capability from authorized verification, and class-level authority from membership. A verified educator is not automatically authorized for every class. Administrator workflow remains open (OPEN-007).

B3-01 injects a Firebase-backed session repository through Riverpod.
Auth emits the UID, then the session repository uses FirestoreUserRepository
to read or create the owner's minimum Community profile through DatabaseHelper. The create is idempotent
and preserves existing records. GoRouter waits for the resulting
session before opening a protected route and resumes a local return
destination after sign-in. Sign-out and UID replacement discard the
prior account's views and in-memory state. Firebase handles password
verification, email verification and password reset. P3-02 owns private
profile editing and deletion policy. The Web bootstrap binds the Auth emulator
before the Firebase SDK restores a persisted user, then verifies the
connected endpoint before exposing the clients.

B3-02 reads and edits the Firebase UID's private profile through
`UserRepository` and DatabaseHelper. Owner writes confirm persistence
before the session snapshot updates. Email identity remains in Firebase
Auth. Account settings verify the current password before sending a
reset link to the account email. OPEN-011 and a trusted lifecycle
operation gate live account deletion.

GoRouter uses separate Community and Education shells with shared
account navigation. Flutter restores owner-writable workspace and
context preferences only after checking eligibility. The current
Firebase ID token supplies independent `studentEligible` and
`educatorVerified` booleans for Education shell entry. The app refreshes
them on session entry, app resume and every 30 seconds. Missing or
unavailable claims keep Education closed. Revocation returns the user
to Community and UID replacement clears the previous account's state.
This describes the original B3-02 shell. In the B6-01 isolated suite,
DatabaseHelper watches a private, server-confirmed Education signal.
Current student membership count enables Learning. Teaching requires
a protected educator flag and the verified claim. Riverpod scopes pages
to the session, role, class and cursor and invalidates them on signal
changes. A preference update for the same UID keeps the subscription
alive. A new UID gets a new scope. Cached or pending signals confer no access.

The typed EducationRepository uses TrustedCallable for authorized reads
and transactions. GoRouter guards `/education/student/classes/:id` and
`/education/educator/classes/:id` independently. Every detail request
validates class membership. Management requires current Auth verification,
a protected grant, active educator membership and ownership. OPEN-007
still gates real verification. See the [data model](04_DATABASE_DESIGN.md#b6-01-isolated-education).

Implemented routes include `/auth/login`, `/auth/register`, `/workspaces`, `/workspaces/education-access`, `/community/home`, `/community/explore`, `/community/projects`, `/education/student/home`, `/education/educator/home` and `/profile/account`. Full settings remain a later route contract. Community tabs: Home, Explore, Projects, Profile. Student: Home, Classes, Tasks, Profile. Educator: Home, Classes, Analytics, Profile. Keep shared account screens and gallery reusable. Persist the last authorized workspace as a preference, never as proof of authorization. Revalidate access on session restoration, deep links and membership changes. Under OPEN-006, Community and Education are the two primary workspaces. Education provides Learning for students and Teaching for educators. A dual-role user can switch contexts in one account. Class-scoped permissions apply regardless of navigation state.

## 6. Data architecture and consistency

Firestore is the approved system of record. Start with related `users/{uid}` and `projects/{projectId}` linked by `ownerUid`. Use bounded documents, stable identifiers and appropriate subcollections for growing records. Validate physical paths and indexes against actual queries and finalize pending retention policy separately. Logical domains include users, educator requests, projects, project steps, progress logs, publications, categories, bookmarks, comments, likes, follows, reports, classes, class members, assignments, submissions, assessments, resources, attendance sessions/records, discussions, quizzes/attempts, activity logs, engagement features/predictions, model versions and notifications.

Use UID and stable document IDs for relationships; distinguish private project records from public publication snapshots. Submission snapshots and revision history preserve assessed versions. Educational approval must bind to the exact eligible version, and publication requires student consent. Remakes retain source publication and creator attribution. Academic grades and class membership must never leak through public projections. Keep bounded fields embedded only when appropriate; use subcollections or separate collections for growing records. Firestore has no relational joins; design queries and indexes around actual screen access patterns. Security rules are not filters: queries must satisfy access constraints.

Use server timestamps for authoritative events, transactions for conditional multi-document invariants, batches for atomic related writes where no conditional reads are needed, and idempotency keys for retryable privileged commands. Firestore and Storage do not share atomic transactions: stage uploads, validate references, commit metadata and clean orphaned files through a retryable process. Avoid unbounded arrays and document-wide counters under high contention. Define deletion, archive and cascade behavior in the database specification; deleting a parent document does not automatically delete its subcollections.

### Phase 4 development and publication gates

The owner approved independent B4-03 development while P3-02 awaits
OPEN-011 and trusted account cleanup. The owner later accepted the
local corrective batch and conditionally closed Phase 4 for sequencing.
The scoped B5-01 exception permits independent local development after
owner review. Full Phase 3, Phase 4 and V0.1 acceptance, including the
outstanding manual checks, remain separate.

TD-001 adds an emulator-only callable for the versioned private project
structure. Larger saves promote legacy records atomically to ordered
stable-ID child rows. The parent retains a revision and a compact progress
summary. The callable resolves the verified Firebase UID, checks the
parent revision and protected relationships, and computes checklist
progress from authoritative rows in the transaction. Legacy readers in
the current app still support embedded projects. Client writes remain
closed for versioned rows and progress fields.

P5-03 must read the authoritative project revision and checklist in
either schema when building a sanitized, versioned public snapshot.
Pin the selected media references and object generations and verify
them before a trusted command makes the snapshot visible. Cover and
final-result objects need publication-scoped access and retention.
Keep the public projection independent of private project fields and
private Storage paths. Stable publication and creator IDs support later
remakes, attribution and social records. Keep Education publication
behind the relevant Phase 6 access and approval services.
[Publication readiness and activation gates](B5-01_READINESS.md)

### B5-01 local implementation

The Community feature uses GoRouter's authenticated shell and a separate
publication detail route. Riverpod watches the database account scope
and session. It disposes query, tutorial and image providers when no
longer watched. Tabs are keyed to the account. FirestorePublications
uses DatabaseHelper for bounded, server-confirmed heads and the shared
TrustedCallable transport for protected details, images and lifecycle
operations. The helper retains native cursor precision and orders ties
by ID. Private summaries and the prototype catalog have separate sources.

The emulator callable joins protected links to the source and validates
both legacy and versioned structures. It rebuilds the projection after
staging and rechecks auth scope, revisions, eligibility and photo pins.
A single transaction binds immutable chunks, manifest, discoverable
head, link and receipt. Image and tutorial reads check the active version
again before returning. Storage Rules are unchanged. The trust boundary,
failure handling and implementation limits are documented in the
[database contract](04_DATABASE_DESIGN.md#44-local-publication-contract)
and [approved local policy](B5-01_POLICY.md).

Ordinary authoring requires a separate opt-in build, fixed demo emulator
configuration and an administrator-created marker in the disposable
suite. A fixture grant cannot confer ordinary upload authority. Selection
uses a protected callable ticket with a recoverable private JPEG. Signing
out releases Riverpod data and presentation-scoped image cache entries.
The helper watches an exact active head with a one-document query while
visible. Revocation hides obsolete content and invalidates detail and
discovery. The server rechecks active version after reading pinned bytes.
The isolated operator worker has no callable binding. See
[lifecycle evidence](B5-01_LIFECYCLE.md).

### B5-02 private copies and saved projects

The authenticated Community client uses Riverpod, typed repositories
and account-scoped DatabaseHelper reads. The existing local
`communityPublication` callable accepts only the approved operation
fields. A remake transaction validates the caller and the active
version, reads verified snapshot chunks and initializes versioned
private project children. Subsequent edits use the existing trusted
project service. Clients cannot set or change lineage.

Saved projects use owner-qualified keys and cursors. Active publication
monitoring and authorized thumbnail delivery apply to each visible page.
A revoked item retains only a removable personal reference. Library
commands derive the owner from Auth, serialize writes in Firestore and
refresh affected providers. The standalone demo has no library route or
remake and save actions for published tutorials.

### B5-03 interactions and review

Account-scoped Riverpod providers use SocialRepository. DatabaseHelper
builds creator-filtered portfolio queries and watches a version-specific
counter document. The local communityPublication callable handles
private reactions, comment projections, recipient events and reports.
The member's UID comes from Auth. The publication link resolves its owner
server-side. No profile, private project or Education record backs the
public portfolio. Comments expose display name and author controls only
where appropriate. The service rechecks active membership and version
on requests. The UI watches active versions to withdraw archived material.

Explicit synthetic reviewer grants are protected records. Queue access,
history and decisions all require the grant. A reviewer cannot decide a
report involving their own content or complaint. See the
[local data contract](04_DATABASE_DESIGN.md#46-b5-03-local-interactions).
Production grants, appeals and retention remain gated.

## 7. Principal data flows

### 7.1 Authentication and activation (ACC-01--08)

1.  Firebase Auth establishes identity; initialize or recover the profile idempotently.
2.  Load authorized capabilities and memberships; route to Community by default or restore an authorized context.
3.  An authenticated, rate-limited trusted command redeems a revocable multiple-use Class Join Code (configurable expiry and usage cap) or a revocable single-use Individual Invitation (seven-day default). Validate membership eligibility, class status and token server-side, and atomically prevent duplicate enrollment, consume a use and record audit evidence without storing raw credentials in logs.
4.  Educator verification approval is performed by an authorized reviewer; clients cannot grant their own privileges.
5.  Sign-out clears sensitive in-memory state; account deletion follows the defined retention and cleanup workflow.

### 7.2 Project CRUD and publication (PRJ-01--10, COM-05, COM-10)

1.  Validate input; create a private project owned by the authenticated UID through repository and database agent.
2.  Query owner-scoped projects; render real database state and support explicit refresh.
3.  Save bounded materials, tools and ordered steps through ProjectRepository and DatabaseHelper. Progress notes and image references use separate revisioned child records, while Storage holds the bytes. An irreversible parent marker protects documented projects from standalone deletion. Each checklist toggle advances the private revision. Firestore Rules compute required progress from ordered step identities and validate status-only completion and reopening. Publication snapshots remain independently protected.
4.  Allow Rules-guarded deletion only for eligible standalone private drafts. Route managed, referenced or published project deletion through trusted operations and apply retention, attribution and media cleanup rules.
5.  A privileged publish command verifies ownership, completion, required fields, remake attribution and educational approval/consent when applicable for the same eligible submission version and project revision. Stage publication media first, then atomically commit sanitized version and visibility metadata after rechecking the project and media references. Recover interrupted media operations independently of the Firestore transaction.
6.  Gallery reads published projections only, using the read contract defined in P5-03 before P5-01 integration. Editing a private draft does not mutate the existing publication.

### 7.3 Education workflow (EDU-01--13)

**B6-02 local implementation.** Each class route adds
`/assignments` and `/assignments/:aid`. GoRouter guards the context.
Riverpod keys records by role, class, assignment, learner and cursor.
The DatabaseHelper signal invalidates scoped views on membership changes.
Other accounts' edits are rechecked on read, refresh and mutation.
EducationRepository uses the local trusted callable. It checks the
profile, protected grant and canonical class membership. Only the
verified owner may manage the class queue. The student target is always
the caller. Educator history uses an opaque roster ID within the assignment.
The editor stays owner-only. See [transactions](04_DATABASE_DESIGN.md#b6-02-assignments-and-submissions).

**B6-04 local implementation.** Guarded GoRouter activity pages reuse
the account-scoped Education repository, Riverpod access invalidation,
DatabaseHelper monitor and loopback-only callable. The server resolves
the class, live educator authority, membership and version. It writes
bounded lesson text and metadata together, controls session corrections,
moderates authors and scores attempts using isolated keys. Operational
data stays separate from the [eight synthetic events](P6-09_EVENT_CONTRACT.md).
Personal counts are computed for the caller without client log access.
The optional login observation runs only on the reserved emulator profile.
Failure to record it cannot prevent sign-in.

**B6-03 local implementation.** The same guarded routes and typed
repository expose released results on each saved version. The Education
callable derives the submitter from the authenticated account or the
educator’s scoped queue. It commits a grade or revision request and
signals both accounts. Separate decisions bind approval and consent to
the version, project revision and digest. The ordinary synthetic
publication command rechecks grants, roles, project bytes and decisions
before preview, staging and final commit. Decision changes invalidate
old previews. Public cards, chunks and photos keep the P5-03 allowlist.
Only protected audit records link publication to an academic decision.

Educator creates class and assignment; student joins and links a private project to the assignment. Submission command validates membership and assignment context, then creates an immutable version. Educator reviews the authorized submission and records assessment or revision request. Resubmission creates a new version. Publication approval is distinct from grading and requires student consent. Attendance, resources, discussion and quiz operations are class-scoped. Define the versioned activity event contract before the first emitting feature and add synthetic-data instrumentation with each relevant feature. Real student activity collection remains gated by OPEN-011.

### 7.4 Local notifications and settings (SUP-01–02)

[B8-01](evidence/b8-01/README.md) keeps the existing Community route
and adds signed-in settings. The shared inbox selects Community, Learning
or Teaching. A group in a URL selects a view only. Riverpod watches
workspace access and account scope. The social repository uses the
Community callable for preferences and existing social notices. The
Education repository uses the Education callable for class notices.
Both use the existing isolated transport. Neither issues client queries.

[Server helpers](../functions/notifications.js) check recipient preferences
inside the source transaction. The server derives the recipient. Recheck
role, active membership, source and owner before returning class links
or marking them read. Assignment screens authorize their own reads.
Use generic review copy and no push transport. All earlier service,
privacy and operational ML gates remain.

## 8. ML integration and inference contract

**B7-01 local boundary.** A [test-only reader](../tool/feature_probe.mjs)
verifies the synthetic caller, then rechecks the account, grant, class and
membership in a read transaction. It passes separate bounded projections
to [offline Python aggregation](../ml/features.py) in memory. Outputs
contain windowed counts and coverage. The [compatibility assessment](evidence/b7-01/README.md)
blocks operational use. No new Flutter route, backend API, feature write,
model execution, client permission or prediction path has been activated.

**B7-02 local boundary.** The [trusted library](../functions/engagement.js)
runs only with the isolated synthetic suite. It verifies the educator,
resolves an active roster member and runs the existing Python aggregation
on a bounded class snapshot. A single loopback [FastAPI worker](../ml/service.py)
checks the [v1 contract](P7-03_SERVICE_CONTRACT.md) using a fresh service
key and authenticated requests and responses. It has no model loader,
Firebase credentials or prediction branch. A separate transaction checks
authority and snapshot consistency before writing an unavailable outcome.
History rechecks authority per page. No deployed service.

**B7-03 local boundary.** The guarded Teaching route uses an account-scoped
Riverpod provider, Education repository and two read-only operations of the
existing Education callable. The [analytics adapter](../functions/analytics.js)
accepts a class ID or that class, a roster reference and a history cursor.
It verifies current credentials and protected grants using the B7-02
authorization library. The class snapshot batches the existing Python
aggregation. A learner read also runs a signed availability check and
reauthorizes before returning private history. A service failure leaves
observations distinct from compatibility. A denied request returns no
learner data. No prediction, grade, alert or history write occurs on read.
The [readiness record](B7-03_READINESS.md) limits the path to the synthetic
emulators. The diagram below remains the proposed operational architecture.

The existing Moodle-derived model is a candidate, not a validated Upcycle classifier. Login, class views, attendance, downloads, submissions, forum participation and quiz activity are candidate signals. Upcycling-specific events are descriptive until separately validated. Class-level aggregation cannot be assumed equivalent to the original course-normalized training features. Constructed engagement labels do not independently validate real engagement.

``` mermaid
flowchart LR
  E[Authorized learning events] --> L[Activity log]
  L --> G[Versioned feature aggregation]
  G --> V{Compatible and sufficient?}
  V -->|No| I[Insufficient / incompatible data]
  V -->|Yes| M[Validated model inference]
  M --> R[Versioned prediction record]
  I --> D[Educator analytics]
  R --> D
```

Proposed integration: trusted backend aggregates authorized events and calls a private FastAPI endpoint using service identity. Python validates schema and applies the exact trained preprocessing pipeline. The backend validates the response and persists results; the client cannot write prediction records. For expensive jobs use asynchronous execution with idempotent job identifiers; avoid blocking interactive screens. The trigger cadence, hosting and observation windows remain open.

Illustrative internal endpoint: `POST /v1/engagement/predict`. Request envelope: `requestId`, pseudonymous `subjectRef`, `scopeRef`, `windowStart`, `windowEnd`, `featureSchemaVersion`, `modelVersion`, and `features`. Response envelope: `requestId`, `status` (`predicted`, `insufficient_data`, `incompatible_data`), `label` (Low/Medium/High only when predicted), `modelVersion`, `featureSchemaVersion`, `predictedAt`, and optional reason code. Do not expose raw probabilities as calibrated confidence without validation. Exact feature names, types, normalization, minimum coverage and missing-value policy require OPEN-012 resolution. Reject invalid requests; never substitute zeros for unknown values without a validated policy. Transport failures are errors, not engagement labels.

Before operational activation: verify feature equivalence, train/test separation, preprocessing provenance, model artifact integrity, evaluation on relevant data, coverage and limitations. Keep predictions disabled until the validation gate is met. Show observed activity and clearly marked demo data separately. Only authorized educators see classifications for their classes; students see their own activity and feedback without labels. No automatic grading or punitive decisions (ML-01--11, NFR-10).

## 9. Security and privacy architecture

  ---------------------------------------------------------------------------------------------------------------------------------------------------------
  Resource                     Read                                                    Write / privileged action
  ---------------------------- ------------------------------------------------------- --------------------------------------------------------------------
  Private profile              Owner; authorized operational access                    Owner edits allowlisted fields; server controls privileges

  Private project              Owner; authorized educational access where applicable   Owner edits permitted fields; server enforces lifecycle invariants

  Publication                  Authenticated community users                           Validated publish/archive command

  Class and learning records   Authorized class members, scoped by role                Authorized educator or permitted student operation

  Submission and grade         Student owner and authorized educator                   Versioned submission command; educator assessment

  Engagement classification    Authorized educator and necessary backend               Trusted backend only

  Activity events              Restricted backend; authorized derived views            Validated instrumentation; server-generated events where possible

  Verification requests        Applicant and authorized reviewer, scoped fields        Applicant submission; reviewer decision
  ---------------------------------------------------------------------------------------------------------------------------------------------------------

Default-deny Firestore and Storage rules. Validate ownership, immutable fields, allowed state transitions, membership and field types; do not trust client role flags. Separate sensitive fields into restricted documents because Firestore reads return whole documents. Validate Firebase ID tokens on privileged calls, verify authorization independently, apply rate limits and abuse controls, and consider App Check as defense in depth, not a replacement for identity. Restrict service accounts by least privilege and store secrets in managed secret configuration. Validate upload size, type and path; avoid public URLs for private files. Use TLS and avoid logging tokens, raw student records or sensitive payloads.

Define privacy notice, applicable consent, retention and account deletion policy before collecting operational learning data (OPEN-011). Clear or isolate cached sensitive data when switching accounts; cached reads are not proof of current authorization. Test revoked membership and cross-account access. Restrict push notification payloads to non-sensitive content; fetch details after authorization.

The P2-05 emulator rules cover UID-scoped private profiles and owner
projects. Route guards control navigation, the Riverpod account scope
invalidates private client state, and repository filters shape queries.
Firestore Rules authorize the resulting requests. Future trusted commands
must authorize each action independently.

Future class access requires current membership and the appropriate role
in that class. Educator capability requires trusted verification. Trusted
publication commands write sanitized snapshots for an eligible revision.
Academic records remain limited to the student and authorized educators
according to release policy. Predictions require trusted writes and
class-scoped educator reads. These paths remain denied in the initial
client rules.

## 10. Reliability, performance and operations

Distinguish cached/offline, pending-write and server-confirmed states. Do not report a queued write as confirmed persistence. Privileged commands require connectivity and safe retry semantics. Handle permission denied, invalid input, network failure, conflict and service unavailability with actionable UI. Paginate galleries, class lists and logs using stable ordering and cursors. Define composite indexes from actual queries. Firestore is not a full-text search engine; begin with supported structured filters and evaluate dedicated search only if needed. Compress images, use thumbnails and avoid excessive listeners. Establish measurable performance targets after audit.

Use separate development/test and production environments. The default environment uses `demo-upcycle` Auth, Firestore and Storage emulators on loopback. The bootstrap configures each supported SDK before repository operations. On Web, private media bytes use an authenticated Storage SDK request rather than FlutterFire's tokenized URL read. Explicit prototype mode uses in-memory fixture flows. P2-05 enables the initial private profile and project operations in the emulator. Hosted development still requires approval. Seed sample projects through the P4-06 repeatable migration with deterministic identifiers and clearly identified demo ownership. Keep production data out of logs and fixtures. Track error rates, failed jobs, read/write usage, storage and inference latency. Document backup/export and restore, rollback and operational ownership before deployment. Model artifacts and feature schema versions must be reproducible and rollback-compatible.

## 11. Testing and delivery gates

  ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
  Milestone                           Architecture acceptance gate
  ----------------------------------- ----------------------------------------------------------------------------------------------------------------------------------------------------------------------
  V0.1                                Audited baseline, shared theme/routing, Firebase identity, related Users/Projects data, real CRUD, persistence, FutureBuilder evidence, denied cross-user operations

  V0.2                                Public/private separation, completed-only publication, attribution, gallery queries and moderation boundaries

  V0.3                                Class isolation, membership, versioned submissions, assessment, approval/consent and event instrumentation

  V0.4                                Validated feature/model contract, authenticated inference, insufficient-data handling and educator-only classification

  V1.0                                Supporting features, regression/security tests, deployment and operational documentation
  ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

Unit-test serialization, progress rules and feature mapping; widget-test loading/error/empty/data states and navigation; integration-test CRUD, restart persistence, membership and publication; emulator-test allowed and denied operations for owners, unrelated users, students and educators; API-test schema validation, service authentication, idempotency and failure handling. Run `flutter analyze` and relevant tests for every feature. Record actual commands and results; do not claim unrun tests passed. Collect security, privacy, accessibility and reliability evidence during each feature. Define the P5-03 publication snapshot read contract before P5-01 gallery integration and the P6-09 activity event contract before the first Education emitter. The early P4-07 Practical 2 checkpoint leaves the full V0.1 gate and P4-07 acceptance in force.

A physical Android device remains the primary native target. Startup
and authentication diagnostics passed and the owner reported 12 manual
passes. Corrective APK runtime and the outstanding manual checks remain
unverified. [Phase 4 evidence](PHASE_4_CORRECTIVE_EVIDENCE.md)

## 12. Traceability and open decisions

  -----------------------------------------------------------------------------------------
  Architecture area                   PRD / decision references
  ----------------------------------- -----------------------------------------------------
  Identity and routing                ACC-01--08; DEC-002--003; OPEN-001, 006--008

  Data and project lifecycle          PRJ-01--10, COM-01--10; DEC-004--005; OPEN-002, 009

  Education                           EDU-01--13; DEC-006; OPEN-008, 010

  ML                                  ML-01--11; DEC-007, 010; OPEN-012

  Design and modularity               NFR-05--09; DEC-008--009; OPEN-004--005

  Security and operations             NFR-01--04, 10; SUP-01--04; OPEN-003, 007, 011

  Delivery                            DEC-011; OPEN-013--015
  -----------------------------------------------------------------------------------------

Open gates include deferred Firebase configuration, reviewer and privacy policies, bounded assessment details, ML compatibility and validation, and external assessment logistics. Approved architectural choices and implementation gates are tracked separately in the Decision Log. Physical adapters, route names and endpoint details may be refined within the approved direction.

## 13. Document governance

This is a design baseline, not an implementation report. Update it after the source audit and whenever an approved architecture change affects interfaces, security or deployment. Keep the PRD, Decision Log, database design, roadmap and testing guidelines consistent. No source code, Firebase resources or deployment have been modified by preparing this document.
