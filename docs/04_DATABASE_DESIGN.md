# Upcycle Project Tracker & Education --- Database Design Specification

**Version:** 1.0 \| **Date:** 2026-12-13 \| **Status:** Architecture baseline approved 2026-12-13; implementation pending

**Repository path:** `docs/04_DATABASE_DESIGN.md`

**References:** PRD v1.0, SAD v1.0, UI/UX Guidelines v1.0, Decision Log v1.0. OPEN-002, OPEN-008 and OPEN-009 establish the approved database architecture, enrollment methods and lifecycle. Detailed schema validation, Firebase configuration, privacy policy and ML operational eligibility remain gated.

## 1. Database principles

Cloud Firestore is the primary system of record; Firebase Auth owns credentials and identity, Cloud Storage owns binary media, and trusted backend commands enforce cross-document invariants. Use UID and stable document IDs rather than email addresses as references. Store no passwords in Firestore. Use server timestamps for authoritative events, explicit schema versions, bounded documents and query-oriented denormalization. Firestore references do not enforce foreign keys or cascade deletes. Security rules are not filters. Do not store public and private fields in the same publicly readable document.

## 2. Schema conventions

Types: S = string, B = boolean, I = integer, N = number, T = Firestore Timestamp, M = map, A = bounded array. IDs are strings. All mutable records include `createdAt:T`, `updatedAt:T`, `schemaVersion:I`; immutable events use `createdAt` and schemaVersion. Required fields are listed without `?`; optional fields use `?`. Server-controlled fields are never accepted blindly from clients. Paths below are proposed physical locations, not mandatory top-level collections. Validate lengths, enum values, references, numeric ranges and document size in rules and trusted commands. Store timestamps in UTC and display local time in UI. P2-04 defines shared infrastructure and typed contracts. The initial related collections are `users/{uid}` and `projects/{projectId}` linked by authenticated UID via `ownerUid`. Add bounded child documents as needed for the project slice. Other domains below are future-phase contracts; define indexes from implemented query patterns.

## 3. Account and access schema (ACC-01--08)

  -----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
  Path                               Fields beyond common metadata                                                               Access / constraints
  ---------------------------------- ------------------------------------------------------------------------------------------- ----------------------------------------------------------------------------------------------------------------
  `users/{uid}`                      displayName:S, avatarPath?:S, bio?:S, lastWorkspace:S, lastEducationContext?:S, accountStatus:S    Owner read; owner edits allowlisted profile/preferences only; server controls account status.

  `public_profiles/{uid}`            displayName:S, avatarPath?:S, bio?:S                                                        Sanitized projection; authenticated community read; trusted synchronization.

  `educator_requests/{id}`           uid:S, institution:S, evidencePaths:A, status:S, reviewerUid?:S, reviewedAt?:T, reason?:S   Applicant and authorized reviewer only; server controls decision.

  `capabilities/{uid}`               educatorVerified:B, admin:B                                                                 Trusted writes only; owner may read own capabilities. Class membership remains authoritative for class access.

  `users/{uid}/notifications/{id}`   type:S, title:S, body:S, targetRef?:S, readAt?:T                                            Recipient only; trusted creation; recipient may mark read.
  -----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

Initialize the profile idempotently after authentication. The owner's
`lastWorkspace` and optional `lastEducationContext` store navigation
preferences. The context accepts `learning` or `teaching`. Firebase
Auth claims determine eligibility. Verification status values remain
pending, approved, rejected and revoked. Reviewer authority and evidence
retention remain open under OPEN-007 and OPEN-011. Keep verification
evidence out of public profiles.

## 4. Project and community schema (PRJ-01--10, COM-01--10)

  --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
  Path                                      Fields beyond common metadata                                                                                                                                                                                                                                                                                                           Access / constraints
  ----------------------------------------- --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- ----------------------------------------------------------------------------------------------------------------------------------------------------------
  `projects/{projectId}`                    ownerUid:S, title:S, description:S, categoryId?:S, difficulty?:S, durationMinutes?:I, materials:A, tools:A, coverPath?:S, finalImagePath?:S, origin:S, sourcePublicationId?:S, sourceCreatorUid?:S, sourceAttribution?:M, classId?:S, assignmentId?:S, progressStatus:S, completedSteps:I, totalSteps:I, revision:I, publicationId?:S   Owner only; trusted commands manage derived state and references. Educational review uses submission snapshots, not unrestricted private project access.

  `projects/{id}/steps/{stepId}`            order:I, title:S, instruction:S, imagePath?:S, required:B, completed:B                                                                                                                                                                                                                                                                  Owner; mutations update parent counters and revision consistently.

  `projects/{id}/progress_logs/{logId}`     authorUid:S, note:S, mediaPaths:A, stepId?:S                                                                                                                                                                                                                                                                                            Owner; private by default.

  `publications/{publicationId}`            Sanitized current card and immutable creator reference. See §4.4 for implemented fields.   Authenticated published-only reads. Trusted writes.

  `publications/{id}/versions/{version}`    Protected immutable manifest, image pins and ordered chunks. See §4.4.   Active version access through the trusted service only.

  `categories/{id}`                         name:S, slug:S, active:B, sortOrder:I                                                                                                                                                                                                                                                                                                   Authenticated read; trusted management.

  `users/{uid}/bookmarks/{publicationId}`   publicationId:S                                                                                                                                                                                                                                                                                                                         Owner only; deterministic ID prevents duplicates.

  `users/{uid}/collections/{id}`            name:S                                                                                                                                                                                                                                                                                                                                  Owner only; membership documents in `items/{publicationId}`.

  `publications/{id}/comments/{id}`         authorUid:S, body:S, status:S                                                                                                                                                                                                                                                                                                           Published content readers; author edits allowed fields; moderation trusted.

  `publications/{id}/likes/{uid}`           userUid:S                                                                                                                                                                                                                                                                                                                               Own reaction writes; restrict reads to own reaction unless product policy approves public identities.

  `users/{uid}/follows/{creatorUid}`        creatorUid:S                                                                                                                                                                                                                                                                                                                            Owner writes; public follower counts are separate derived projections if needed.

  `reports/{id}`                            reporterUid:S, targetType:S, targetId:S, reason:S, status:S                                                                                                                                                                                                                                                                             Reporter creates; restricted moderation access; no public report details.
  --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

