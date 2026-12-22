# B7-01 · Feature integrity and academic compatibility

**Verified locally in Prompt 35, 21 December 2026.** The owner accepted
P7-01, P7-02 and B7-01 within the synthetic scope. All limitations below remain.

**Prompt 34 baseline, 21 December 2026.** Prompt 34 accepted P6-07, P6-08, P6-09
and B6-04 for synthetic local use. Phase 6 closed locally. Its resource,
attendance, discussion and quiz policies remain provisional. The
[tracker](../../06_TASK_TRACKER.md#3-baseline-summary) then had 34 Verified,
4 In Review, 2 Blocked, 12 Not Started. Of 29 units, 20 are complete,
2 partially accepted, 1 In Review and 6 Not Started. P7-01, P7-02 and
B7-01 awaited owner acceptance.

**Decision.** Reject direct use of the Moodle candidate with Upcycle v1
counts. Keep personal progress descriptive and the academic demonstration
separate. There is no compatible feature vector, authorized representative
sample or independent validation target. The operational V0.4 gate is
blocked. No new service, prediction, repository, persistence or deployment.

## P7-01 · Evidence before evaluation

[The contract](../../P7-01_FEATURE_CONTRACT.md) defines all eight ordered
slots and their units, source checks, nulls and exposure limitations.
[The aggregator](../../../ml/features.py) processes separate in-memory
snapshots. The [test harness](../../../tool/feature_probe.mjs) uses only
demo-upcycle and reserved loopback emulators. Only a verified student can
supply the caller identity through Auth. The test reader checks authority
again within the same transaction as the queries, with no UID override.
No client receives raw logs or a prediction. No app runtime changes.

| Check | Observed local result |
|---|---|
| Persisted events | The original callable workflow produced one login outside class scope and one of each of the seven class events. Independent Python counts matched personal progress. Repeated confirmations and login retries added nothing. |
| Access | The probe denied a foreign class, an educator, a removed student and an inactive synthetic grant. Existing callables denied a forged subject and arbitrary ingestion. Direct log reads, writes and deletes returned 403 for the learner and educator. |
| Time and ordering | Four probes at one nanosecond before start, at start, one nanosecond before end and at end yielded two. A commit at or after cutoff made that dimension unavailable. A start in the previous window and finish in this one yielded zero starts and one finish. |
| Integrity | Exact replay counted once. Conflicting timestamps, wrong key, wrong version, an extra field and an impossible chronology did not become valid totals. A foreign UID or class was rejected even outside the requested window. |
| Coverage | Covered class silence yielded seven zeros. No login yielded null. Missing or late enrollment marker suppressed the class. A signal gap suppressed only that dimension. Exactly 200 unique views counted. A 201st document, even outside the interval, made the scope unavailable. |
| Normalization | Synthetic 3 ÷ 2 yielded 1.5. Unknown or nonpositive course exposure, missing and nonfinite inputs, negative values, reordered columns and invalid scales failed. Raw event maps were refused. |

## P7-02 · What the academic files establish

Reviewed the existing local **ML Project / Class / ML FP** bundle without
opening any data table. The [reproducible check](../../../ml/check_reference.py)
pins SHA-256 digests for the two sources, scaler, encoder and initial ANN.
The checks identify the reviewed revision. They do not establish training
lineage. No model, scaler statistics or dataset was copied into the project.

- **app2.py, lines 9–28, 60 and 94–102.** Eight nonnegative, finite
  per-course averages in a fixed order pass through the saved StandardScaler
  named svm_scaler.pkl before the initial ANN. The configuration shows
  8 inputs, dense layers of 16 and 8, and 3 softmax outputs. No inference
  or calibration was performed. The app acknowledges constructed targets.
- **verify.py, lines 5–17.** Random row splits use seed 42 twice, first
  holding out 30%, then halving that remainder for nominal 70/15/15
  proportions. The verifier fits a separate clipped 0–100 MinMax transform
  on the training partition. Its Student Engagement Index equally weights
  slots 1–4 individually, the mean of 5–6 and the mean of 7–8. It takes
  the lower and upper tertile cutoffs from training scores and compares
  held-out scores against them. This construction is distinct from input
  standardization. The verifier imports `app` while this bundle supplies
  `app2.py`. The companion Testing/app.py declares the same column order.
  The verifier was inspected as source only.
- **Numerical check.** Parsed source literals and Keras JSON and read only
  pinned scaler metadata and aggregate array bytes. No pickle execution.
  Saved scikit-learn 1.6.1, local 1.9.0. Reconstructed the reference
  StandardScaler transform with the same stored means and scales. The
  offline calculation matched it on zero, eight unit impulses and a
  fractional ramp. Maximum absolute difference was 0 over 80 outputs,
  tolerance 1e-12. This tests the transform and order. Original runtime
  reproduction, cohort construction, upstream cleaning, scaler fit
  partition, training duration and end-to-end parity remain unverified.

### Transfer, leakage and label validity

The academic course denominator, eligible courses, time at risk, treatment
of missing opportunities and exact source aggregation rules are unverified.
Account sessions cannot be assigned to courses. Repeated opens, attendance
decisions, confirmed transfers, submission revisions, thread starts and
single-attempt quizzes measure different opportunities. A class with no
assigned quiz can have a verified zero recorded starts. That count says
nothing about motivation. Truncation can disproportionately remove active
users. The current data cannot quantify the direction or size of domain
shift. No class counts were recast as averages or normalized with local
extrema.

The train-only index scaling and cutoffs in the verifier reduce one leakage
risk. The random row split does not demonstrate separation by student,
class or time. Upstream cleaning and the saved scaler's fitting cohort
cannot be certified from these files. A learned reproduction of a
deterministic index of its own inputs measures index agreement. Even a
high held-out agreement would not establish learner engagement. No
training metrics have been imported as Upcycle evidence.

**Representative evaluation was not run.** OPEN-011 requires authorized
access, notice and retention decisions. OPEN-012 requires compatible
semantics, a fixed exposure window, a sufficiency rule, representative
evaluation and explicit operational approval. A future authorized study
would need a versioned cohort, independent defensible outcome, disjoint
learner groups with class and later-time holdouts, and splits before any
learned cleaning, scaling or thresholds. Record the seed, versions and
coverage exclusions. Compare SVM and ANN on the same held-out rows with
accuracy, macro F1, per-class performance and confusion matrices. Report
missingness and overflow by exposure group. No such scores, labels,
predictions or performance claims were produced here.

## Reproduction and release disposition

Run the commands in [selected output](checks.txt) from the Flutter checkout.
The 15 Python checks use only the standard library. The additional arithmetic
check requires NumPy, scikit-learn and the exact local bundle directory.
Point it only to the pinned files. No student CSV is needed. The b701 suite
requires Python on PATH and the local Firebase toolchain. It extends the
12 learning tests with the feature assertions and exits normally.
Flutter analysis found no issues. Flutter passed 172/172 including Community
and Education, with 5/5 in the separate demo configuration. These are local
regressions. Prior Chrome and native results were not rerun or recounted.

OPEN-007, OPEN-010, OPEN-011, OPEN-012, ML-11 deferral, deletion, retention,
manual Android and hosted release gates are unchanged. TD-002 remains open
for the separate legacy test teardown. TD-003 remains open and the Functions
SDK 7.4.0 warning recurred. No B7-02 work, production activation, real
collection or public demo deployment.
