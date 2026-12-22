# B5-01 dependency and security readiness

**Historical assessment.** On 2026-12-15 the owner authorized the scoped
implementation. See [B5-01 review evidence](B5-01_EVIDENCE.md) for
current status and measured limits. The pre-implementation assessment
below records the entry conditions. User publication remains disabled.

**Assessment on 2026-12-14.** Conditionally Ready for independent local
development after product-owner review and authorization to start.
Publication remains disabled. The readiness assessment changes
documentation only. Phase 4 is conditionally closed for sequencing,
Phase 3 remains incomplete, and full Phase 4 and V0.1 acceptance remain
outstanding. [Owner decision](07_DECISION_LOG.md#option-a--conditional-phase-4-closure)

The [repository recovery](REPOSITORY_RECOVERY_EVIDENCE.md) restored and
verified the accepted local Phase 4 baseline. The verdict and
publication activation gates still apply. B5-01 remains Not Started.

Start with the P5-03 snapshot read and trusted command contracts. Prove
them with synthetic data in `demo-upcycle`, then integrate P5-01 and
finish P5-02. Keep Education, hosted services and real user data out of
that scope. Any emulator enablement for verification stays isolated.
Do not expose operational publication until the publication controls
below pass and the owner approves activation. [Batch register](06_TASK_TRACKER.md#b5-01--publication-snapshots-and-gallery)

## TD-001 evidence and limits

| Criterion | Verified local evidence |
|---|---|
| Ordering and compatibility | Versioned `project_content/{kind~id}` rows carry stable IDs and per-section positions. The app still reads legacy embedded data. The corrective Chrome run promoted a legacy project with eight combined entries and restored ordering and checklist state in a fresh session. |
| Atomic upgrade and identity | A larger save converts the embedded content and writes the parent summary and child rows in one transaction. The callable test confirmed preservation of the project ID, owner, creation time, cover reference and media ticket. A corrected client and local Functions are required for promoted projects. |
| Concurrency and authorization | The callable reads at the expected parent revision and checks the authenticated UID against stored ownership. The integration run confirmed one of two competing mutations conflicted. Firestore denies direct writes to child rows and to the versioned structure, ownership and progress fields. |
| Lifecycle | The server re-derives progress from stored required steps. Empty or incomplete checklists fail completion. Explicit completion and reopening passed in the browser. Tests denied protected deletion and allowed eligible standalone deletion. |
| Capacity | The editor and callable enforce 240 rows across the three sections as a transaction bound. Replacing every row can touch 480 child documents plus the parent. Eight entries are the demonstrated browser restart case. Operation at 240, maximum byte volume, and hosted contention and performance remain unverified. |

P5-03 needs a trusted reader for both schemas at the same source revision.
Legacy Completed projects must be validated from embedded steps without
forcing migration or reopening. Reject an unknown schema, malformed or
missing rows, or inconsistent checklist state without changing the
public head. Test completion or reopening raced against publication.
Keep growth in check with a serialized size budget for the public
projection. Use versioned child records if the full supported tutorial
cannot fit safely in a snapshot document. Validate the actual chosen
limit at its edge, including maximum field bytes and the next invalid
value. For example, 240 maximum-length tutorial rows can have up to
1,267,200 UTF-8 bytes in titles and instructions alone, above the
1 MiB document limit. The editor bound gives no assurance that a
single-document snapshot will fit. [Corrective evidence](PHASE_4_CORRECTIVE_EVIDENCE.md) ·
[Callable](../functions/index.js) · [Emulator assertions](../tool/versioned_project_emulator_smoke.mjs) ·
[Firestore usage and limits](https://firebase.google.com/docs/firestore/quotas)

The current private callable and legacy write Rules use strict project
field allowlists. The project's existing storage path is UID-scoped,
and cover and media records have revisions independent of the parent.
P5-03 must version or validate any new publication metadata and protected
association without breaking existing edit, reopen or deletion handling.
The current private editor persists title and description. The publication
contract still needs validated category and difficulty inputs.
Use a protected association for deletion checks. Keep private source
identifiers and media paths out of the readable projection. Compare media
reference revisions and pinned object generations at finalization as
well as the project revision. [Current Firestore Rules](../firestore.rules) ·
[Current Storage Rules](../storage.rules)

## B5-01 prerequisites

| Order | Readiness | Required implementation and acceptance evidence |
|---|---|---|
| P5-03 publication contract | Approved direction under OPEN-009. Existing private validators establish a local starting point. Publication commands and Rules remain to be implemented. | Explicit owner publish of an eligible Completed Community project. The service verifies auth, ownership, current project and publication revisions, authoritative checklist state, required public fields and media, and relationship eligibility. Publish a sanitized immutable version plus a current head. Trusted writes only. Retries and parallel publishes must converge or return a conflict. Deny signed-out, foreign-owner, incomplete, reopened, stale-revision, direct-client and Education publication attempts. |
| P5-03 public data and lifecycle | Independent snapshot, original attribution and archive are approved. Archived version access and record disposition remain open. | Capture creator identity and display attribution from trusted records and retain safe, stable attribution. Keep the private project and its future edits independent. Archive removes ordinary discovery and direct reads of the current projection and media. Republication creates a new immutable version from a fresh eligible revision. Retain protected history and lineage references under approved policy. Deny hard deletion of referenced projects and dependent assets while cleanup is unavailable. |
| P5-03 cover and result media | Private cover and progress photos are locally verified. A distinct publishable final-result slot and publication storage lifecycle are absent. | Require explicit cover and final-result selection. Validate owner, slot, generation, actual image type, size and decoded dimensions server-side. Strip unnecessary metadata. Stage immutable publication-owned copies and expose them only after the matching snapshot commits. Verify stale source, failed copy or commit, retries, interrupted cleanup, archive and republication. Keep private paths owner-only and reject public access using stale object references or reusable private download credentials. |
| P5-01 dashboard, gallery and details | Schema authorizes authenticated readers of published projections. Current Gallery uses demo data. No publication Rules or indexes are present. | Use the implemented P5-03 published-only list and detail contract. Show project cover and result, safe creator attribution, difficulty, materials, tools and ordered tutorial. Gallery and detail must agree when a project archives. Prove real multi-account discovery, signed-out and archived ID denial, and absence of private project, profile, academic and demo records from operational results. A demo catalog remains explicitly separate. |
| P5-02 search, categories and filters | The candidate query shapes exist in the database design. Query/index evidence belongs to P5-02. | Query only active publications using bounded page sizes, stable ordering with a document ID tie-breaker and cursor pagination. Capture actual category, difficulty and supported search combinations, matching composite indexes, no results, and paging without skipped or duplicated items across equal sort keys on a stable dataset. Document supported prefix or structured search and its limits. Hosted index enforcement is separate. |

Snapshot allowlists must exclude private notes, email, class and
submission IDs, grades, membership, private paths and private owner-state
fields. Use query constraints that match the Rules and deny direct
writes. A Storage path convention alone cannot grant or revoke access.
The future design must enforce the current publication state when serving
media and handle ordinary archive independently of destructive cleanup.
[PRD §5.1](01_PRODUCT_REQUIREMENTS.md#51-project-lifecycle) ·
[Firestore query authorization](https://firebase.google.com/docs/firestore/security/rules-query) ·
[Storage authorization conditions](https://firebase.google.com/docs/storage/security/rules-conditions)

## Dependency decisions and release gates

| Dependency | Independent local B5-01 scope | Exact requirement before enabling publication or releasing |
|---|---|---|
| P3-02 account deletion | Deferred. Use only synthetic accounts. | Final release requires OPEN-011 approval for account access revocation, private cleanup, backup retention and public attribution after deletion, plus an authorized trusted operation and verification. Agree on public attribution handling before real users publish. |
| P4-06 managed project deletion | Deferred if protected project and object deletion stay denied and the reversible archive path is enforced. | Final release requires approved trusted cleanup or retention for documented, published and referenced records. Before publication activation, enforce the protected association and deny deletion that could break snapshots, media or lineage. |
| OPEN-011 record-specific retention | Policy can be modeled locally with deny-by-default history access and synthetic retention fixtures. | Before activation approve a narrow disposition for published versions, archived access, publication images and old links, attribution and lineage, including takedown and cleanup ownership. Broader privacy notice, consent, deletion, academic records and backup retention remain mandatory release gates. |
| Publication media lifecycle | P5-03 may design and test it locally. Existing owner-only media remains private. | Activation is blocked until the trusted final-result and cover pipeline, visibility tied to the published snapshot, cleanup and failure recovery pass. Owner must approve the publication media access and archive contract. |
| Trusted operation infrastructure | Existing callable and local Auth, Firestore and Storage support synthetic development. Current callable only handles private structure. | The next kickoff must cover P5-03 trusted operations under OPEN-003. Activation requires a verified publish/archive service, least-privilege deployment authority, idempotency and current source validation. Hosted service authorization remains separate. |
| Hosted Firebase and production deployment | Deferred for local development. Keep emulator and production boundaries intact. | OPEN-003 hosted approval, credential and role controls, Rules, index enforcement, storage authorization, deployment and rollback evidence remain unverified release requirements. |
| Android and remaining owner checks | The accepted local evidence is sufficient to proceed within the exception. Owner Android image selection/upload is deferred and pending. Corrective APK runtime, manual cross-account, managed deletion and the full owner Chrome checkpoint have no recorded pass. | Close applicable manual gaps for full P4-07 and release acceptance. Android publication media UX needs its own supported-device evidence before that workflow is accepted for Android. Managed-deletion testing requires the trusted operation. |

The smallest activation prerequisite is an owner-approved publication
read, media and archive policy plus a tested P5-03 implementation that
enforces it. This can precede P3-02 and P4-06 implementation while delete
guards remain in force. Missing policy or failed authorization,
concurrency, lifecycle or visibility checks block activation.

## Visual acceptance for B5-01

- Keep Home's project summary and featured discovery and Explore's
  category and search hierarchy from the original reference. Photos
  lead cards. Detail shows both the cover and final result, with
  readable creator attribution near the title and clear tutorial order.
- Use consistent card framing, crop and aspect ratio, title and
  difficulty treatment, and generic missing-image states. Demo content
  stays labeled and separate. Engagement counts must come from verified
  data when later implemented.
- Preserve the compact phone navigation, shared Material 3 Forest, Sage,
  Mint, Off-white and Warm Orange tokens, and semantic contrast. Use
  bounded responsive grids and details at wider widths. Check large
  text, keyboard focus, accessible image labels and touch targets.
- Provide a preview of the exact public snapshot, specific feedback on
  missing eligibility, explicit publish and archive confirmation, and
  conflict/retry states. Distinguish private progress from publishing.
- Exercise loading, empty, error with retry and populated results for
  dashboard discovery, gallery and detail. Show no-results and clear
  filters in P5-02. Keep archived and unavailable content unambiguous.

Stable publication and creator IDs and an immutable source version
support later B5-02 remakes and lineage plus owner-scoped bookmarks and
collections. Stable IDs and isolated authorized records support B5-03
likes, comments, following, creator portfolios, reports and moderation.
These remain later work. [Original UI/UX reference](../documentation/UI_UX_Design_Reference.png) ·
[UI/UX Guidelines](03_UI_UX_GUIDELINES.md#52-community-com-0110)

## Evidence reused

Analyzer reported zero diagnostics. The run passed 52/52 targeted
checks, 98/98 standard and 98/98 for each shuffled seed (12345 and 103),
31/31 Firestore and Storage Rules tests, and 3/3 callable tests. Chrome
passed 8/8 identity, 8/8 database SDK, 5/5 profile and workspace, private
CRUD, checklist and media checks. These are private-workflow results.
Publication-specific evidence will come from B5-01. This assessment used
source and artifact inspection and repository integrity checks. It
required no emulator or device changes and no repeat of the accepted
regression runs. [Verification record](PHASE_4_CORRECTIVE_EVIDENCE.md)

The repository check preserved 66 requirements, 52 original tasks and
29 execution units. There are 18 Verified, two Blocked, two In Review
and 30 Not Started original tasks. Of 29 execution units, 13 are verified,
two are partially accepted and 14 are Not Started. The Git baseline,
index, application files, Rules and historical academic files were
preserved. `git diff --check` passed and no paths were staged.

