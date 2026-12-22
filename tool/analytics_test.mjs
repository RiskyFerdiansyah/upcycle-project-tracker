import { test, after } from 'node:test';
import assert from 'node:assert/strict';
import { createHash, randomUUID } from 'node:crypto';
import { createRequire } from 'node:module';
import { db, close } from './publication_fixtures.mjs';
import { create, fixture, send, claims, grant, join, command, manage } from './education_fixtures.mjs';
import { setup } from './assignment_fixtures.mjs';
import { startService } from './engagement_local.mjs';
import { createEvaluator } from '../functions/engagement.js';
import { availability } from '../functions/analytics.js';
const require = createRequire(new URL('../functions/index.js', import.meta.url));
const { FieldValue } = require('firebase-admin/firestore');
after(close);
async function group() {
  const g = await setup();
  const { owner, classId } = g;
  const room = db.doc('classes/' + classId);
  const memberId = (await manage(owner, classId)).rows[0].id;
  return { ...g, room, target: { classId, memberId, cursor: null } };
}
const summary = g => send(g.owner, 'classAnalytics', { classId: g.classId });
const detail = g => send(g.owner, 'learnerAnalytics', g.target);
async function rejected(actor, g, expected = 403) {
  for (const [operation, data] of [['classAnalytics', { classId: g.classId }], ['learnerAnalytics', g.target]]) {
    assert.equal((await command(actor, operation, data)).status, expected, operation);
  }
}
test('class summary includes covered zeros, confirmed events and gaps, never account activity', async () => {
  const g = await group();
  const { owner, student, classId, room } = g;
  const empty = await create(owner, 'Empty studio');
  assert.deepEqual((await send(owner, 'classAnalytics', { classId: empty })).rows, []);
  const peer = await fixture('Other learner'), gap = await fixture('Unknown coverage');
  await join(peer, g.group);
  await join(gap, g.group);
  await room.collection('members').doc(gap.uid).update({ eventCoverageV1: FieldValue.delete() });
  const requestId = randomUUID(), role = 'student';
  const { challenge } = await send(student, 'viewClass', { classId, role, requestId, revision: 1 });
  const proof = createHash('sha256').update(challenge + '\n' + classId).digest('hex');
  await send(student, 'confirmObservation', { classId, role, requestId, proof });
  const result = await summary(g);
  assert.equal(result.size, 3);
  assert.deepEqual(result.rows.map(r => r.counts.class_view), [0, 1, null]);
  assert.equal(result.rows[2].coverage.class_view, 'uncovered_window');
  for (const secret of ['login', 'grade', 'label', 'subjectUid', 'sourceRef', student.uid, peer.uid]) {
    assert.equal(JSON.stringify(result).includes(secret), false);
  }
  const doc = (await db.collection('activity_logs').where('classId', '==', classId).get()).docs[0];
  await doc.ref.update({ eventVersion: 3 });
  const damaged = (await summary(g)).rows[1];
  assert.equal(damaged.counts.class_view, null);
  assert.equal(damaged.coverage.class_view, 'invalid_source');
});

test('live service separates incompatible inputs from missing coverage and reads private history without writes', async () => {
  const g = await group(), worker = await startService();
  const { owner, student, classId, room, target } = g;
  try {
    const end = (await room.get()).readTime;
    await createEvaluator(worker)(owner.token, { classId, memberId: target.memberId,
      windowEnd: [end.seconds, Math.floor(end.nanoseconds / 1000) * 1000] });
  } finally { await worker.stop(); }
  const check = await detail(g);
  assert.equal(check.current.status, 'incompatible_data');
  assert.equal(check.checks.length, 1);
  assert.equal(check.checks[0].modelVersion, 'moodle.app2.ann-initial.v1');
  assert.equal(check.learner.counts.class_view, 0);
  await room.collection('members').doc(student.uid).update({ eventCoverageV1: FieldValue.delete() });
  const next = await detail(g);
  assert.equal(next.current.status, 'insufficient_data');
  assert.deepEqual(next.checks, check.checks);
  assert.deepEqual(await availability({}, {}, async () => { throw new Error('offline'); }),
    { status: 'service_error', reasonCode: 'unavailable' });
  for (const secret of ['score', 'label', 'predictedAt', student.uid, owner.uid, 'subjectUid']) {
    assert.equal(JSON.stringify(next).includes(secret), false);
  }
  assert.equal((await db.collection('engagement_predictions').where('classId','==',classId).get()).size, 1);
  assert.equal((await db.collection('activity_logs').where('classId','==',classId).get()).size, 0);
});

test('student, unauthenticated, unrelated and dual-role teachers denied, extra fields rejected', async () => {
  const g = await group();
  const foreign = await fixture('Other educator', true);
  await rejected(null, g, 401);
  await rejected(g.student, g);
  await rejected(foreign, g);
  await join(foreign, g.group);
  await rejected(foreign, g);
  const other = await create(g.owner, 'Another class');
  assert.equal((await command(g.owner, 'learnerAnalytics', { ...g.target, classId: other })).status, 403);
  for (const extra of [{ role: 'educator' }, { subjectUid: g.student.uid }, { cursor: 'bad' }, { grade: 1 }]) {
    assert.equal((await command(g.owner, 'learnerAnalytics', { ...g.target, ...extra })).status, 400);
  }
});

test('claim and grant revocation, removed membership and archived class invalidate protected reads', async () => {
  const g = await group();
  await summary(g);
  await claims(g.owner, false);
  await rejected(g.owner, g);
  await claims(g.owner, true);
  await grant(g.student).update({ active: false });
  await rejected(g.owner, g);
  await grant(g.student).update({ active: true });
  await send(g.owner, 'remove', { classId: g.classId, memberId: g.target.memberId });
  assert.deepEqual((await summary(g)).rows, []);
  assert.equal((await command(g.owner, 'learnerAnalytics', g.target)).status, 403);
  await send(g.owner, 'archive', { classId: g.classId, revision: 1 });
  await rejected(g.owner, g);
});
