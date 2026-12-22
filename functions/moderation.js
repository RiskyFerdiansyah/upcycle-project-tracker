'use strict';

const { FieldValue } = require('firebase-admin/firestore');
const { hash } = require('./publication_media');
const { clean } = require('./publication_snapshot');

const operations = {
  reviewerAccess: [],
  reportContent: ['publicationId', 'version', 'commentId', 'revision', 'reason', 'requestId'],
  reviewQueue: ['after'],
  reviewHistory: ['after'],
  decideReport: ['reportId', 'outcome', 'note', 'requestId'],
};

// This service is invoked only from the isolated local callable. Nobody can
// create a grant via a client write, email, role label or Education claim.
async function authorize({ tx, db, uid, data }, fail) {
  if (data.operation === 'reportContent') return;
  const grant = (await tx.get(db.doc('community_reviewers/' + uid))).data();
  const allowed = grant?.active === true && grant.scope === 'synthetic-community';
  if (data.operation !== 'reviewerAccess' && !allowed) fail();
  return allowed;
}

async function run(ctx, rules) {
  const { tx, user, db, uid, data, card, reviewer } = ctx;
  const { active, page, digest, thread, owner, fail, unavailable, conflict, hideComment } = rules;
  const reports = db.collection('reports');
  const audit = db.collection('community_audit');
  const now = () => FieldValue.serverTimestamp();
  if (data.operation === 'reviewerAccess') return { allowed: reviewer };
  if (data.operation === 'reportContent') {
    const { publicationId, version, commentId, revision, reason } = data;
    const counts = thread(db, publicationId, version);
    let subjectUid;
    if (commentId) {
      const comment = (await tx.get(counts.collection('comments').doc(commentId))).data();
      if (comment?.status !== 'active' || comment.revision !== revision) conflict();
      subjectUid = comment.authorUid;
    } else {
      if (revision !== 0) conflict();
      subjectUid = (await owner(tx, db, publicationId, card)).get('uid');
    }
    if (subjectUid === user.id) fail();
    const ref = reports.doc(digest(uid, publicationId, version, commentId, revision));
    if ((await tx.get(ref)).exists) return {};
    const target = { publicationId, version, commentId, revision, reason };
    tx.create(ref, { ...target, reporterUid: uid, subjectUid, status: 'open', createdAt: now() });
    tx.create(audit.doc(digest(ref.id, 'opened')), { ...target, reportId: ref.id,
      action: 'opened', actorUid: uid, createdAt: now() });
    return {};
  }

  async function current(report) {
    const head = db.doc('publications/' + report.publicationId);
    const value = (await tx.get(head)).data();
    if (!active(value, report.version)) return null;
    if (!report.commentId) return { head, value };
    const counts = thread(db, head.id, report.version);
    const ref = counts.collection('comments').doc(report.commentId);
    const comment = (await tx.get(ref)).data();
    if (comment?.status !== 'active' || comment.revision !== report.revision ||
        comment.authorUid !== report.subjectUid) return null;
    return { head, value, ref, comment, counts };
  }
  if (data.operation === 'reviewHistory' || data.operation === 'reviewQueue') {
    const open = data.operation === 'reviewQueue';
    const { docs, next } = await page(tx, reports, data.after, open ? 'open' : 'closed');
    const rows = await Promise.all(docs.map(async doc => {
      const row = doc.data();
      const base = { id: doc.id, version: row.version, kind: row.commentId ? 'comment' : 'publication',
        reason: row.reason };
      if (!open) {
        const event = (await tx.get(audit.doc(digest(doc.id, 'decision')))).data();
        if (!event) unavailable();
        return { ...base, outcome: event.action, note: event.note, decidedAt: event.createdAt.toMillis() };
      }
      const live = await current(row);
      const eligible = row.reporterUid !== uid && row.subjectUid !== uid;
      return { ...base, eligible, ...(live ? { publicationId: row.publicationId,
        title: live.value.title, body: live.comment?.body ?? '' } : {}) };
    }));
    return { rows, next };
  }

  const ref = reports.doc(data.reportId);
  const row = (await tx.get(ref)).data();
  if (!row || row.status !== 'open') conflict();
  if (row.subjectUid === uid || row.reporterUid === uid) fail();
  const live = await current(row);
  if (data.outcome === 'remove') {
    if (!live) conflict();
    if (live.comment) {
      const totals = (await tx.get(live.counts)).data();
      hideComment(tx, live.ref, live.comment, live.counts, totals, 'removed');
    } else {
      const link = await owner(tx, db, live.head.id, live.value);
      if (row.subjectUid !== link.get('uid') || hash('creator:' + row.subjectUid) !== live.value.creatorId) conflict();
      const change = { status: 'removed', revision: live.value.revision + 1, updatedAt: now() };
      tx.update(link.ref, change);
      tx.set(live.head, { ...change, version: row.version });
    }
  }
  // No historic text or images are returned to the queue after withdrawal.
  const action = live ? data.outcome : 'stale';
  tx.update(ref, { status: 'closed', closedAt: now() });
  tx.create(audit.doc(digest(ref.id, 'decision')), { reportId: ref.id, action,
    actorUid: uid, note: clean(data.note, 240, 'note'), createdAt: now() });
  return {};
}

module.exports = { operations, authorize, run };
