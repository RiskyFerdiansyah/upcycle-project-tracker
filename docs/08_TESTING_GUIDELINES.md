# Upcycle Project Tracker & Education

## Testing & Acceptance Guidelines

**Version:** 1.0 \| **Status:** Phase 1 evidence and test gates updated 2026-12-13 \| **Language:** English

**References:** PRD (01), System Architecture (02), UI/UX Guidelines
(03), Database Design (04), Roadmap (05), Task Tracker (06), Decision
Log (07); PMD Lab Practical 2 Instructions and Rubric.

## 1. Purpose and verification policy

Testing is part of each feature, not a final-phase substitute for
verification. Preserve existing working behavior. A task is Verified
only when its relevant acceptance conditions have actual evidence and
owner approval. A passing analyzer or mocked widget test alone does not
prove backend functionality. Record failures, skipped tests and
environmental limitations; never fabricate results. The test protocols below are planned. The historical P1-03 results are recorded separately in §3.

## 2. Test layers and environment

  -----------------------------------------------------------------------
  Layer                   Scope                   Evidence
  ----------------------- ----------------------- -----------------------
  Static analysis         Dart errors, warnings   Analyzer output
                          and lint regressions    

  Unit                    Serialization,          Named tests and results
                          validation, lifecycle   
                          transitions, feature    
                          extraction              

  Widget                  Forms, navigation,      Widget test results
                          accessibility and       
                          asynchronous UI states  

  Integration             Real user journeys,     Device/emulator logs
                          authentication,         and screenshots
                          persistence and media   

  Security                Firestore/Storage rules Allowed and denied
                          and trusted server      request results
                          commands                

  ML                      Preprocessing,          Reproducible evaluation
                          evaluation, API         and contract tests
                          contract and privacy    

  Manual                  Visual quality, restart Device, steps and
                          behavior and multi-user actual outcomes
                          journeys                
  -----------------------------------------------------------------------

Use synthetic accounts and isolated development or emulator environments.
OPEN-003 authorizes local Auth and Firestore emulators for P2-03.
Actual remote persistence requires a separate authorized Firestore
environment. Keep credentials and student records out of fixtures, logs
and screenshots. Record Flutter/Dart versions, platform, dependency
versions, Git commit and environment. Confirm available tools during
Phase 1. Use an isolated Riverpod provider scope and fresh fixtures for
each test, with repository and service overrides as appropriate. Repeat
focused suites in isolation and random order for shared-state regressions.

Suggested commands from repository root, subject to audit:

``` sh
flutter --version
flutter pub get
flutter analyze
flutter test
flutter test integration_test
```

Run the integration command only when the suite and supported target
exist. Use Firebase Emulator Suite for rules tests and Python test
tooling for the ML service once configured. Record the commands actually
run and review dependency changes before accepting them.

Use `flutter test test/firebase_initialization_test.dart` for injected
startup, host and port validation, and typed failures.

### Emulator identity and Chrome SDK

Run from the Flutter checkout with Node.js 24, Firebase CLI and Java 21.
The local suite reuses the P2-03 emulators and needs no npm dependencies.

```sh
firebase emulators:exec --project demo-upcycle --only auth,firestore "node --test tool/firebase_emulator_smoke.mjs"
```

The suite uses independent Auth identities and a signed-out client.
Ordinary Auth tokens exercise allowed and denied requests. The
emulator-only privileged credential seeds ineligible projects and removes
synthetic test documents during teardown.

Build the app and probe with the same emulator settings. Set `FLUTTER_ROOT`
to the installed SDK directory. Set `CHROME_EXECUTABLE` if Chrome needs
an explicit path. The harness saves captures under `.dart_tool/p205-evidence`
or the directory set by `P205_EVIDENCE`. Use a clean local emulator run.

