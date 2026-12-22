'use strict';

// Synthetic B7-02 history. No public callable, automatic trigger, or predicted branch.
const { FieldPath, FieldValue } = require('firebase-admin/firestore');
const { selector, instant, authorized, jobFor, snapshot, before, invalid } = require('./engagement_access');
const { aggregate, stamp } = require('./feature_snapshot');
const { featureSchemaVersion, modelVersion, service, outcome } = require('./engagement_service');

const collection = 'engagement_predictions';
const pageSize = 12;
const fields = ['schemaVersion', 'subjectUid', 'classId', 'memberId', 'windowStart', 'windowEnd',
  'featureRef', 'featureSchemaVersion', 'modelVersion', 'createdAt', 'status', 'reasonCode'];
const digest = value => typeof value === 'string' && /^[a-f0-9]{64}$/.test(value);
const conflict = () => { throw new Error('Engagement history unavailable'); };

function read(scope, doc) {
  const data = doc.data();
  // A concurrent creator can commit after the roster query but before
  // this document is read. Use the document's own trusted time bound.
  if (!data || Object.keys(data).length !== fields.length || !fields.every(k => Object.hasOwn(data, k)) ||
      data.schemaVersion !== 1 || data.subjectUid !== scope.subjectUid || data.classId !== scope.classId ||
      data.memberId !== scope.memberId || data.featureSchemaVersion !== featureSchemaVersion ||
      data.modelVersion !== modelVersion || !digest(data.featureRef) ||
      !outcome(data.status, data.reasonCode) || !stamp(data.windowStart) || !stamp(data.windowEnd) ||
      !stamp(data.createdAt) || !data.windowStart.isEqual(scope.member.joinedAt) ||
      before(data.createdAt, data.windowEnd) || before(doc.readTime, data.createdAt) ||
      doc.id !== jobFor(scope, data.windowEnd).requestId) conflict();
  return { requestId: doc.id, classId: data.classId, memberId: data.memberId,
    windowStart: stamp(data.windowStart), windowEnd: stamp(data.windowEnd),
    featureSchemaVersion: data.featureSchemaVersion, modelVersion: data.modelVersion,
    status: data.status, reasonCode: data.reasonCode, createdAt: stamp(data.createdAt) };
}

async function history(token, request) {
  const target = selector(request, 'after');
  const after = request.after;
  if (after !== null && !digest(after)) invalid();
  return authorized(token, target, async scope => {
    const { tx, db, classId, subjectUid, memberId } = scope;
    const records = db.collection(collection);
    let query = records.where('classId', '==', classId).where('subjectUid', '==', subjectUid)
      .where('memberId', '==', memberId).orderBy('windowEnd', 'desc').orderBy(FieldPath.documentId(), 'desc');
    if (after) {
      const cursor = await tx.get(records.doc(after));
      read(scope, cursor);
      query = query.startAfter(cursor);
    }
    const result = await tx.get(query.limit(pageSize + 1));
    const rows = result.docs.slice(0, pageSize).map(doc => read(scope, doc));
    return { rows, next: result.size > pageSize ? rows.at(-1).requestId : null };
  });
}

function createEvaluator(connection) {
  const check = service(connection);
  return async (token, request) => {
    const target = selector(request, 'windowEnd');
    const end = instant(request.windowEnd);
    const load = async scope => {
      const job = jobFor(scope, end);
      const ref = scope.db.collection(collection).doc(job.requestId);
      return { job, ref, doc: await scope.tx.get(ref) };
    };
    const initial = await authorized(token, target, async scope => {
      const { job, doc } = await load(scope);
      if (doc.exists) return { saved: read(scope, doc) };
      return { job, ...await snapshot(scope, job) };
    });
    if (initial.saved) return initial.saved;

    // No network side effects inside a retried transaction. Never write an error.
    const features = await aggregate(initial.input);
    const result = await check(initial.job, features);
    await authorized(token, target, async scope => {
      const { job, ref, doc } = await load(scope);
      if (job.requestId !== initial.job.requestId) conflict();
      if (doc.exists) {
        const saved = read(scope, doc);
        if (doc.get('featureRef') !== initial.featureRef || saved.status !== result.status ||
            saved.reasonCode !== result.reasonCode) conflict();
        return;
      }
      const current = await snapshot(scope, job);
      if (current.featureRef !== initial.featureRef) conflict();
      scope.tx.create(ref, { schemaVersion: 1, subjectUid: scope.subjectUid,
        classId: scope.classId, memberId: scope.memberId, windowStart: scope.member.joinedAt,
        windowEnd: end, featureRef: initial.featureRef, featureSchemaVersion, modelVersion,
        status: result.status, reasonCode: result.reasonCode, createdAt: FieldValue.serverTimestamp() });
    });
    // Return only a reauthorized, committed server timestamp, including on retry.
    return authorized(token, target, async scope => read(scope, (await load(scope)).doc));
  };
}

module.exports = { createEvaluator, history };