Material item: `{name:S, quantity:N, unit:S}`; tool item: `{name:S}`. Tutorial snapshot item: `{order:I, title:S, instruction:S, imagePath?:S}`. Drafts may omit publication-required fields. Enforce bounded list sizes; if tutorial/media growth approaches Firestore document limits, migrate to versioned subcollections before enabling large projects. Use stable step IDs, not array indexes, for progress references. Original/remake is independent of educational context. For remakes, copy safe attribution and source version reference; do not rely solely on a mutable creator name.

### 4.1 Lifecycle and consistency

Use `not_started`, `in_progress` and `completed` for progress, and `draft`, `published` and `archived` for publication. Keep progress, publication, submission and assessment independent. Derive progress from the required checklist and show 0% when it has no required steps. Explicit completion validates required evidence and every item on a valid, nonempty required checklist. Explicit reopening changes private progress and advances its revision; the published snapshot stays independent. A new snapshot requires a fresh eligible revision. Trusted publishing validates ownership, completion, public fields and attribution, and for educational publication verifies educator approval and matching student consent for the same submission version and project revision. Sanitize public media and exclude archived snapshots from ordinary discovery.

### 4.2 B4-02 private project structure

B4-02 stores bounded content in the standalone private project document.
The content fields are `materials`, `tools` and `tutorial`. Both item
arrays follow the typed shapes above. `tutorial.order` holds unique stable
step IDs in display order. `tutorial.steps` maps those IDs to a title and
instruction. `tutorial.required` and `tutorial.checked` are unique subsets of
the ordered IDs. The three sections accept up to four entries each and five entries combined
within the local Rules evaluation budget. Material quantity must be positive and
at most 1,000,000. A unit is required. Names and step titles accept 120
characters, units 32 and instructions 1,200.

The structure is additive in schema version 1. Legacy drafts without the
three content fields read with an empty checklist and need no migration.
The first structure save adds the fields. An owner edit, reorder, check
toggle, completion or reopening increments the project revision inside
the existing DatabaseHelper transaction. The proposed step subcollection
remains closed. A larger tutorial needs a separately validated structured
or trusted multi-document write.

The server counts the intersection of required IDs and checked IDs.
Optional checks persist independently. Zero checked required steps means
Not Started, including an empty checklist. One or more checked required
steps means In Progress. Explicit completion requires a previously
persisted, nonempty and fully checked required checklist. Reopening moves
Completed to In Progress and preserves every check. A checked step whose
title, instruction or required setting changes clears that check. Reordering
keeps checks attached to stable IDs.

Default-deny Rules validate the structure and changes on the parent
document. Explicit completion and reopening change only progress status
and revision metadata; content stays frozen while Completed. Eligible
standalone unstarted drafts with zero checked steps may be deleted
atomically because their structure is embedded. Managed, referenced and
published projects stay read-only in this workflow. Trusted cleanup,
protected relationships and publication snapshots retain their existing
boundaries.

### 4.3 TD-001 versioned private project structure

The current app reads the embedded B4-02 representation and versioned
structure. Larger drafts use `projects/{projectId}/project_content/{kind~id}`
for materials, tools and tutorial rows. Every row has a stable ID, kind,
position and typed fields. The parent stores `structureVersion: 2`,
`structureHasChecks`, the required checklist totals and the existing
project revision. Clients list parents through the same owner-scoped query.
The callable reads child rows at the expected parent revision. Direct child
access and direct client changes to the versioned parent structure and
progress are denied. The existing documentation-enablement write remains
revision guarded.

The first save outside the legacy envelope writes the versioned rows and
summary and removes the old embedded fields in one transaction. Existing
IDs, timestamps, ownership, ordered checks and the media paths are preserved
as applicable. Existing tutorial IDs carry forward. Legacy item positions
seed material and tool IDs. Edits preserve a check only when its step's
definition is unchanged. Newly checked steps require a separate command.
There is no bulk migration. An older binary can continue using embedded
projects. The corrected binary and callable are required to edit promoted
projects.

The 240-row limit is the enforced transaction bound for one full-editor
save across all sections. A complete replacement can touch at most 480
child records plus the parent. Sections grow independently of the old
four-per-section budget. The browser confirmed eight combined rows
across restart. Maximum-size saves and hosted limits remain unverified.
A public snapshot must set and verify its own serialized size and write budget.
The trusted operation enforces the size and derives the checklist summary
from rows. Completion requires a nonempty satisfied checklist. Reopening
retains checks. Standalone versioned deletion atomically removes only the
known structure rows, with no check marks, documentation or protected
relationships. Documented and otherwise managed deletion remains blocked.

### 4.4 Local publication contract

This implemented schema supersedes the candidate publication rows in
§4 for B5-01. The private project ID and raw UID are deliberately absent
from the readable projection. All publication writes are trusted only.

