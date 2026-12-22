# V0.4 readiness assessment

**22 December 2026. Operational release is Blocked.** The owner has
accepted [B7-01](evidence/b7-01/README.md) and [B7-02](evidence/b7-02/README.md)
only for synthetic local use. Prompt 37 verified P7-05, P7-06 and
[B7-03](evidence/b7-03/README.md) in that same scope. Phase 7 local
foundation development is closed. Prompt 40 closed Phase 8 locally. [B9-01](evidence/b9-01/README.md)
checks the synthetic service and authorization boundaries only.

| Requirement | Evidence available | Remaining limit |
|---|---|---|
| ML-01–02, event and feature contract | [P6-09](P6-09_EVENT_CONTRACT.md) and [P7-01](P7-01_FEATURE_CONTRACT.md) define observed occurrences, identity, deduplication, coverage and window boundaries. | Account login has no class attribution. A class count cannot establish a per-course average. Exposure, units, observation duration, missing opportunities and end-to-end parity remain unresolved. |
| ML-03, model suitability | The accepted B7-01 comparison found incompatible inputs. No repeat academic review or inference. | Constructed targets do not independently validate engagement. Cohort, preprocessing provenance, leakage controls, sufficiency, independent outcomes and representative evaluation remain unverified. No accuracy or transfer claim. |
| ML-04–05, service and classification | Authenticated local FastAPI checks return insufficient or incompatible data. The client distinguishes service failure. | No validated inference pipeline, eligibility threshold, classification or production activation. A covered zero is a count only. |
| ML-06–08, educator views and history | Current class owner can inspect descriptive class totals, per-learner windows, coverage and saved availability checks under refreshed authorization. | Classified analytics, distribution, actual prediction history and prediction timestamps are blocked. Record creation time only dates the availability check. No fabricated demonstration predictions. |
| ML-09–10, human review | Named event counts, meaning, missingness and private discussion prompts. | No automatic intervention, learner label, grading or punitive decision. No independent evidence of learning, attention or motivation. |
| ML-11 | Deferred future enhancement. | No retraining, recommendation engine or personalized prediction. |

## Decisions required before release

- **OPEN-011** covers approved purpose, notice, consent where applicable,
  access, retention, account and managed deletion, and real learning data
  collection. No real data was collected or used for this assessment.
- **OPEN-012** requires a compatible feature contract, defensible independent
  evaluation with appropriate student, class and time separation, verified
  preprocessing and model integrity, a sufficiency rule, representative
  validation, limitations and explicit activation approval. The existing
  Streamlit project remains separate academic work.
- **OPEN-003** and separate service authorization still govern hosting,
  credentials, deployment, transport, indexes and operations. A per-read
  local worker, temporary service key, isolated emulators and synthetic
  grants give no evidence of production capacity or availability.
- **Earlier gates** remain. V0.1 and V0.2 are not fully accepted. V0.3 is
  closed locally only. Preserve P3-02, P4-05, P4-06, P4-07, OPEN-007,
  OPEN-010, provisional Education policies, Android media verification,
  and TD-003 Functions SDK warning. TD-002 is resolved locally.

The [tracker](06_TASK_TRACKER.md#3-baseline-summary) counts 44/52 verified
tasks and 25/29 completed units, including both Phase 8 batches. Operational V0.4 remains blocked.
