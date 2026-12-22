# P6-09 learning activity contract v1

B6-01 established the prerequisite and in-memory synthetic checks.
B6-02 adds only `assignment_submitted` for protected synthetic accounts
in the isolated emulator. No ingestion endpoint or client read grant.
OPEN-011 must resolve notice, lawful access, retention and
deletion before any real activity. OPEN-012 and ML-11 remain unchanged.

## Immutable activity_logs/{eventId}

Use exactly schemaVersion and eventVersion (integers, both 1), subjectUid,
eventType, occurredAt, receivedAt, createdAt, sourceRef and idempotencyKey.
Require classId except for account login, which forbids it. References are
opaque stable IDs. Timestamps are UTC Firestore timestamps, represented
by Date in the synthetic test. occurredAt is the validated action time,
no later than trusted receipt. createdAt is the server commit at or after
receipt. No text, credentials, email, device data, scores or labels.

A trusted writer must resolve the actor, subject and source, check an active
account and applicable membership and role against the same class, and
validate the source transition. Reject missing authority, unexpected fields
and incompatible versions. The source reference identifies one occurrence
(e.g. one attempt transition or one validated view session). Derive the
idempotency key and document ID as SHA-256 of the UTF-8 JSON array
[eventVersion, subjectUid, classId or null, eventType, sourceRef]. Create
once transactionally. Retry preserves original times. A changed payload for
the same occurrence is a conflict, never a second observation.

| Event | Count once for |
|---|---|
| login | Confirmed new authenticated session, excluding token refresh |
| class_view | Authorized explicit open with successfully rendered detail, excluding rebuilds, polling and retries |
| attendance_recorded | Educator-confirmed attendance record for the subject and session |
| resource_download | Confirmed complete transfer, excluding previews and attempts |
| assignment_submitted | Committed submission version |
| forum_created | Committed new thread, excluding replies |
| quiz_attempted / quiz_completed | Accepted attempt start / final completion, once each |

Views and transfers are lower-trust observations requiring independent
validation. Never treat a view as a course or missing coverage as zero.
Project-specific extensions need explicit semantics before use. Enrollment
and access-control audits are operational records outside this contract.
For confirmed synthetic submissions, sourceRef is the SHA-256 hex digest
of the version document path. Verify the source and student membership.
Use trusted acceptance time for occurredAt and receivedAt and server
commit time for createdAt. Write in the version transaction. Previews,
conflicts, reads, removals and retries create no new event.
In B6-03 the release, revision request, approval, consent, publication
and withdrawal are operational audit actions only. A resubmission
creates one new occurrence when the next version commits.

## B6-04 synthetic implementation · Verified locally in Prompt 34

The server accepts typed domain commands, never a raw event. The existing
loopback guard, active account and protected synthetic Education grant are
required. The subject is the authenticated user except for attendance,
where a verified class owner confirms a roster member. Class event
subjects must have current student membership. The server binds the
source to the validated transition. SHA-256 of the source path is the
opaque reference. Event type also distinguishes start from completion
on the same attempt. Firestore creates an immutable entry in the same
transaction. Retries reuse the source or fail its revision precondition.

| Dimension | Source and exclusions |
|---|---|
| Account login | A successful explicit password sign-in under the local profile triggers a server check of Auth provider, current sign-in metadata and a recent token authentication time. Hash the server tuple login/UID/auth_time. Omit classId. Restoration and refresh never trigger the observer. Same-second sign-ins can coalesce because auth_time has second resolution. |
| Class view | Only a learner's explicit dashboard selection, successful membership check and rendered class screen start confirmation. A class refresh, direct route restore, tab rebuild or new provider read alone creates nothing. |
| Attendance | First educator-confirmed record for the student and session. Corrections reuse the record. Present, absent and excused all count as a recorded decision. Never infer presence. |
| Download | Confirm the complete UTF-8 file received in the app. A preview, abandoned response or failed proof creates nothing. An optional subsequent save to disk creates no extra event. |
| Submission | The original immutable version reference and time contract above are unchanged. |
| Discussion | First successful learner thread creation. Exclude replies, moderation, educator posts and retry receipts. |
| Quiz start | First creation of the student's attempt. Opening metadata, saving, resuming and abandoning an attempt do not imply completion. |
| Quiz completion | One final submission of valid responses. Closing an unfinished quiz creates no completion. |

The two lower-trust observations use a protected five-minute receipt,
scoped to the caller and request, with a server challenge. Confirm the hash
of challenge, newline and either the class identifier or the complete
received text. Check membership, state, resource or class revision and
proof before consuming the receipt. A duplicate acknowledgement cannot
append another event. Observations cannot prove human attention or disk
persistence. The server takes observation time on confirmation. For
login the occurrence time is Auth's authentication time.

My progress is a separate owner-only projection. It reads at most
201 rows per scope and validates record keys, shape and timestamps before
counting. More than 200 rows, corrupt records or a missing enrollment
coverage marker make that class set unavailable. Account login coverage
is separate and unknown without a valid observation. Zero means no
recorded matching events in covered history. No backfill or inference
from silence. Display counts and quiz completion progress only. Project
extensions, course normalization, labels and predictions remain outside
the contract. See [evidence](evidence/b6-04/README.md).
