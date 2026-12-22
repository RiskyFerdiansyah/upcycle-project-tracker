import { test, before, after } from 'node:test';
import assert from 'node:assert/strict';
import { createHash, createHmac, randomBytes, randomUUID } from 'node:crypto';
import { createServer } from 'node:http';
import { once } from 'node:events';
import { createRequire } from 'node:module';
import { execFile } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { db, close, base } from './publication_fixtures.mjs';
import { fixture, create, join, code, send, claims, grant, manage } from './education_fixtures.mjs';
import { setup } from './assignment_fixtures.mjs';
import { startService } from './engagement_local.mjs';

const require = createRequire(new URL('../functions/index.js', import.meta.url));
const { createEvaluator, history } = require('../functions/engagement');
const { FieldValue } = require('firebase-admin/firestore');
const { getAuth } = require('firebase-admin/auth');
const records = db.collection('engagement_predictions');
let server, evaluate;
before(async () => {
  server = await startService();
  evaluate = createEvaluator(server);
});
after(async () => {
  await server?.stop();
  await close();
});

const period = async g => {
  const end = (await g.room.get()).readTime;
  return { ...g.target, windowEnd: [end.seconds, Math.floor(end.nanoseconds / 1000) * 1000] };
};
async function group() {
  const { owner, student, classId } = await setup();
  const room = db.doc('classes/' + classId);
  const member = room.collection('members').doc(student.uid);
  const memberId = (await manage(owner, classId)).rows[0].id;
  const target = { classId, memberId };
  return { owner, student, classId, target, room, member, list: { ...target, after: null },
    count: async () => (await records.where('classId', '==', classId).get()).size };
}
async function view(g) {
  const requestId = randomUUID(), classId = g.classId, role = 'student';
  const { challenge } = await send(g.student, 'viewClass', { role, classId, requestId, revision: 1 });
  const proof = createHash('sha256').update(challenge + '\n' + classId).digest('hex');
  await send(g.student, 'confirmObservation', { role, classId, requestId, proof });
}
async function denied(g, token, target = g.target) {
  const window = await period(g);
  await assert.rejects(evaluate(token, { ...window, ...target }), /access denied/);
  await assert.rejects(history(token, { ...target, after: null }), /access denied/);
}

test('local guard, strict target, server versions and closed observation window', async () => {
  const g = await group(), token = g.owner.token, request = await period(g);
  const project = process.env.GCLOUD_PROJECT;
  try {
    process.env.GCLOUD_PROJECT = 'wrong-project';
    assert.throws(() => createEvaluator(server), /unavailable/);
    await assert.rejects(history(token, g.list), /unavailable/);
  } finally {
    process.env.GCLOUD_PROJECT = project;
  }
  for (const extra of [{ subjectUid: g.student.uid }, { features: {} }, { modelVersion: 'other' },
    { role: 'educator' }, { classId: 'x/y' }, { memberId: [] }, { windowEnd: [0, 0] },
    { windowEnd: [200, 1] }, { windowEnd: [true, 0] }, { windowEnd: [253402300799, 0] }]) {
    await assert.rejects(evaluate(token, { ...request, ...extra }), /Invalid engagement request/);
  }
  await assert.rejects(history(token, { ...g.list, after: '..' }), /Invalid/);
  assert.deepEqual(await history(token, g.list), { rows: [], next: null });
  assert.equal(await g.count(), 0);
});

test('real class occurrence gives incompatible units, concurrent retry preserves one committed record', async () => {
  const g = await group(), token = g.owner.token;
  await view(g);
  const request = await period(g);
  const [one, two] = await Promise.all([evaluate(token, request), evaluate(token, request)]);
  assert.deepEqual(one, two);
  assert.equal(one.status, 'incompatible_data');
  assert.equal(one.reasonCode, 'native_units');
  assert.equal(one.modelVersion, 'moodle.app2.ann-initial.v1');
  assert.equal(one.featureSchemaVersion, 'upcycle.descriptive.v1');
  assert.deepEqual(one.windowEnd, request.windowEnd);
  const stored = (await records.doc(one.requestId).get()).data();
  assert.equal(stored.classId, g.classId);
  assert.equal(stored.subjectUid, g.student.uid);
  assert.ok(stored.windowStart.isEqual((await g.member.get()).get('joinedAt')));
  assert.deepEqual(one.createdAt, [stored.createdAt.seconds, stored.createdAt.nanoseconds]);
  for (const k of ['label', 'predictedAt', 'score', 'features', 'counts', 'probability']) {
    assert.ok(!(k in stored) && !(k in one));
  }
  assert.ok(!('subjectUid' in one) && !('featureRef' in one));
  assert.deepEqual(await createEvaluator({ ...server, key: randomBytes(32) })(token, request), one);
  assert.equal(await g.count(), 1);
  assert.deepEqual(await history(token, g.list), { rows: [one], next: null });
  for (let i = 2; i <= 3; i++) {
    const later = await period(g);
    const [a, b] = await Promise.all([evaluate(token, later), evaluate(token, later)]);
    assert.deepEqual(a, b);
    assert.equal(await g.count(), i);
  }
});

