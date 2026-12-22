# Publication media and archive decisions

**Approved for synthetic local use on 2026-12-15.** The product owner
accepted the initial technical and visual review and authorized ordinary
synthetic accounts in an isolated emulator environment. Production remains
closed. OPEN-011 must precede any real-data enforcement.

## Provisional retention and authority

Active publications last while active. Archived images have a 30-day
default and archived tutorials 90 days, both subject to protected references.
Uncommitted publication staging has a 24-hour retry window. Completed
operation receipts have a 30-day default with durable idempotency protection
beyond expiry. Moderation audit records have a 180-day default. Backups
have rolling 30-day retention. Deleted creators retain only minimum
non-identifying lineage with neutral attribution where identity must be
removed. No automatic historical, receipt or audit purge is authorized.

Owners manage their own publication lifecycle and can request removal.
Authenticated Community members may view active publications. Designated
moderators may review reports and authorize takedowns in the approved
moderation phase. Educators gain no such authority automatically.
Restricted workers may clean eligible unreferenced staged copies only.
Authorized administrators may inspect protected history for legitimate
recovery or escalation. No moderation, account removal or historical
anonymization workflow is authorized here.

## Approved local decisions

| Owner decision | Recommendation and rationale | Alternative and tradeoff |
|---|---|---|
| Inputs and permission | Require an explicit cover and a separate final result, with a preview and explicit permission to share each. Keep all progress attachments private. Require two distinct photos. | Allow the same image twice or let an owner deliberately select a progress image. This reduces upload friction and increases the risk of unintended disclosure. |
| Image ownership | Decode, auto-orient and re-encode independent JPEG copies plus a thumbnail. Keep generation and SHA-256 pins on the protected version. Store no source path, token or raw UID on a readable card. | Reusing private paths would couple edits, replacement and cleanup to public history. Avoid that approach even if it saves storage. |
| Audience and delivery | Serve bytes to authenticated members only, through a trusted service that checks the exact active version before and after reading. Keep Storage client access closed. This avoids reusable URLs and makes old links fail on their next request. | Direct SDK reads with equivalent state-bound Rules could reduce service and base64 overhead. Signed URLs can remain usable until expiry. Both require separate revocation and token-leak tests. |
| Archive | Remove the visible card in the archive transaction and deny detail, direct version, thumbnail and result reads. Keep a minimal protected tombstone and history. Existing offline captures and images already delivered cannot be recalled. | A readable archived page preserves links but continues disclosing content. A later takedown workflow may need immediate restriction by an authorized reviewer. |
| Republishing | Reopen, save changes if needed, complete again and preview. Publish only from a newer private revision with the expected archived revision. Retain a stable publication ID, immutable increasing version and original creator identity. | Restoring an old version in one action is easier but bypasses fresh eligibility and consent checks. A new ID on each edit would break references. |
| Identity and lineage | Freeze display attribution per version. Reference future derivatives by publication, creator and version. Keep owner links restricted. Preserve the minimum lawful lineage record after takedown. For later account removal, use a neutral display attribution when personal details must be removed. | Keeping historical names improves recognition and may conflict with removal needs. Erasing the entire chain breaks attribution. Resolve this under OPEN-011 before real publication. |
| Retention and deletion | Retain protected versions and referenced objects during local review. Deny direct hard deletion of links, history and referenced projects. Approve record-specific periods and exceptions for photos, tombstones, receipts, backups and takedowns before activation. | Keeping every version indefinitely increases privacy and storage costs. Time-based purging without checking dependent references risks breaking attribution. |

## Verification and recovery

1. The service checks the authenticated project owner, active profile,
   original Community origin, explicit completion, the entire required
   checklist and source revision. It allowlists public fields and rejects
   obvious email, private path, control character and URL patterns. Automated
   checks cannot identify every personal detail in free text or pixels.
2. Ordinary owners choose two distinct photos independently from project
   documentation. The picker accepts single JPEG or PNG inputs up to
   4096 pixels per side with a local 20 MiB pre-decode file guard. Apply
   orientation and an off-white matte, strip metadata and compress large
   images before transfer. The server revalidates actual format, dimensions,
   decoding and a 5 MiB processed input ceiling. It generates JPEGs up to
   1440 pixels and 768 KiB plus a cover thumbnail up to 600 pixels.
   The private ticket survives restart after the server has received it.
   Recover by confirming or cancelling it. A transfer lost before receipt
   requires retry or reselection. No shared local photo store is used.
3. Preview binds the projection, attribution, selection revisions and
   source generations, hashes and the delivered rendering. Ordinary publication
   requires confirmation of both photos bound to that digest. A receipt reserves a request-specific
   prefix. Only the final transaction can make the verified copies
   readable. A retry of the same request checks existing bytes and
   resumes staging or returns its recorded result. A changed input or
   reused key with different arguments fails closed.
4. **Approved orphan process.** Allow a 24-hour retry window, then let a
   restricted worker claim expired, uncommitted receipts transactionally.
   Fence late commits, check all protected references and delete only
   exact, unreferenced staged generations with preconditions. Record each
   outcome, retry failed steps and quarantine ambiguous references.
   Operational ownership and escalation must be assigned before deployment.

## Local cleanup operations

The [operator entry point](../tool/publication_cleanup.mjs) runs once in
the isolated emulator environment with `UPCYCLE_CLEANUP_WORKER=local-staging-only`.
There is no client endpoint, role escalation or scheduled job. Restrict
the host and Admin SDK to the operator. The local process guard cannot
replace a production service identity or IAM. Each sweep checks at most
25 due receipts. Claims last five minutes. A three-minute writer lease
keeps cleanup away from the end of an in-flight callable. A claim fences
all further publication commits for that operation. The worker confines
deletes to three canonical objects in that operation's unique publication
prefix. It checks operation, manifest, guard, generation, size and digest.
It never targets private inputs, private progress media or archived history.

Record counts by outcome, oldest pending age, overdue leases, retry count
and quarantined objects. Investigate every quarantine and escalate repeated
failures or a growing backlog to the designated service operator. Authorized
administrators reconcile immutable references and audit events before any
manual resolution. Assign an on-call owner, alert thresholds, access reviews
and a recovery runbook before any scheduling or hosted deployment.

## Activation checklist

Verify service identity and least privilege, failures between Storage and
Firestore, quota and contention behavior, production token handling,
supported-device UX and security controls before enabling any live user.
Do not change the fixture switch into a production feature flag.

Account deletion, managed deletion, full retention and privacy decisions,
physical Android and owner Chrome checks, and authorized hosting remain
separate release gates. Educational publication still requires matching
version-specific approval and consent in its authorized phase.
[Lifecycle verification](B5-01_LIFECYCLE.md) · [Decision log](07_DECISION_LOG.md)