| Path | Local contract |
|---|---|
| `publications/{id}` | Active signed-in profile, get and bounded list only when `status == published`. Card holds schema, version, lifecycle revision, server publication time, synthetic marker, original origin, opaque creator ID (SHA-256 of a namespaced UID), frozen display name, title, lowercased title key, category, difficulty and step count. An archived head retains only status, version, revision and update time. |
| `publications/{id}/versions/{n}` | Immutable protected card, description, content hash, projected bytes, chunk count and private copy manifest. No direct reads. |
| `…/versions/{n}/chunks/{i}` | Up to 24 ordered, allowlisted rows per chunk and ten chunks. Material name, unit and quantity, tool name, step title, instruction and required flag. No source row IDs or checks. |
| `publication_links/{privateId}` | Protected owner, publication ID, lifecycle revision, version, source revision, state and update time. Both deletion paths check this association. |
| `publication_requests/{hash}` | UID and request ID determine a protected receipt. Signature binds the payload. A staging prefix precedes image writes. A committed result makes retries idempotent. |
| `publication_environment/local` | Protected, transient suite opt-in for ordinary synthetic accounts on exact loopback ports. |
| `publication_inputs/{privateId}` | Active owner, selection revision, pending descriptor and confirmed cover/result pins and thumbnails. Both draft deletion paths deny projects with this record. |
| `publication_inputs/{privateId}/tickets/pending` | One protected normalized JPEG up to 768 KiB. Cancel or confirm closes this private upload ticket. |
| `publication_inputs/{hash}/{slot}.jpg` | Private Storage input bound to owner, project, digest and slot. Never a progress log or publication delivery path. |
| `publication_operations/{hash}` | Durable payload signature and confirmed result, retained separately from expirable receipts. |
| `publication_references/{hash}` | Permanent per-path guard with immutable manifest path and generation. |
| `publication_requests/{hash}/cleanup_audit/{event}` | Protected claim, action, slot and timestamp. Worker considers 25 due receipts per run using state and expiry ordering. |
| `publication_fixtures/{privateId}` | Administrator-supplied synthetic UID grant in the isolated test instance. Clients have no access. |
| `projects/{id}/project_result/result` | Synthetic, administrator-provisioned result slot and separate result ticket. Cover uses the existing private slot. Neither progress log notes nor photos are read. |
| `publication_media/{id}/{n}/{receipt}/{slot}.jpg` | Storage copies for cover, thumbnail and result. Service verifies generation, digest and active version. No direct client access or download links. |

The versioned callable maintains `structureCount` alongside the progress
summary to detect missing trailing rows. Older versioned drafts remain
readable. A versioned source missing this count needs a trusted save
and completion before publication. Legacy embedded completion is checked
directly without upgrade. Unsupported relationships and shapes fail
closed. Publication and archive do not modify the private revision.