test('missing marker, corrupt occurrence and overflow stay separate from covered zero', async () => {
  const g = await group(), token = g.owner.token;
  const next = async () => evaluate(token, await period(g));
  assert.equal((await next()).reasonCode, 'native_units');
  const marker = (await g.member.get()).get('eventCoverageV1');
  await g.member.update({ eventCoverageV1: FieldValue.delete() });
  const gap = await next();
  assert.equal(gap.status, 'insufficient_data');
  assert.equal(gap.reasonCode, 'coverage_gap');
  await g.member.update({ eventCoverageV1: marker });
  await view(g);
  const row = (await db.collection('activity_logs').where('classId', '==', g.classId).get()).docs[0];
  await row.ref.update({ eventVersion: 2 });
  assert.equal((await next()).reasonCode, 'source_integrity');
  const batch = db.batch();
  for (let i = 0; i < 200; i++) batch.create(db.collection('activity_logs').doc(),
    { subjectUid: g.student.uid, classId: g.classId });
  await batch.commit();
  assert.equal((await next()).status, 'insufficient_data');
  assert.deepEqual((await history(token, g.list)).rows.map(r => r.reasonCode),
    ['coverage_gap', 'source_integrity', 'coverage_gap', 'native_units']);
});

test('paged private history retains distinct windows, scoped cursor and immutable metadata', async () => {
  const g = await group(), token = g.owner.token, writes = [];
  for (let i = 0; i < 13; i++) writes.unshift(await evaluate(token, await period(g)));
  const first = await history(token, g.list);
  assert.deepEqual(first.rows, writes.slice(0, 12));
  const page = { ...g.list, after: first.next };
  assert.deepEqual(await history(token, page), { rows: [writes[12]], next: null });
  const second = await create(g.owner, 'Other');
  await join(g.student, await code(g.owner, second));
  const memberId = (await manage(g.owner, second)).rows[0].id;
  const other = { classId: second, memberId };
  assert.deepEqual((await history(token, { ...other, after: null })).rows, []);
  await assert.rejects(history(token, { ...other, after: first.next }), /history unavailable/);
  await denied(g, token, { classId: second, memberId: g.target.memberId });
  await records.doc(writes[0].requestId).update({ modelVersion: 'unknown' });
  await assert.rejects(history(token, g.list), /history unavailable/);
  await assert.rejects(evaluate(token, { ...g.target, windowEnd: writes[0].windowEnd }), /history unavailable/);
  await send(g.owner, 'remove', g.target);
  await assert.rejects(history(token, page), /access denied/);
  await denied(g, token);
});

test('anonymous, learner, foreign owner and dual-role learner cannot run or read checks', async () => {
  const g = await group();
  await evaluate(g.owner.token, await period(g));
  const foreign = await fixture('Other educator', true);
  await create(foreign);
  for (const token of [undefined, 'invalid', g.student.token, foreign.token]) await denied(g, token);
  const dual = await fixture('Learner here', true);
  await join(dual, await code(g.owner, g.classId));
  const memberId = (await g.room.collection('members').doc(dual.uid).get()).get('memberId');
  await denied(g, dual.token, { classId: g.classId, memberId });
  assert.equal(await g.count(), 1);
});

test('live claims, grants, profile, staff membership, disabled learner and archive gate every access', async () => {
  const g = await group(), token = g.owner.token;
  const request = await period(g);
  await evaluate(token, request);
  await claims(g.owner, false);
  await denied(g, token);
  await assert.rejects(evaluate(token, request), /access denied/);
  await claims(g.owner, true);
  for (const [ref, key, value] of [
    [grant(g.owner), 'educator', false], [grant(g.student), 'active', false],
    [db.doc('users/' + g.owner.uid), 'accountStatus', 'inactive'],
    [g.room.collection('members').doc(g.owner.uid), 'status', 'removed'],
    [g.member, 'classId', 'misbound'],
  ]) {
    const prior = (await ref.get()).get(key);
    await ref.update({ [key]: value });
    await denied(g, token);
    await ref.update({ [key]: prior });
  }
  await getAuth().updateUser(g.student.uid, { disabled: true });
  await denied(g, token);
  await getAuth().updateUser(g.student.uid, { disabled: false });
  await send(g.owner, 'archive', { classId: g.classId, revision: 1 });
  await denied(g, token);
  assert.equal(await g.count(), 1);
});

