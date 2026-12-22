# B7-02 local service and history contract v1

**Scope.** Synthetic loopback checks only. The [B7-01 finding](evidence/b7-01/README.md)
rejects the Moodle candidate for [Upcycle counts](P7-01_FEATURE_CONTRACT.md).
This contract has no success path for a prediction, activation setting,
client endpoint or model loader. It does not authorize persistence of
learner data outside the isolated suite.

**B7-03 reuse.** The [local educator views](evidence/b7-03/README.md)
use the authorized class snapshot and read-only history through the
existing Education callable in b703 and b703chrome. The backend alone
contacts the private FastAPI worker. A live compatibility check on a
learner read creates no saved record. The UI distinguishes service failure
from both unavailable outcomes. The B7-02 writer stays server-only.

## P7-03 identity and request

The [server library](../functions/engagement.js) accepts a Firebase emulator
ID token and exactly `classId`, `memberId` (20-character roster IDs) and
`windowEnd` for a check. A history request replaces the cutoff with
`after`, null or a prior result ID. The caller cannot choose a UID, role,
model, source, class features or result. The library is absent from the
Functions exports. The test launcher fixes demo-upcycle and loopback hosts.

[Authorization](../functions/engagement_access.js) checks token revocation,
educator claim on both token and current Auth record, active profiles and
protected synthetic grants, verified educator capability, active owner
membership and active class. Exactly one roster match must bind the same
class, learner UID, active student role and enrollment time. Reject disabled
accounts. Read only that learner's matching class events in the transaction.
Repeat authority on transaction retries, existing results, final write,
committed readback and each history page. No role in a different class
conveys access. Auth and Firestore are separate emulator services. Their
checks do not establish a distributed atomic revocation guarantee.

The local window is [enrollment, cutoff), with cutoff no later than
the transaction snapshot. UTC pairs preserve seconds and nanoseconds.
Caller cutoffs must round-trip through Firestore microseconds. Use the
same 201st-row sentinel before filtering and the same Python aggregation
as P7-01. Never query or assign an account login to a class. Covering
all seven class signals cannot establish academic sufficiency.

## Authenticated FastAPI contract

`POST /v1/engagement/predict` accepts a UTF-8 JSON object up to 4096 bytes.
The [adapter](../functions/engagement_service.js) and [worker](../ml/service.py)
share a fresh random 32-byte secret through the child process pipe. Sign
the method, exact path, issued epoch second, random 128-bit nonce and body
bytes with HMAC-SHA256, separated by LF. The header `X-Service-Auth` carries
the second, lower-case hex nonce and hex MAC joined with periods. Accept
at most 30 seconds of skew. Refuse duplicate nonces until expiry. Refuse
new requests at 4096 live entries. This in-memory boundary requires one
worker and a fresh key on restart. It supplies no hosted transport security.

| Field | V1 rule |
|---|---|
| requestId | SHA-256 of the ordered JSON array of schema version, class, member, subject, start, end, feature version and model version. |
| subjectRef, scopeRef | Per-run keyed pseudonyms for the class-bound roster member and class. All three references are 64 lower-case hex digits. |
| windowStart, windowEnd | Valid, strictly ordered UTC pairs. No future cutoff. |
| featureSchemaVersion | `upcycle.descriptive.v1` in native occurrence units only. |
| modelVersion | `moodle.app2.ann-initial.v1` identifies the rejected candidate pinned under `models/ann_initial_model.keras` in the [B7-01 hash register](../ml/check_reference.py). Its academic preprocessing reference `moodle.app2.standard.v1` is a different contract. No artifact is opened. |
| features | Exactly counts and coverage maps keyed by the seven class event names. Covered values are integers from 0 to 200 with sum at most 200. All other values must be null. Reject unknown fields, duplicate keys, mixed scope-wide reasons and account inputs. |

The only 200 reply is compact JSON in order `requestId`, `featureSchemaVersion`,
`modelVersion`, `status`, `reasonCode`. The response proof covers
`response`, the request nonce and exact response bytes separated by LF.
The adapter verifies this proof, exact fields and versions, request binding
and agreement with the local aggregate. Only these pairs may persist.

| Evidence | Status | Reason |
|---|---|---|
| Missing or late coverage marker, overflow, missing signal or late commit | insufficient_data | coverage_gap |
| Invalid source, conflicting replay or pre-enrollment history | incompatible_data | source_integrity |
| All seven native class counts covered, including recorded zeros | incompatible_data | native_units |

Reject invalid authentication (401), reused nonce (409), oversized body
(413), invalid media type (415) and malformed or unknown contracts (422).
Non-200, disconnect, missing proof, timeout, mismatched or oversized
reply and any classification field fail the job without a history write.
Bound local aggregation to 5 seconds and the HTTP attempt to 2.5 seconds
by default. There is no automatic retry. An explicit retry uses the same
job and a fresh nonce if a service call is still necessary.

## Private history

Create `engagement_predictions/{requestId}` once with `schemaVersion: 1`,
`classId`, `subjectUid`, `memberId`, `windowStart`, `windowEnd`,
`featureSchemaVersion`, `modelVersion`, `featureRef`, `status`, `reasonCode`
and trusted server `createdAt`. The snapshot reference hashes the request
ID, coverage marker and bounded sequence of event IDs and update times.
Recheck the snapshot inside the write transaction. A changed snapshot
cancels the pending write. A committed replay returns the original result
only after fresh authorization and schema validation. Different windows
stay independent. No raw vector, model output, label, score or `predictedAt`
is written. The timestamp records the unavailable outcome only.

Query by class, subject and roster member, newest window first, then
descending document ID. Validate scoped cursors, read at most 13 and
return at most 12. Withhold UID and snapshot reference. Unexpected stored
versions, schema, identifiers or timestamps fail closed. Only v1 is
supported. Firestore Rules continue to deny all direct client access.
Hosted index enforcement, real history and retention remain unverified.
See [test evidence](evidence/b7-02/README.md).