```sh
flutter build web --no-pub --no-web-resources-cdn --no-wasm-dry-run --dart-define=UPCYCLE_FIREBASE_ENV=emulator --output=.dart_tool/p205-web-app
flutter build web --no-pub --no-web-resources-cdn --no-wasm-dry-run --dart-define=UPCYCLE_FIREBASE_ENV=emulator --output=.dart_tool/p205-web-probe --base-href=/probe/ --target=tool/database_sdk_probe.dart
firebase emulators:exec --project demo-upcycle --only auth,firestore "node tool/database_web_smoke.mjs .dart_tool/p205-web-app .dart_tool/p205-web-probe"
```

The harness drives the real Flutter app through registration, invalid
input and credentials, duplicate submissions and registrations, Auth
unavailability, email verification, password recovery, reload, logout,
direct links and a second UID. It then exercises the injected
DatabaseHelper through the eight existing Firebase SDK scenarios.
It checks loopback Auth and Firestore traffic and removes its synthetic
fixtures. Keep emulator action codes and credentials out of saved
evidence. Hosted email delivery, index provisioning and enforcement
remain separate.

### B6-04 activities, quizzes and descriptive progress

Use the [local V0.3 recipe](evidence/b6-04/README.md). T-EDU-04 covers
role isolation, roster privacy, duplicate attendance, protected keys,
draft visibility, archived and revoked access, saved answers, trusted
scoring and concurrent completion. Check download confirmation separately
from preview and verify that no reply, correction, refresh or incomplete
attempt creates an extra event. Check malformed records, expired receipts,
missing coverage, the 200-row boundary, cross-class totals and direct
Rules denial. Use fresh sessions for saved answers and educator review.
Keep synthetic evidence separate from production and native validation.

### B6-03 assessment and educational publication

Use the [synthetic recipe](evidence/b6-03/README.md). Exercise concurrent
return and grading, peer and cross-class denial, removed access, a
second submission, protected history and stale approvals. Confirm that
withdrawal fences a prepared preview, archives an active copy and keeps
grades private. Check a missing or mismatched revision request at preview
and confirmation. Race withdrawal against revocation and require one
archive and one audit entry. Repeat approval and consent in separate
Chrome sessions. These checks cover the remaining T-EDU-02 workflow
and T-EDU-03 within synthetic local scope.

### B6-02 assignments and submissions

Follow the [isolated recipe](evidence/b6-02/README.md). Exercise variants,
draft isolation, competing edits, project reservation, deletion and
publication guards, deadline checks, exact preview, duplicate confirmation,
revocation, immutable history, educator revision, corruption detection and
one v1 synthetic event per version. B6-03 now supplies the authorized
educator return for this regression. Keep native verification separate.

### B6-01 synthetic classes

Use [the B6-01 recipe](evidence/b6-01/README.md) with PowerShell 7 and
the reserved loopback emulators. Test v1 occurrence shape and stable keys
before enrollment. Verify both modes under contention, invalid input,
rate limits, expiry, revocation, replay and removal. Check the educator
claim and grant separately, UID changes, direct Rules denial, owner
isolation, dual-role routes, immutable archive and stale revisions.
Do not capture credentials or learner references. Keep all operational
fixtures separate from activity data. No public demo deployment.

### B5-03 Community interactions

Run the [isolated suites and Chrome journey](evidence/b5-03/README.md).
Keep the fixture suites before the ordinary lifecycle suite, which
enables a distinct synthetic publication mode. Check concurrent retries,
author-only changes, scoped notifications, archive isolation, creator
filters, explicit reviewer grants, revocation, self-review denial,
changed targets, competing decisions and audit integrity. Exercise the
standalone demo mode separately. Never grant reviewer rights through
profile fields, educator verification or a client toggle.

### B5-02 remakes and saved projects

Use the [local recipe and captures](evidence/b5-02/README.md) for
`-Suite b502` and `-Suite b502chrome`. Verify parallel recreation,
version and creator integrity after edits and archive, independent
progress, cross-account denial, duplicate memberships, stale commands,
full-group deletion and per-owner cursors. Restart Chrome before checking
collection persistence. After revocation, check that the member can
remove the reference while the prior tutorial and photo stay hidden.
Keep the demo-mode regression separate and preserve the public deployment.