test('Firestore Rules block direct get, list, collection group, create, edit and delete', async () => {
  const g = await group();
  const saved = await evaluate(g.owner.token, await period(g));
  const collection = base + '/engagement_predictions';
  const path = collection + '/' + saved.requestId;
  for (const who of [g.student, g.owner]) {
    const headers = { Authorization: 'Bearer ' + who.token, 'Content-Type': 'application/json' };
    for (const [url, method, body] of [[path, 'GET'], [collection, 'GET'],
      [base + ':runQuery', 'POST', { structuredQuery: { from: [
        { collectionId: 'engagement_predictions', allDescendants: true }] } }],
      [collection + '/invented', 'PATCH', { fields: {} }],
      [path, 'PATCH', { fields: {} }], [path, 'DELETE']]) {
      const response = await fetch(url, { headers, method, body: JSON.stringify(body) });
      assert.equal(response.status, 403, method);
    }
  }
  assert.equal(await g.count(), 1);
});

// Only the transport is substituted. The real server still evaluates every signed success.
async function intercept(change, run, timeoutMs = 2500) {
  const proxy = createServer(async (req, res) => {
    try {
      let body = '';
      for await (const chunk of req) body += chunk;
      if (change === 'timeout') return;
      if (change === 'disconnect') return res.destroy();
      if (change === 'unavailable') return res.writeHead(503).end();
      const auth = req.headers['x-service-auth'];
      const live = await fetch('http://127.0.0.1:' + server.port + req.url, {
        method: 'POST', body, headers: { 'Content-Type': 'application/json', 'X-Service-Auth': auth },
      });
      const result = await live.json();
      const output = change === 'bad-proof' ? result : await change(result, JSON.parse(body));
      const raw = JSON.stringify(output);
      const proof = createHmac('sha256', server.key).update('response\n' + auth.split('.')[1] + '\n' + raw).digest('hex');
      res.writeHead(200, { 'Content-Type': 'application/json',
        'X-Service-Proof': change === 'bad-proof' ? '0'.repeat(64) : proof });
      res.end(raw);
    } catch {
      res.destroy();
    }
  });
  proxy.listen(0, '127.0.0.1');
  await once(proxy, 'listening');
  try {
    await run(createEvaluator({ ...server, port: proxy.address().port, timeoutMs }));
  } finally {
    proxy.closeAllConnections();
    proxy.close();
  }
}

test('bad service key, timeout, misbound or unsafe signed responses write nothing, clean retry succeeds', async () => {
  const g = await group(), token = g.owner.token, request = await period(g);
  const fails = check => assert.rejects(check(token, request), /service unavailable/);
  await fails(createEvaluator({ ...server, key: randomBytes(32) }));
  await intercept('timeout', fails, 100);
  for (const failure of ['disconnect', 'unavailable', 'bad-proof']) await intercept(failure, fails);
  for (const change of [{ requestId: '0'.repeat(64) }, { modelVersion: 'unknown' },
    { featureSchemaVersion: 'unknown' }, { status: 'predicted' }, { label: null },
    { status: 'insufficient_data', reasonCode: 'coverage_gap' }]) {
    await intercept(result => ({ ...result, ...change }), fails);
  }
  assert.equal(await g.count(), 0);
  assert.equal((await evaluate(token, request)).status, 'incompatible_data');
  assert.equal(await g.count(), 1);
});

test('source drift and mid-flight educator revocation abort persistence', async () => {
  const g = await group(), token = g.owner.token;
  let checked = false;
  await intercept(async (result, input) => {
    assert.equal(JSON.stringify(input).includes(g.student.uid), false);
    assert.equal(JSON.stringify(input).includes(g.classId), false);
    assert.equal(Object.hasOwn(input.features.counts, 'login'), false);
    checked = true;
    await g.member.update({ eventCoverageV1: FieldValue.delete() });
    return result;
  }, async check => assert.rejects(check(token, await period(g)), /history unavailable/));
  assert.ok(checked);
  await intercept(async result => {
    await grant(g.owner).update({ active: false });
    return result;
  }, async check => assert.rejects(check(token, await period(g)), /access denied/));
  assert.equal(await g.count(), 0);
});

test('fresh backend reads committed history after service shutdown, new job fails closed', async () => {
  const g = await group(), token = g.owner.token;
  const saved = await evaluate(token, await period(g));
  await server.stop();
  server = null;
  await assert.rejects(evaluate(token, await period(g)), /service unavailable/);
  const path = fileURLToPath(new URL('./engagement_readback.mjs', import.meta.url));
  const readback = await new Promise((resolve, reject) => {
    const child = execFile(process.execPath, [path], { windowsHide: true, timeout: 20000 },
      (error, stdout) => error ? reject(new Error('Readback failed')) : resolve(stdout));
    child.stdin.on('error', reject);
    child.stdin.end(JSON.stringify({ token, request: g.list }));
  });
  assert.deepEqual(JSON.parse(readback), { rows: [saved], next: null });
  assert.equal(await g.count(), 1);
});