The local projection budget covers UTF-8 JSON of card content,
description and chunks up to 1,400,000 bytes. Separate checks bound
each chunk to 192 KiB and the manifest to 96 KiB before persistence.
The final transaction creates at most ten chunks and one manifest
and writes one head, link, receipt, durable operation key and three
reference guards, at most 18 writes in that transaction. This is independent
of the editor's 481-write replacement case. The size measure excludes
Firestore serialization, index overhead and image bytes. See
[measured cases](B5-01_EVIDENCE.md#capacity-and-safety).

The implemented publication indexes pair status with each subset of
category and difficulty, followed by publication time descending or
title key ascending, then ID ascending. Queries fetch 12 records,
Rules permit 1–24. Title-prefix range bounds use the next Unicode
scalar prefix. Empty searches allow newest or title order. No full-text
search or collection scan. See [query evidence](B5-01_EVIDENCE.md#discovery-and-search)
and [activation choices](B5-01_POLICY.md).

### 4.5 B5-02 local implementation

One transaction validates an active account, original synthetic head,
matching immutable version and content digest. The new project key is
`{uid}~remake-{sha256(publicationId:version)}`. Concurrent requests
converge on that key. The private project stores `origin=remake` and
a fixed `source` of publicationId, version, creatorId (public alias),
creatorName and title. The trusted service creates fresh material, tool
and step children with no checks, completion, publication, private UID
of the creator, media or notes from the source. The copy remains editable
under its owner's revision checks after archive. Publication and managed
deletion remain closed for these copies.

| Under users/{uid} | Local contract |
|---|---|
| `bookmarks/{publicationId}` | Stable publication ID, saveId, revision and up to 30 distinct collectionIds. A fresh saveId protects a later save from a stale removal. |
| `collections/{collectionId}` | Name, revision, count. Up to 30 groups with unique normalized names of 1–60 characters. |
| `collections/{collectionId}/items/{publicationId}` | Publication ID only plus common metadata, at most 200 per group. |
| `library_state/catalog` | Server-only transaction guard for concurrent naming and count changes. |

The three client-readable collections use schema 1, server timestamps
and indexes ordered by createdAt descending then document ID ascending.
Only the active owner can read. Page limits are 12 bookmarks or items
and 30 groups. All direct writes are denied. Trusted saves and additions
require the active version. Reads resolve the current authorized head,
including after republication. Removal works even after archive.
Deleting a full group needs at most 402 writes in one transaction,
including the catalog update. Unsaving removes all memberships and
adjusts group counts. [Verification](evidence/b5-02/README.md)

### 4.6 B5-03 local interactions

The following local paths refine the conceptual records in §4. Only
active, authenticated accounts can use the trusted service. The only
direct read added is an exact get of current counters. New collections
deny direct client writes. Internal identities, report details and
notification routing never enter a public card.

| Path | Server contract |
|---|---|
| `publications/{id}/activity/{version}` | Like count, visible comment count and refresh sequence. Get requires the same published head version. No list or recursive grant. |
| `…/likes/{uid}`, `…/comments/{id}`, `…/comment_keys/{digest}` | Version-scoped reactions and comments. Author-only revision checks, active text uniqueness per author, soft withdrawal and atomic count changes. |
| `community_creators/{creatorId}`, `users/{uid}/follows/{creatorId}` | Follower count and owner edge with revision. One edge per public creator alias across versions. |
| `users/{uid}/notifications/{id}` | Recipient only via callable. Resolve active version and originating event. Withdrawn activity has only an opaque ID and read state. |
| `community_commands/{digest}` | UID and request key, payload signature, minimal result and creation time. Replays cannot reapply mutations. |
| `community_reviewers/{uid}` | Explicit active synthetic-community grant, no client writes or reads. |
| `reports/{digest}`, `community_audit/{digest}` | One report per reporter, target and revision. Protected reporter and subject IDs, category, open or closed state. Immutable opening and decision entries include actor and server time. Decision includes rationale. |

Portfolios query published heads by creatorId, newest first with document
ID ascending. Following resolves one latest publication per creator on
the current page. Notifications, follows, comments and reports return at
most 12 items. The service reads one extra document to detect continuation
and uses a scoped snapshot cursor. Status and createdAt descending indexes
cover filtered pages. Cursor tombstones remain protected. A moderator
removes a comment with a conditional count decrement or replaces the
active head and link state with removed. No snapshot, private project
or historical media is deleted. Changed or withdrawn material can only
be closed as stale. No production retention or purge policy is enabled.

### B8-01 private notification records

All paths below are under `users/{uid}`. The isolated trusted callables
derive the account from authentication. Client reads, creates, updates
and deletes remain denied by default. No new index or client grant.

| Relative path | Server contract |
|---|---|
| `settings/notifications` | Schema 1, revision, updatedAt and six booleans for like, comment, follow, submission, review and showDetails. Missing settings default to enabled at revision zero. Malformed data cannot enable delivery or reveal previews. Exact fields, matching revision and existing Community request receipts protect saves. |
| `notifications/{id}` | Existing Community event. Apply recipient preferences at creation. Resolve the current publication and activity on read. Substitute generic copy server-side when showDetails is off. |
| `teaching_notifications/{id}`, `learning_notifications/{id}` | Private schema 1 binding to classId, assignmentId, studentUid and version with createdAt and optional readAt. The source transaction creates one submission or released review entry. Read at most 12 plus one sentinel, newest first, using role- and recipient-scoped snapshot cursors. Filter unavailable sources. Return only id, read, classId, assignmentId and createdAt in milliseconds. |

No messages contain grades, predictions or feedback. No device token,
new consent flag, automatic purge or retention period. Muting preserves
existing records. [Evidence](evidence/b8-01/README.md) covers denials
and protected history. OPEN-011 remains open.

## 5. Education schema (EDU-01--13)

### B6-01 isolated Education

Only the authenticated active profile can get its own
`education_access/{uid}` signal. It contains the protected synthetic
scope, activation and educator flags, private invitation reference,
learningCount and sequence. Clients cannot list or write these records.
Default deny protects all class records, role indexes, operational
audits, command receipts, counters, credentials and activity paths.
The isolated function checks current identity, profile and grant for
each call and requires both live and token educator verification for
Teaching. No client-supplied owner or role grant is accepted.

The trusted transaction maintains role pointers in
`education_access/{uid}/{student|educator}/{classId}`. Pages use 12
rows plus one lookahead, ordered by document ID or opaque memberId.
Every class read verifies the canonical member's UID, class, active
status and role and checks owner consistency. Students receive class
fields only. Members retain their join-time display name. Changes also
update the affected account signals. Classes track revision, studentCount
and hasIssued. Only a never-issued empty class may be deleted. Archive
closes activity and preserves authorized history. Removed memberships
prevent re-entry. Grant and retention policy remain open.

Codes and invitations use a public record key and a 192-bit random
secret. Only SHA-256 verifiers are stored. Invitation references resolve
to one eligible synthetic UID. Separate per-UID issue and join windows
in `education_limits` count failures too. `education_commands` prevents
duplicate create or issue requests without retaining raw credentials.
Before admitting a new member, recheck the issuing owner's active
profile, grant, class membership and live Auth approval. Refuse malformed
or incompatible grants. Recheck expiry after the issuer lookup.
Redemption atomically writes the deterministic student membership,
role pointer, seat count, credential state and minimal server-only
`education_audit` entry. The audit is separate from the
[P6-09 v1 contract](P6-09_EVENT_CONTRACT.md). Enrollment emits no learning event.

### B6-02 assignments and submissions

New collections are server-only. Default-deny Rules apply even to
the owner. Lists read 12 results and one lookahead. Assignments use
document ID order and a student visibility filter. The owner project
page precedes filtering by origin and existing links. Queue rows use
opaque member IDs and history uses descending version.

- Drafts begin at revision 1. Receipts deduplicate creates. Compare
  revisions for edits, publication, closure and linking. Published
  content stays fixed. Closed briefs remain readable.
- Assignment `work/{uid}` and reverse `education_projects/{projectId}`
  records are created atomically. Publication history excludes a project.
  Both deletion paths and Community publication check the association.
- The preview binds assignment, student, next version, project ID and
  revision to a content digest. The server regenerates the projection,
  checks deadline and prior state and creates a version with a SHA-256
  manifest and up to 12 ordered 192 KiB binary parts under
  `versions/{version}/parts/{index}`. Reads verify the digest. Include
  title, description, progress, materials, tools, steps and attribution.
  Exclude private notes, photos and profile data. The head, version,
  parts, scoped signals and synthetic event commit atomically. An
  identical retry returns the existing receipt.

### B6-04 local activities and v1 observations

Class collections follow the contracts below. Learning files use
`resources/{id}/files/lesson` for a bounded 64 KiB UTF-8 text payload and
its digest. A server transaction updates payload and metadata together.
No public URL or new Storage grant. Removal hides the resource and
denies retrieval. Lists use 12 records and a lookahead. Draft quizzes
and removed files are filtered before results leave the server.

Attendance records are keyed by student UID. The educator references
a checked roster member ID and expected record revision. Discussion
authors and the educator can hide contributions. Quiz drafts contain
1–10 ordered questions with 2–4 choices. Keep correct options under
`answer_keys`, separate from question documents. A single UID-keyed
attempt holds ordered answers, revision, timestamps and eventual score.
Only server commands can write or return scoped projections. Retain
closed and removed history subject to OPEN-011.

`learning_observations` holds private five-minute confirmation records.
Source documents, command receipts, observations and `activity_logs`
are server-only. The [v1 contract](P6-09_EVENT_CONTRACT.md) defines
stable IDs, exact transitions, exclusions and coverage. New student
memberships carry an eventCoverageV1 timestamp. Bound personal queries
by subject plus class or subject plus login type. Local indexes are
declared. Hosted provisioning is still gated.

### B6-03 assessment and sharing

Under each submission, the server creates one immutable
`assessments/{version}` with the version digest, project revision,
educator and student IDs, release time and feedback. A grade contains
ordered integer scores and totals. A revision request has no grade.
The release, submission head, access signals and protected audit
commit together. Direct client access remains denied.
Both preview and confirmation of a replacement submission require the
latest version's released revision request. Check its class, assignment,
educator, student, project, version, revision and digest in the transaction.
A status flag alone cannot authorize a new version.

`publication_approvals/{version}` repeats the binding and increments
its own revision on approval, consent, withdrawal and revocation.
All changes create separate server-only `education_audit` entries.
Withdrawal and revocation archive a matching published head and link
in the same transaction. Preserve protected history. Never project
class IDs, grades, feedback, approvals or audit metadata to Community.
These operational records generate no P6-09 events.

### Education record contracts

  ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
  Path                                                      Fields beyond common metadata                                                                                                      Access / constraints
  --------------------------------------------------------- ---------------------------------------------------------------------------------------------------------------------------------- ---------------------------------------------------------------------------------
  `classes/{classId}`                                       ownerUid:S, name:S, description:S, institution:S, coverPath?:S, academicPeriod:S, status:S                                         Active members read; authorized educator manages.

  `classes/{id}/members/{uid}`                              uid:S, classId:S, role:S, status:S, joinedAt:T                                                                                     Own membership and authorized class educators; trusted join/removal.

  `class_join_codes/{id}`                                    classId:S, tokenHash:S, expiresAt:T, status:S, maxUses:I, uses:I                                                                Server only; multiple-use Class Join Code with configurable expiry and usage cap; revocable.

  `class_invites/{id}`                                       classId:S, tokenHash:S, expiresAt:T, status:S, redeemedAt?:T, intendedRecipientRef?:S                                           Server only; Individual Invitation with seven-day default expiry, one successful redemption and revocation.

  `classes/{id}/assignments/{assignmentId}`                 classId:S, creatorUid:S, title:S, type:S, instructions:S, objectives:A, deadline:T, rubric:A, submissionRequirements:M, status:S   Authorized members read published assignments; educator manages.

  `classes/{id}/assignments/{aid}/submissions/{uid}`        studentUid:S, classId:S, assignmentId:S, projectId:S, latestVersion:I, status:S                                                    Student owner and class educator; server-controlled workflow.

  `.../submissions/{uid}/versions/{version}`                projectRevision:I, snapshot:M, submittedAt:T                                                                                       Immutable; same restricted readers.

  `.../submissions/{uid}/assessments/{id}`                  submissionVersion:I, educatorUid:S, rubricScores:A, grade?:N, feedback:S, releasedAt?:T                                            Educator writes; student reads released assessments only.

  `.../submissions/{uid}/publication_approvals/{version}`   educatorUid:S, projectRevision:I, approved:B, approvedAt:T, studentConsentAt?:T, revokedAt?:T                                      Server validates actor, version and consent; no public access.

  `classes/{id}/resources/{id}`                             title:S, description:S, storagePath?:S, externalUrl?:S, status:S                                                                   Members read published resources; educator manages.

  `classes/{id}/attendance_sessions/{id}`                   title:S, opensAt:T, closesAt:T, status:S                                                                                           Class members read; educator manages.

  `.../attendance_sessions/{id}/records/{uid}`              studentUid:S, status:S, recordedBy:S, recordedAt:T                                                                                 Student own record and educator; trusted attendance writes.

  `classes/{id}/discussions/{id}`                           authorUid:S, title:S, body:S, status:S                                                                                             Authorized members; replies in `replies/{id}` with authorUid/body/status.

  `classes/{id}/quizzes/{id}`                               title:S, instructions:S, status:S, opensAt?:T, closesAt?:T                                                                         Members read published metadata; educator manages.

  `.../quizzes/{id}/questions/{id}`                         prompt:S, options:A, order:I, points:N                                                                                             Authorized students read only during permitted access; no answer keys.

  `.../quizzes/{id}/answer_keys/{id}`                       correctAnswer:M, scoringRule:M                                                                                                     Trusted scoring and authorized educator only.

  `.../quizzes/{id}/attempts/{id}`                          studentUid:S, startedAt:T, completedAt?:T, responses:M, status:S, score?:N                                                         Own student and educator; trusted score and completion.
  ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

Ellipses denote the parent path from the preceding relevant row. Class membership is class-scoped; a user may be educator in one class and student in another. Proposed membership status: active, removed; class status: active, archived. Assignment type: original, remake, open. Submission status: submitted, under_review, revision_required, graded. Unsubmitted progress is derived from project/assignment context, not a fake submission. Keep grade, approval and publication independent. New submissions increment version atomically; earlier versions and assessments remain immutable. Educator approval binds to submission version and project revision; edits invalidate eligibility for a new publication until reviewed again. Student consent is explicit and version-specific. Class archival stops new activity and preserves authorized historical access subject to OPEN-011. Detailed grading, deadlines, revision and quiz policies remain OPEN-010.

## 6. Learning activity and ML schema (ML-01--11)

**B7-01.** [Descriptive v1](P7-01_FEATURE_CONTRACT.md) uses only the
protected synthetic activity log. Each independent query reads at most
201 documents to detect history exceeding 200 before window selection.
The class marker must span the requested interval. Missing coverage gives
nulls. Account logins have no class attribution or full coverage marker.
No feature vectors, model artifacts or classifications are persisted.

**B7-02.** The [local v1 subset](P7-03_SERVICE_CONTRACT.md#private-history)
uses `engagement_predictions/{requestId}` for immutable synthetic
unavailability records only. Each row adds `memberId` to the proposed
fields, uses a snapshot digest for `featureRef`, and has `schemaVersion`
and server `createdAt`. Both `label` and `predictedAt` are forbidden.
The backend rechecks current authority even for retries and cursors.
All direct client operations remain denied. The full prediction,
model registry and stored feature contracts below remain proposals.

**B7-03.** The [read-only projection](evidence/b7-03/README.md) adds no
collection, client grant or write. Query active student memberships in
the authorized class with a 201st-row sentinel. Match the protected
roster count and reject duplicate member references. Above 200 learners
withhold class totals. This local capacity limit is independent of the
per-learner 200-event bound. Count from each enrollment to the common
exclusive roster cutoff. Exclude unknowns from that activity's numerator
and coverage count. When nobody is covered return no total. Learner
history reuses the private index and bound cursor. Return no UIDs, raw
events, credentials, private content, grades or feature digests.

  --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------
  Path                            Fields beyond common metadata                                                                                                                                  Access / constraints
  ------------------------------- -------------------------------------------------------------------------------------------------------------------------------------------------------------- ---------------------------------------------------------------
  `activity_logs/{eventId}`       subjectUid:S, classId?:S, eventType:S, occurredAt:T, receivedAt:T, sourceRef:S, eventVersion:I, idempotencyKey:S                                               V1 requires classId except for login. No ingestion or client access in B6-01.

  `engagement_features/{id}`      subjectUid:S, scopeRef:S, windowStart:T, windowEnd:T, featureSchemaVersion:S, features:M, coverage:M, status:S                                                 Backend only; immutable versioned aggregates.

  `engagement_predictions/{id}`   subjectUid:S, classId:S, featureRef:S, windowStart:T, windowEnd:T, featureSchemaVersion:S, modelVersion:S, status:S, label?:S, predictedAt?:T, reasonCode?:S   Trusted writes; authorized educator of class only.

  `model_versions/{id}`           artifactHash:S, featureSchemaVersion:S, preprocessingVersion:S, validationStatus:S, evaluationRef:S, activatedAt?:T                                            Restricted operational access; no client activation.
  --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------

Event vocabulary proposal: login, class_view, attendance_recorded, resource_download, assignment_submitted, forum_created, quiz_attempted, quiz_completed; separate descriptive events for project creation, milestones, documentation, material preparation, completion, revisions and remakes. Define exactly what constitutes a download or view; deduplicate retries and avoid counting UI rebuilds. Prefer authoritative server events for submissions, attendance and quiz completion. Client-originated observations are lower-trust and require validation. Do not collect raw discussion content, credentials or unnecessary device identifiers in logs.

The Moodle-derived model is not yet validated for Upcycle. Feature names, course normalization, observation windows, missingness policy and minimum coverage remain OPEN-012. Do not equate class views with viewed courses or discussion replies with forum creation without validation. Do not substitute zeros for unknown values. Prediction status: predicted, insufficient_data, incompatible_data; operational failures are separate job errors. Labels Low/Medium/High only when predicted. Keep classification disabled until model validation is approved. Student-facing summaries must be separate sanitized activity projections, never reads of prediction documents. No automatic grading. Define the versioned activity event contract under P6-09 before any Education emitter and use synthetic fixtures while privacy approval is pending. OPEN-012 approves the gate; model compatibility, preprocessing parity, representative evaluation and operational release remain unresolved. ML-11 remains deferred.

## 7. Relationships and query design

``` mermaid
erDiagram
 USERS ||--o{ PROJECTS : owns
 PROJECTS ||--o{ PROJECT_STEPS : contains
 PROJECTS ||--o{ PROGRESS_LOGS : records
 PROJECTS ||--o| PUBLICATIONS : projects_to
 USERS ||--o{ CLASS_MEMBERS : joins
 CLASSES ||--o{ CLASS_MEMBERS : contains
 CLASSES ||--o{ ASSIGNMENTS : defines
 ASSIGNMENTS ||--o{ SUBMISSIONS : receives
 PROJECTS ||--o{ SUBMISSIONS : referenced_by
 SUBMISSIONS ||--o{ SUBMISSION_VERSIONS : preserves
 SUBMISSION_VERSIONS ||--o{ ASSESSMENTS : assessed_by
 CLASSES ||--o{ ENGAGEMENT_PREDICTIONS : scopes
 USERS ||--o{ ENGAGEMENT_PREDICTIONS : subject
```

Conceptual relationships only; Firestore does not enforce relational cardinalities. Use deterministic IDs for membership, bookmarks, likes and submission heads. Validate references on trusted writes.

  -------------------------------------------------------------------------------------------------------------
  Screen / query                          Candidate composite index
  --------------------------------------- ---------------------------------------------------------------------
  My Projects                             projects: ownerUid ASC, updatedAt DESC

  My Projects by status                   projects: ownerUid ASC, progressStatus ASC, updatedAt DESC

  Gallery                                 publications: status ASC, publishedAt DESC

  Gallery category                        publications: status ASC, categoryId ASC, publishedAt DESC

  Gallery difficulty                      publications: status ASC, difficulty ASC, publishedAt DESC

  Creator portfolio                       publications: creatorUid ASC, status ASC, publishedAt DESC

  My Classes (collection group members)   uid ASC, status ASC, joinedAt DESC

  Class assignments                       status ASC, deadline ASC

  Class submissions                       status ASC, updatedAt DESC (within assignment)

  Private eligibility history             engagement_predictions: classId ASC, subjectUid ASC, memberId ASC, windowEnd DESC, __name__ DESC

  Activity aggregation                    activity_logs: subjectUid ASC, classId ASC, occurredAt ASC
  -------------------------------------------------------------------------------------------------------------

Indexes are candidates; confirm actual query combinations and deploy via `firestore.indexes.json`. Collection-group membership queries require corresponding version-2 rules and collection-group indexes. Use cursor pagination with stable ordering and document ID tie-breaker; never load entire galleries or logs. Firestore is not a full-text search engine: initial search may use bounded prefix/filter queries; full-text provider remains a separate decision. Avoid indexing large text/maps not queried.

P2-05 defines the two initial project indexes in `firestore.indexes.json`.
Both use collection scope, `ownerUid` equality, `updatedAt` descending
and an explicit ascending document ID tie-breaker. The status variant
adds `progressStatus` equality. Client queries supply the authenticated
owner UID and a limit from 1 to 100. The local emulator verifies query
authorization, ordering and pagination. Hosted composite index
provisioning and enforcement require separate verification.

## 8. Database agent and Flutter integration

Use one centralized client `DatabaseHelper` for structured Firestore queries and distinct Create, Read, Update and Delete operations. Feature repositories call it, apply feature-specific scoping and mapping, and translate errors. Widgets consume repository-backed UI state. Keep authentication, media and privileged commands in separate service contracts. Use typed models with `toMap()` and `fromMap()`, explicit timestamps, optional fields, stable document IDs and schema versions. Reject malformed required fields. Serialize client-writable fields separately from server-managed fields.

### P2-04 implementation contracts

| Contract | Implementation |
|---|---|
| References | `DocumentKey` validates a document ID and uses the explicit `users` or `projects` collection. The project owner is an immutable reference to the user UID. The relationship is represented in the record. Rules require an existing owner profile for client draft creation. |
| CRUD | `DatabaseHelper` exposes separate asynchronous create, read, query, update and delete methods. Create checks for an existing ID inside a transaction. Writes use server timestamp sentinels and schema version 1. Project creation starts at revision 1. Project update and delete compare an expected revision in the same transaction, and update advances it. Atomic batches await a concrete multi-document workflow. |
| Queries | `DatabaseQuery` accepts approved field identifiers, equality or range comparisons, ordering and a page size of 1–100. A range uses the first ordering field. The adapter adds the document ID as a final ascending tie-breaker. A full server-confirmed page can return a continuation tied to the helper and matching filters and ordering. An exactly full final page can be followed by an empty page. |
| Read state and failures | `DatabaseRead` and `DatabasePage` preserve cached and pending flags. Only a server-confirmed read can establish that a document is missing. Typed failures distinguish malformed records, invalid arguments, missing or duplicate documents, conflicts, permission denial, authentication and unavailable services. Missing-index preconditions remain distinct from revision conflicts. |
| Model boundary | `UserRecord` and `ProjectRecord` cover the initial profile, owner, draft detail, origin, progress and metadata contracts. The helper converts Firestore timestamps to UTC `DateTime`. The codecs validate schema version, required values and supported enums. Pending server timestamps may be null while the corresponding map keys are present. `UserProfilePatch` and `ProjectDraft` serialize editable fields separately from full record round trips. Full materials, media, attribution and lifecycle persistence retain their assigned tasks. |
| Injection | `UserRepository` and `ProjectRepository` specify the feature APIs. The helper is injectable through Riverpod and exposes no raw SDK query in the repository interface. `DatabaseAccountScope` uses the Firebase Auth UID and expires account-specific operations when it changes. A client UID or owner filter does not establish Rules authorization. |

P4-01 implements these contracts against the P2-05 Rules and indexes.
FirestoreUserRepository reads and idempotently bootstraps the Firebase
UID's profile and supports the permitted profile patch contract.
FirestoreProjectRepository submits the authenticated owner, scope-bound
ID and initial draft state. It requests pages of 20, filtered by the
owner UID and ordered by descending update time with a document-ID
tie-breaker. A create retries with its original request ID. The helper
rejects duplicate IDs and checks the current revision in the transaction
for both edit and delete. The form edits title and description only.

Resolve owner UID from authenticated context; never trust arbitrary owner input. Update uses allowlisted fields and expected revision when conflict-sensitive. For Practical 2 use a database-backed FutureBuilder with a cached Future initialized outside build, explicit refresh after successful mutations, and loading/error/empty/data states. Riverpod may coordinate state without removing this required UI evidence. Distinguish cached/offline data and pending writes from server-confirmed persistence. Do not claim completion on queued offline writes alone.

## 9. Authorization and trusted commands

Default deny. Rules must check authentication, ownership, class membership and role, field allowlists, immutable references, and permitted state transitions. Admin SDK bypasses rules: every trusted endpoint must independently authorize the actor. Public projection, grade, approval, capabilities and prediction writes are server-controlled. Test cross-user and cross-class access, including collection-group queries. Never deploy permissive development rules to production.

### P2-05 local authorization

| Resource | Initial client operations |
|---|---|
| `users/{uid}` | The same authenticated UID can get the document and create the initial active profile with Community as its workspace preference. Subsequent edits allow display name, optional bio, workspace preference and last Education context. Account status and avatar references are protected. Lists and deletes are denied. |
| `projects/{projectId}` | The owner can get a private project and list only a bounded query restricted to their UID. A private original draft is created from an existing owner profile with zero steps and `not_started` progress. Owners can edit its title and description using the next revision, or delete it while it still has only the eligible standalone fields and state. |
| Unsupported paths | All client reads and writes are denied, including nested project data, public snapshots, capabilities, classes, academic records and predictions. |

New draft IDs use `{uid}~{suffix}`, with a unique 1–128 character
suffix using letters, digits, underscores or hyphens. Use
`DocumentKey.standaloneProject` to construct this ID. This lets a
client transaction distinguish a missing ID in its own namespace.
Foreign missing and existing IDs both return permission denial. Existing
owner reads use the stored, immutable owner UID.

Schema version and revision are integers. Creates use version 1,
project revision 1 and Firestore request time for both timestamps.
Updates preserve creation time and schema version, set update time to
request time, and increment project revision by one. Profile display
names are nonblank and capped at 80 characters, bios at 1,000, draft
titles at 160, and descriptions at 10,000. Incomplete draft text may
be blank. Future trusted workflows must add any reverse relationship
marker to the project atomically with the related document so the
client cannot hard-delete a referenced draft.

  ------------------------------------------------------------------------------------------------------------------------------------------------------
  Command                             Atomicity / authorization
  ----------------------------------- ------------------------------------------------------------------------------------------------------------------
  Join class                          Trusted command validates either token, actor, class status, eligibility, expiry, revocation and redemption limit.

  Update steps                        B4-02 validates owner, revision and checklist in one parent transaction. Future child layouts require an atomic invariant across both documents.

  Publish / archive                   Verify eligible revision, attribution and approval/consent; transaction updates projection and private metadata.

  Submit / resubmit                   Verify membership and assignment; transaction creates immutable version and updates head.

  Assess / approve                    Verify educator role and exact submission version; separate assessment and approval.

  Predict                             Private service identity; validate model and feature schema; idempotent persistence.
  ------------------------------------------------------------------------------------------------------------------------------------------------------

Use idempotency keys for retryable commands, server timestamps and conflict handling. Never perform external side effects inside a retried Firestore transaction. Use emulator tests for rules and commands before deployment. Generate secure random enrollment tokens and retain verifiers server-side. Rate-limit redemption, validate membership and use a transaction to create membership only once, count successful uses or mark the invitation redeemed, and record minimal audit evidence without credentials. A retry or duplicate enrollment must not consume another use.

## 10. Media, deletion and retention

Proposed Storage paths: `private/{uid}/projects/{projectId}/{mediaId}`, `publications/{publicationId}/{version}/{mediaId}`, `classes/{classId}/resources/{mediaId}`, and restricted verification/submission paths. Store object paths rather than unrestricted download URLs for sensitive media. Validate content type, size, ownership and authorization; sanitize public images and remove unnecessary metadata. Stage uploads, commit metadata only after validation, and clean orphaned objects with retryable jobs. Storage and Firestore are not one atomic transaction. Public media must not be reused as private submission evidence without an immutable retained copy.

For P5-03, the proposed independent publication objects will need a
distinct final-result input, trusted checks against selected media
revisions and generations, and an authenticated read rule tied to the
current published version. Confirm archive access, old links and
cleanup disposition before activation. The current cover and progress
media remain owner-scoped. [Readiness assessment](B5-01_READINESS.md#b5-01-prerequisites)

B4-03 uses the approved private object path and three owner-only child
collections. The owner sets the revisioned, permanent
`documentationEnabled` marker before creating a child. A progress log
has note text, an optional media ID, revision and server timestamps.
The cover has one fixed slot. A media ticket binds an owner, slot,
format and byte count to a random object ID. Storage accepts only matching
JPEG or PNG uploads up to 5 MiB. The app also validates decoded images
up to 4096 pixels per side.

The app attaches a reference after upload completion. Downloads use
authenticated requests and require a currently attached ticket. A ticket
can retire only when its matching reference is detached. Replacement
commits the new reference before cleanup of the old object. Cleanup
deletes the retired object and marks the ticket cleaned. It can retry
retired tickets and inspect old unlinked staging tickets in bounded
pages. The emulator rechecks upload authorization on finalization.

The marker also protects projects after the owner removes all visible
notes or images. A managed project operation still needs an authorized
trusted service and a retention policy under OPEN-003 and OPEN-011.
The service must verify actor, relationships and revision, freeze
concurrent mutations, apply retention, retry child and Storage cleanup,
and preserve references and auditability.

P4-01/P4-02 allow Rules-guarded deletion only for standalone private drafts whose eligibility is Rules-verifiable and whose deletion requires no cross-record, media or retention cleanup. P4-06 retains trusted deletion for managed, referenced or published projects, plus seed migration. Trusted cleanup handles subcollections and owned media, uses archive or retention for referenced records where required, and preserves snapshot attribution without exposing deleted personal information. Account deletion requires reauthentication where applicable, access revocation, private cleanup and an approved policy for academic records, backups and public attribution. Class archival preserves authorized history subject to approved privacy and retention. Durations, notice, consent and deletion exceptions remain OPEN-011.

## 11. Migration and Practical 2 acceptance

The local seed script verifies five stable IDs in `demo_projects` and
creates missing entries with emulator authorization. It detects drift
instead of overwriting a record. The maintenance collection is denied
to application clients and remains separate from the private project
store and Community demonstration UI.

Audit existing models, mock account, sample projects, assets and tests first. Use separate development/emulator and production environments. Seed sample projects idempotently with stable IDs and an authorized seed owner; preserve suitable existing content and media, do not fabricate real user activity or educator approval. Do not overwrite user-created records. Keep migration scripts versioned and dry-run capable; never commit service account keys. Use additive schema changes, version-aware readers and tested rollback/recovery plans.

  ---------------------------------------------------------------------------------------------------------------------------
  Evidence                            Proposed verification
  ----------------------------------- ---------------------------------------------------------------------------------------
  Related collections                 users and projects linked by ownerUid; document schema and model serialization

  Central database agent              Inspect helper and four distinct CRUD methods

  Create / Read / Update / Delete     Demonstrate actual UI operations against Firestore

  Persistence                         Confirm server writes, restart app, reload records; verify deletion remains absent

  FutureBuilder and UI states         Test loading, error, empty and populated views

  Security                            Deny cross-owner writes and reads; validate authentication

  Documentation                       Schema, helper, screenshots of four CRUD operations, genuine challenges and solutions
  ---------------------------------------------------------------------------------------------------------------------------

OPEN-013 retains all eight Practical 2 rubric criteria. The early P4-07 checkpoint requires authenticated, owner-scoped CRUD, server-confirmed restart and cross-account checks, FutureBuilder states and individual evidence, including the schema, CRUD screenshots and problem-solving notes. It precedes full P4-07 and V0.1 acceptance. Alternate demonstration target and submission logistics require external confirmation. Firebase configuration remains deferred under OPEN-003.

## 12. Open decisions and traceability

  --------------------------------------------------------------------------------------------------------------------------
  Decision                            Approved direction / remaining work
  ----------------------------------- --------------------------------------------------------------------------------------
  OPEN-002                            Approved Firestore, bounded documents, DatabaseHelper, separate repositories and typed models; validate physical schema and indexes at implementation.

  OPEN-007                            Confirm administrator/reviewer authority and moderation workflow.

  OPEN-008                            Approved two enrollment methods, transactional controls and authorized archived access subject to OPEN-011.

  OPEN-009                            Approved explicit completion/reopening, independent snapshots, same-version approval/consent and scoped deletion.

  OPEN-010                            Confirm grading, deadline and quiz policies.

  OPEN-011                            Approve privacy notice, retention schedule and deletion exceptions.

  OPEN-012                            Validate feature mapping, preprocessing, model artifacts and prediction eligibility.

  OPEN-013/014                        Early evidence checkpoint and audit baseline accepted; external submission approval and native Android verification remain pending.
  --------------------------------------------------------------------------------------------------------------------------

This specification covers ACC-01--08, PRJ-01--10, COM-01--10, EDU-01--13 and ML-01--11 at the data-design level. It does not replace the PRD or approve unresolved policy choices. Update Decision Log and task tracker when decisions are approved. Next document: `05_DEVELOPMENT_ROADMAP.md`.