Pass `--private-crud` to `tool/database_web_smoke.mjs` for B4-01. The
harness verifies the real project routes, pauses only local Firestore
traffic to capture Loading and Retry, and makes an authorized edit from
a second client to check conflict recovery. Fresh Chrome processes with
separate profiles read the saved edit and confirmed deletion while the
same demo emulator stays online. See the [checkpoint commands and
artifacts](B4-01_PRACTICAL_2_CHECKPOINT.md).

### B3-02 profile and workspace runtime

Pass `--private-crud --workspace` to the Chrome harness with the B3-02
app and SDK probe builds. This keeps the eight identity and eight SDK
scenarios and reruns the B4-01 application CRUD journey. The workspace
journey confirms a profile edit in a fresh session, signed-in recovery
reauthentication, protected account settings, and independent Learning
and Teaching eligibility, dual-role switching, preference restoration,
live revocation and UID replacement.

The harness assigns synthetic workspace claims through the Auth
emulator's fixture administration endpoint. It verifies that an
ordinary account cannot self-assign them, and that valid workspace
claims still grant no access to class documents. The test exercises
the shell contract. Operational review, enrollment and class
authorization retain their own acceptance tests.

### Structured project and checklist verification

Run the existing Rules suite with its B4-02 cases. It checks bounded
structure, stable order, optional steps, forged progress counters, empty
and incomplete completion denial, the status-only transition, revision
conflicts, protected fields, and snapshot isolation. Pass
`--project-progress` to the Chrome harness for the real application
editor and lifecycle, including a fresh browser profile against the
running Firestore emulator. Rerun `--private-crud` and `--workspace`
for the affected baselines.

### B4-03 local media and manual acceptance

Use `--only auth,firestore,storage` for the B4-03 emulator run.
With Storage running, the Rules suite also checks private uploads,
cross-owner denial, ticket attachment, detachment and byte cleanup.
The browser's `--documentation` scenario exercises the actual picker
and authenticated reads after restart. The [manual Chrome and physical
Android guide](B4-03_MANUAL_TESTING.md) is a separate product-owner gate.

For TD-001, include the Functions emulator and run
`node --test tool/versioned_project_emulator_smoke.mjs` with the local
emulator hosts set. The suite tests promotion, protected fields, direct
client denial, checklist authority, conflicting revisions, child retention
and eligible deletion. Add `--versioned-structure` to the Chrome harness
and set `UPCYCLE_FUNCTIONS_EMULATOR_HOST` for the real large-editor flow.
Use isolated ports when the owner suite is running. Keep [native Android
cover checks](evidence/p38/README.md) separate from automated Storage
evidence. Exercise cancel, select, preview, save, list, details and cold
restart. Check that retry after a partial save keeps the same draft ID
and that a documented draft cannot use standalone deletion.

Use the accepted corrective results as the B5-01 readiness baseline.
Keep the owner manual and automated results separate. When P5-03
implementation is authorized, collect new evidence for actual
publish/archive authorization, legacy and versioned completion checks,
revision races, snapshot size, failed media finalization, and private
and archived asset denial. P5-01 and P5-02 add two-account discovery,
cursor pagination and query authorization coverage.
[B5-01 evidence boundaries](B5-01_READINESS.md#evidence-reused)

### B5-01 publication and discovery

Use the [ordinary-account verification recipe](B5-01_LIFECYCLE.md)
for the approved lifecycle. Separate operator, fixture and ordinary tests.
Require private upload recovery after a fresh app process, re-consent after
changes, immediate remote revocation, denial during a read, claim races,
generation mismatch quarantine, partial retry and durable idempotency.
Measure the SDK and bounded reads with the same bytes and no warning
suppression. Keep raw diagnostic logs local. Use only synthetic captures.

Use the [isolated verification recipe](B5-01_EVIDENCE.md#repeatable-checks).
Keep the fixture-only controls check separate from default-disabled
builds. Verify authenticated active heads, bounded queries and cursors,
cross-account reads, protected history, stale generations, archive and
republication, recovery and duplicate commands. Exercise both source
formats and count serialized bytes, chunks and writes independently.
Do not infer capacity from the editor bound or hosted index enforcement
from emulator behavior. Retain compact and wide captures. Owner manual
acceptance and the [activation checklist](B5-01_POLICY.md#activation-checklist)
remain separate.

## 3. Baseline and regression workflow

Phase 1 closed on 2026-12-13 with P1-01–P1-05 Verified for the audit.
P1-03 recorded zero analyzer diagnostics, 14 passed / 1 failed widget
tests in standard order, 11 passed / 4 failed in randomized order, and
an isolated gallery failure. The web and ARM64 debug builds passed. The
default Android APK build lacked cached ARMv7 and x86_64 engine artifacts.
See the Task Tracker for the preserved baseline and full audit evidence.

Use a physical Android device for primary native verification. The
historical Phase 1 audit lacked native runtime evidence. The later
[Phase 4 evidence](PHASE_4_CORRECTIVE_EVIDENCE.md) records startup and
authentication diagnostics, the owner's 12 passes, and the pending
corrective APK and manual checks. Android Emulator repairs remain
deferred. Windows desktop tooling is optional. Preserve
onboarding assets, login flow, navigation and existing project examples.
Record pre-existing failures separately. For each task, identify
affected requirements, add targeted tests, run relevant regression
tests and record security, privacy, accessibility and reliability
evidence during implementation. A baseline failure is not a
waiver for new failures.

### Batch verification

Use the original task criteria and the batch's required tests in the
[execution batch register](06_TASK_TRACKER.md#9-execution-batch-register).
At kickoff, identify affected requirements and relevant baseline findings.
Run targeted tests after meaningful changes and rerun earlier checks
affected by changes to shared contracts. At the batch boundary, run
shared regression and all applicable integration, emulator, authorization,
accessibility, reliability and milestone checks. Preserve the full
acceptance bar for each task.

Record the task ID, requirement IDs, environment, commands, outcomes and
evidence paths for each criterion. A shared result can support more than
one task when its coverage is explicit. Reuse accepted evidence when the
covered behavior and environment remain applicable. At an intermediate
stop, record the last stable checkpoint, evidence already obtained,
blocked or unrun checks, and the steps needed to resume. Keep each task's
status accurate and wait for owner acceptance before the next batch.

Record early P4-07 evidence within B4-01 against all eight rubric
criteria. The full P4-07 regression and V0.1 checks follow P4-06 within
B4-03 and still require the full Phase 2–4 gates.

## 4. Functional acceptance matrix

  -----------------------------------------------------------------------
  Test ID                 PRD / task scope        Scenario and expected
                                                  outcome
  ----------------------- ----------------------- -----------------------
  T-ACC-01                ACC-01--03 / P3-01--02  Register, sign in/out,
                                                  recover account, edit
                                                  profile; invalid inputs
                                                  fail safely; own data
                                                  persists. Account
                                                  deletion follows
                                                  approved policy.

  T-ACC-02                ACC-04--08 / P3-03--05  New user defaults to
                                                  Community; switch
                                                  authorized context
                                                  without new login;
                                                  revoked access falls
                                                  back; no self-granted
                                                  educator privilege.

  T-PRJ-01                PRJ-01--02 / P4-01--02  Create valid project;
                                                  list displays stored
                                                  record; edit persists;
                                                  delete remains
                                                  effective after
                                                  restart. Invalid form
                                                  creates no record.

  T-PRJ-02                PRJ-03--05 / P4-03--04  Materials and ordered
                                                  steps persist;
                                                  checklist progress is
                                                  consistent; incomplete
                                                  projects cannot
                                                  publish.

  T-PRJ-03                PRJ-06 / P4-05          Notes and photos
                                                  persist; failed uploads
                                                  are recoverable;
                                                  unauthorized media
                                                  access denied.

  T-PRJ-04                PRJ-02 / P4-06--07      Repeat seed migration
                                                  without duplicates;
                                                  deletion follows
                                                  approved
                                                  reference/media policy;
                                                  real data replaces mock
                                                  records.

  T-COM-01                COM / Phase 5           Gallery displays
                                                  published snapshots
                                                  only; search/filter and
                                                  pagination work;
                                                  private drafts are
                                                  excluded.

  T-COM-02                COM / Phase 5           Publish completed
                                                  project; edit private
                                                  draft without silently
                                                  altering public
                                                  snapshot; archive
                                                  removes public
                                                  visibility.

  T-COM-03                COM / Phase 5           Remake preserves
                                                  original attribution;
                                                  bookmarks, reactions,
                                                  comments and follows
                                                  obey permissions and
                                                  avoid duplicate
                                                  relationships.

  T-COM-04                COM / Phase 5           Report content;
                                                  authorized moderator
                                                  handles it; ordinary
                                                  users cannot access
                                                  moderation commands.

  T-EDU-01                EDU / Phase 6           Educator creates class;
                                                  student joins valid
                                                  invitation; invalid or
                                                  revoked invitation
                                                  fails; membership is
                                                  class-scoped.

  T-EDU-02                EDU / Phase 6           Create assignment,
                                                  track project, submit
                                                  immutable version,
                                                  request revision,
                                                  assess and return
                                                  feedback. Student
                                                  cannot change grades.

  T-EDU-03                EDU / Phase 6           Educational publication
                                                  requires educator
                                                  approval and student
                                                  consent; neither alone
                                                  suffices.

  T-EDU-04                EDU / Phase 6           Resources, attendance,
                                                  discussions and quizzes
                                                  respect membership;
                                                  duplicate attendance
                                                  and unauthorized quiz
                                                  access are rejected.

  T-SUP-01                SUP / Phase 8           Notifications reach
                                                  intended recipients
                                                  only; settings persist;
                                                  permission denial and
                                                  unavailable media are
                                                  handled.
  -----------------------------------------------------------------------

Broad scope references must be refined into exact PRD IDs at task
kickoff. Test both success and failure paths, including duplicate taps,
invalid inputs, missing records and network interruption.

## 5. Practical 2 mandatory evidence gate

Source: original PMD Lab Practical 2 Instructions and Rubric. Firestore
is the approved approach. Use all eight rubric criteria at the early
P4-07 checkpoint after P4-02. Full P4-07 regression follows P4-06 and
requires the full Phase 2–4 gates for V0.1. See the Roadmap §5 for the
approved predecessor exceptions. The following is a verification plan.

  -----------------------------------------------------------------------------
  Rubric criterion                            Weight Required evidence
  --------------------- ---------------------------- --------------------------
  Database concepts                              10% Explain storage options,
                                                     persistence and Firestore
                                                     choice.

  Schema and model                               10% At least two related
  design                                             collections (users and
                                                     projects), document
                                                     structure, field types,
                                                     reference and
                                                     toMap/fromMap round-trip.

  Database agent and                             15% Single DatabaseHelper owns
  organization                                       application queries;
                                                     inspect
                                                     screens/repositories for
                                                     direct queries; structured
                                                     Firestore filters rather
                                                     than SQL string
                                                     construction.

  CRUD implementation                            15% Separate methods and
  and persistence                                    reliable writes/read-back.

  Individual problem                             10% Actual technical
  solving                                            challenge, diagnosis, fix
                                                     and retest; each member
                                                     can explain code.

  Working CRUD                                   20% All four UI operations and
                                                     restart verification.

  Real-data interface                            15% FutureBuilder and
                                                     loading/error/empty/data
                                                     states; no hard-coded
                                                     screen data.

  Report                                          5% Schema, database agent and
                                                     four CRUD screenshots
                                                     explained.
  -----------------------------------------------------------------------------

### Manual CRUD protocol (P4-07)

1.  Sign in with a test account. Record initial project list and unique
    test project title.
2.  Create through the actual form. Confirm the item appears and a
    corresponding Firestore document exists with the correct owner.
    Capture Create evidence.
3.  Close/terminate and reopen the application, then load the list.
    Confirm the same document ID and values remain. Capture Read
    evidence; verify remote data separately so cache alone cannot
    satisfy the test.
4.  Edit title or description through the UI. Confirm the same document
    is updated, then restart and verify the change. Capture Update
    evidence.
5.  Delete an eligible standalone private draft via the UI and
    confirmation flow. Verify its server-side absence and Rules enforcement,
    then restart and confirm it remains absent. Capture Delete evidence.
    Managed, referenced or published deletions remain covered in P4-06.
6.  Exercise all four FutureBuilder states with controlled
    fixtures/failure injection and record results. Refresh the future
    after mutations; avoid repeated fetches on every rebuild.
7.  Repeat owner-scoped access checks with a second account. Do not
    expose credentials in screenshots. Include denied reads, updates and
    deletes, plus a denied attempt to create on another UID's behalf.

The instructions contain conflicting report page limits (5--15 in the
introduction, 5--10 in the report task) and rubric submission wording
(separate PDF versus rubric last in printed report). Confirm with
the lecturer under OPEN-013. Alternative demonstration targets also
require external confirmation. These logistics remain separate from the
implementation sequence. Preserve the same repository and cover-sheet link.

## 6. Security, privacy and consistency

  -----------------------------------------------------------------------
  Test ID                 Negative test           Expected result
  ----------------------- ----------------------- -----------------------
  T-SEC-01                Unauthenticated request Denied
                          to protected data       

  T-SEC-02                User B reads/writes     Denied
                          User A private project  

  T-SEC-03                Student attempts to     Denied
                          assign educator role or 
                          change assessment       

  T-SEC-04                Educator requests       Denied
                          analytics for unrelated 
                          class                   

  T-SEC-05                Client directly writes  Denied; trusted
                          prediction or           workflow required
                          publication approval    

  T-SEC-06                Unauthorized file       Denied
                          read/write or invalid   
                          upload                  

  T-SEC-07                Membership revoked      Subsequent protected
                          while session active    access denied; UI
                                                  recovers safely

  T-SEC-08                Duplicate or concurrent No duplicate or
                          publish/submit requests inconsistent records;
                                                  retry safe
  -----------------------------------------------------------------------

Test backend rules directly, not just hidden UI controls. Check
privileged service authentication and class-scoped authorization
independently because server SDKs may bypass client rules. Verify
retention/deletion and audit requirements after policies are approved.
Test offline cache behavior, pending writes, retry and failed uploads;
never present an unconfirmed server write as confirmed. Verify both class
enrollment methods, including expiry, revocation, limits, concurrent or
duplicate redemption, membership scope and authorized archival history.
Verify that ineligible project deletions and empty-checklist completion
are denied and published snapshots survive private edits or reopening.
Check educator approval and matching student consent for the same
eligible submission version. Use synthetic events and records while
OPEN-011 privacy approval remains pending.

### B8-01 local acceptance (T-SUP-01, SUP-01–02, NFR-01–04)

Use [isolated fixtures and journeys](evidence/b8-01/README.md). Test
recipient derivation, duplicate suppression, role and UID isolation,
removal, archive, revoked claims, inactive grants and direct Rules
denials. Assert exact response fields, no push, masked previews,
restored preferences and read state after fresh sign-in. Check failed
saves, cancel, concurrent edits, narrow and large text, and retry.
Verify consent withdrawal, retained submissions and deletion denials.
Do not exercise real accounts, device delivery or a production purge.

### B8-02 local review (NFR-04–08, SUP-03)

Use the [B8-02 checks and screenshots](evidence/b8-02/README.md).
Verify the local font and license, four labelled destinations, keyboard
activation, visible focus, heading order and card reflow at 200% text.
Measure local startup, list display, scrolling and tutorial navigation.
Test a transient next-page failure, repeated row, denied cursor, photo
retry, private image decode bounds and cached data without confirmation.
Repeat the separate demo and authorized Education journeys. Keep local
Chrome device emulation distinct from physical Android acceptance.
For the signed-in compact editor, use a bundled synthetic cover. Confirm
preview, save, the My Projects thumbnail and an edit. Sign in again in a
fresh browser profile. Check the saved description, new authenticated
Storage request and continued absence of standalone deletion.

### B9-01 integrated local regression and review

Use the [verification matrix](evidence/b9-01/README.md) and [command record](evidence/b9-01/checks.txt).
Start with P9-01. Run the complete Flutter suite in standard and seeded
order, demo-specific tests, Python contract tests, and the isolated
`backend`, `b703` and `b901` groups. These three groups partition the backend
cases. Require clean process exits and zero skipped or cancelled cases.
Verify direct Rules denial and class service denial independently. Compare
the event log before and after denied operations, including any valid events
from earlier tests. Keep fixtures separate from the owner's emulators.

Use `b901chrome` for the private application and SDK probe compiled against
29099/28080/29199/25001. Enter via the account route in a fresh browser for
the interrupted first read because Home preloads private projects. Exercise
legacy and versioned editing, media replacement, fresh sessions, account
isolation and the workspace shell. This port set does not activate the
class service. For physical Android use a separate test package with USB
loopback. Record build, picker, app restart and owner input separately.
Keep all gallery content, credentials and unrelated device details private.

After regression, review P9-02 on the isolated class and publication ports
39099/38080/39199/35001. The `-B901Web` switch runs selected existing Chrome
journeys against one current build, preserving each suite's own fixtures
and role checks. Use separate emulator sessions and temporary directories.
Check same-version approval and consent, withdrawal, cross-class denial,
live revocation, observation coverage and no classification. Keep the
offline demo in a separate package and verify its request allowlist.
Do not credit hosted behavior, screen-reader sign-off or prediction
validity from these checks.

## 7. UI/UX and non-functional verification

Use the unified palette and shared components from 03. Test supported
compact and larger layouts, portrait/landscape where supported, keyboard
visibility, safe areas, long titles, empty lists and scaled text. Check
contrast, meaningful semantics, focus order and touch targets. Verify
bottom navigation and back behavior in each context; preserve onboarding
image aspect ratio. Record device sizes and text scale. Measure
startup/list load and scrolling with representative data; numerical
performance budgets remain open until baseline audit. Validate
pagination, error messages and accessibility without relying on color
alone.

## 8. Machine learning validation (Phase 7)

For B7-01 use the [local recipe and results](evidence/b7-01/README.md).
Check account and class isolation, revocation, native v1 event identifiers,
the 200/201 limit before window filtering, missing markers, zeros, late
commits and exact completion-before-attempt column order. Keep synthetic
scaler arithmetic checks separate from source semantics, training provenance
and representative evaluation. Do not run an academic training or inference
script to verify this contract.

For B7-02 run the [synthetic service and history suite](evidence/b7-02/README.md).
Test missing or stale service identity, replay, version and payload errors,
timeout, connection loss and invalid replies. Verify a retry leaves one
immutable outcome. Exercise direct Rules denial, dual roles, foreign
classes and cursors, removed members, revoked claims, changed source
coverage and reauthorization before commit. Check missingness and native
unit incompatibility separately. No test may invent a label or count a
record timestamp as a prediction. Use only the isolated loopback suite.

For B7-03 use the [local tests and Chrome workflow](evidence/b7-03/README.md).
Compare covered silence, known events, missing or damaged sources and a
failed service. Verify denominators and period labels, empty state, retry,
live revocation, cross-class denial, student direct links, narrow screens,
text scaling and preserved personal progress. Check that reading does not
create records and review guidance has no grade or intervention command.
Record [V0.4 release readiness](B7-03_READINESS.md) independently.

OPEN-012 approves the validation gate. Require compatibility, preprocessing
parity, representative evaluation and separate operational approval before
releasing engagement classification. Keep ML-11 deferred.

-   Verify activity events against the documented feature contract,
    observation window, denominators and missing-data handling. Do not
    substitute unrelated upcycling events for Moodle-derived features.
-   Split evaluation data before fitting preprocessing or deriving
    train-dependent label thresholds; prevent leakage across repeated
    users where relevant. Record dataset version, split seed,
    preprocessing, model version and metrics.
-   Compare SVM and ANN on equivalent held-out data using accuracy,
    macro F1, per-class metrics and confusion matrix. Do not assume ANN
    superiority. Constructed engagement labels measure agreement with
    the index, not independent engagement validity.
-   Validate transfer to Upcycle data before enabling operational
    predictions; insufficient or incompatible data must yield an
    explicit unavailable state, not a fabricated class.
-   Test API schema, invalid inputs, authentication, class scope,
    timeout and model unavailability. Verify stored prediction metadata
    and historical versioning.
-   Test educator-only visibility, including direct backend access.
    Student sees own activity/progress and feedback, not classification.
    No automated grading or punitive decisions.

## 9. Milestone exit gates

  -----------------------------------------------------------------------
  Milestone                           Required verification
  ----------------------------------- -----------------------------------
  V0.1                                Phase 1--4 gates, actual
                                      authentication, authorized
                                      workspace shell, persistent CRUD,
                                      Practical 2 evidence

  V0.2                                Community journeys, publishing
                                      rules, attribution, moderation and
                                      regression

  V0.3                                Multi-user class journeys,
                                      assessment, consent, class security
                                      and regression

  V0.4                                Validated feature contract and
                                      model, secure API and educator-only
                                      analytics

  V1.0                                Full regression, security,
                                      accessibility, deployment smoke
                                      tests and documentation
  -----------------------------------------------------------------------

Passing the early P4-07 Practical 2 checkpoint leaves the full P4-07
regression review and V0.1 milestone gate open. Testing occurs throughout;
Phase 9 consolidates evidence. Unresolved
critical security, data loss or core workflow failures block release.
Deferred noncritical issues require owner approval and documented
impact.

## 10. Evidence and defect templates

``` text
Test ID / Task ID / PRD ID:
Commit / environment / device:
Preconditions and test data:
Steps:
Expected result:
Actual result:
Status: Not Run | Pass | Fail | Blocked | Not Applicable
Evidence path or command output:
Defect / limitation:
Retest result:
Reviewer / approval:
```

Defect record: ID, severity (critical/high/medium/low), reproduction
steps, expected/actual behavior, affected requirements, environment, fix
reference and retest. Store sanitized evidence under a proposed
docs/evidence/ structure or approved external location; do not commit
secrets or identifiable learning data. Update 06_TASK_TRACKER.md and
CHANGELOG.md when available. Not Applicable requires rationale; skipped
or blocked tests do not count as passed.

## 11. Definition of Done and governance

Confirm functional requirements, unified UI, business logic, database
persistence, validation, asynchronous states, authorization, responsive
behavior, analyzer and relevant tests, regression protection and
documentation. Each applicable criterion needs evidence. Codex reports
changed files, commands and outcomes, unresolved issues and deviations;
owner reviews before Verified status. Changes to approved product
decisions follow 07_DECISION_LOG.md. This draft proposes test IDs,
evidence templates and severity categories; exact test paths, tools and
performance thresholds depend on audit. No source code or backend has
been modified or tested by this document.
