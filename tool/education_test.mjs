import { test, after } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { db, close, person, base } from './publication_fixtures.mjs';
import { fixture, grant, claims, send, command, details, create, code, invite, join, manage } from './education_fixtures.mjs';

after(close);
const status = async (expected, ...args) => assert.equal((await command(...args)).status, expected);
const student = (classId) => ({ classId, role: 'student' });
const teacher = (classId) => ({ classId, role: 'educator' });
const listing = (who, role, after = null) => send(who, 'classes', { role, after });
const redeem = (who, { token }) => command(who, 'redeem', { token });
const keyRef = ({ token }) => db.doc((token.startsWith('C.') ? 'class_join_codes/' : 'class_invites/') + token.split('.')[1]);
const rest = (who, path, method = 'GET') => fetch(base + '/' + path, {
  method, headers: { Authorization: 'Bearer ' + who.token, 'Content-Type': 'application/json' },
  body: method === 'PATCH' ? JSON.stringify({ fields: {} }) : undefined,
});

test('signed-out, unregistered, inactive, self-appointed and revoked educators fail closed', async () => {
  const input = { ...details, requestId: randomUUID() };
  await status(401, null, 'create', input);
  const plain = await person('No grant');
  await status(403, plain, 'redeem', { token: 'fake' });
  const b = await fixture('Learner');
  await status(403, b, 'create', input);
  await status(400, b, 'redeem', { token: 'fake', role: 'educator' });
  const a = await fixture('Teacher', true), classId = await create(a);
  await grant(a).update({ educator: false });
  await status(403, a, 'detail', teacher(classId));
  await grant(a).update({ educator: true });
  await db.doc('users/' + a.uid).update({ accountStatus: 'disabled' });
  await status(403, a, 'create', input);
  await db.doc('users/' + a.uid).update({ accountStatus: 'active' });
  await claims(a, false);
  await status(403, a, 'archive', { classId, revision: 1 });
});

test('both enrollment modes recheck the issuer and applicant before writing any membership', async () => {
  const a = await fixture('Owner', true), b = await fixture('Applicant');
  const classId = await create(a);
  const keys = [await code(a, classId), await invite(a, classId, b)];
  const staff = db.doc('classes/' + classId + '/members/' + a.uid);
  await grant(b).update({ schemaVersion: 2 });
  for (const k of keys) assert.equal((await redeem(b, k)).status, 403);
  await grant(b).update({ schemaVersion: 1 });
  for (const [ref, revoked, restored] of [
    [grant(a), { educator: false }, { educator: true }],
    [staff, { status: 'removed' }, { status: 'active' }],
    [db.doc('users/' + a.uid), { accountStatus: 'disabled' }, { accountStatus: 'active' }],
  ]) {
    await ref.update(revoked);
    for (const k of keys) assert.equal((await redeem(b, k)).status, 400);
    await ref.update(restored);
  }
  await claims(a, false);
  for (const k of keys) {
    assert.equal((await redeem(b, k)).status, 400);
    assert.equal((await keyRef(k).get()).get('uses'), 0);
  }
  assert.equal((await listing(b, 'student')).rows.length, 0);
  assert.equal((await grant(b).get()).get('learningCount'), 0);
  assert.equal((await staff.parent.get()).size, 1);
  assert.equal((await db.doc('classes/' + classId).get()).get('studentCount'), 0);
});

test('class validation, replay, stale revisions, owner-only changes and unused deletion', async () => {
  const a = await fixture('Mai', true), b = await fixture('Li', true);
  const data = { ...details, requestId: randomUUID() };
  for (const extra of [{ ownerUid: b.uid }, { name: ' ' }, { coverPath: 'https://example.test' }, { status: 'active' }])
    await status(400, a, 'create', { ...data, ...extra });
  const { id: classId } = await send(a, 'create', data);
  assert.equal((await send(a, 'create', data)).id, classId);
  const edit = { ...details, classId, revision: 1, name: 'New name' };
  await status(403, b, 'edit', edit);
  await send(a, 'edit', edit);
  await status(409, a, 'edit', edit);
  assert.equal((await send(a, 'detail', teacher(classId))).name, edit.name);
  await send(a, 'delete', { classId, revision: 2 });
  assert.equal((await listing(a, 'educator')).rows.length, 0);
  await status(403, a, 'detail', teacher(classId));
  assert.equal((await db.collection('classes/' + classId + '/members').get()).size, 0);
});

test('parallel duplicate and last-use contenders consume exactly two code seats', async () => {
  const a = await fixture('Sam', true), b = await fixture('Lee'), c = await fixture('Ari'), d = await fixture('Jan');
  const classId = await create(a);
  const issue = { classId, requestId: randomUUID(), days: 3, maxUses: 2 };
  for (const extra of [{ days: 0 }, { maxUses: 1 }, { days: 91 }, { maxUses: 2.1 }])
    await status(400, a, 'issueCode', { ...issue, ...extra });
  const key = await send(a, 'issueCode', issue);
  await status(409, a, 'issueCode', issue);
  assert.equal((await redeem(a, key)).status, 400);
  assert.equal((await redeem(b, { token: key.token.slice(0, -3) + (key.token.endsWith('aaa') ? 'bbb' : 'aaa') })).status, 400);
  await status(403, a, 'delete', { classId, revision: 1 });
  const compete = async (x, y) => (await Promise.all([redeem(x, key), redeem(y, key)])).map(r => r.status).sort();
  assert.deepEqual(await compete(b, b), [200, 409]);
  assert.deepEqual(await compete(c, d), [200, 400]);
  const entry = (await keyRef(key).get()).data();
  assert.equal(entry.uses, 2);
  assert.equal(entry.status, 'exhausted');
  assert.equal((await manage(a, classId)).rows.length, 2);
  assert.equal((await grant(b).get()).get('learningCount'), 1);
  const events = (await db.collection('education_audit').where('classId', '==', classId).get()).docs.map(doc => doc.data());
  assert.equal(events.filter(e => e.action === 'redeem').length, 2);
  assert.ok(!JSON.stringify([events, entry]).includes(key.token));
});

test('recipient binding, seven days, concurrent invitation use and no replay', async () => {
  const a = await fixture('Aina', true), b = await fixture('Ben'), c = await fixture('Cal');
  const classId = await create(a), key = await invite(a, classId, b);
  assert.ok(Math.abs(key.expiresAt - Date.now() - 604800000) < 30000);
  assert.equal((await redeem(c, key)).status, 400);
  const results = await Promise.all([redeem(b, key), redeem(b, key)]);
  assert.deepEqual(results.map(r => r.status).sort(), [200, 400]);
  const row = (await keyRef(key).get()).data();
  assert.equal(row.uses, 1);
  assert.equal(row.status, 'redeemed');
  assert.ok(row.redeemedAt);
  assert.equal((await redeem(b, key)).status, 400);
  assert.equal((await manage(a, classId, 'invitation')).rows[0].name, 'Ben');
});

test('both modes reject expired and revoked credentials and foreign revocation', async () => {
  const a = await fixture('One', true), b = await fixture('Two', true), c = await fixture('Student');
  const classId = await create(a), other = await create(b);
  for (const kind of ['code', 'invitation']) {
    const issue = () => kind === 'code' ? code(a, classId) : invite(a, classId, c);
    const expired = await issue();
    await keyRef(expired).update({ expiresAt: new Date(1) });
    assert.equal((await redeem(c, expired)).status, 400);
    const revoked = await issue(), id = keyRef(revoked).id;
    await status(403, b, 'revoke', { classId: other, id, kind });
    await send(a, 'revoke', { classId, id, kind });
    assert.equal((await redeem(c, revoked)).status, 400);
    assert.equal((await keyRef(revoked).get()).get('uses'), 0);
  }
  assert.equal((await listing(c, 'student')).rows.length, 0);
});

test('dual role, multiple classes, removal, blocked rejoin, and cross-class isolation', async () => {
  const a = await fixture('One', true), b = await fixture('Dual', true), c = await fixture('Other', true);
  const first = await create(a), second = await create(c), own = await create(b);
  const key = await code(a, first);
  await join(b, key);
  await join(b, await invite(c, second, b));
  assert.equal((await listing(b, 'student')).rows.length, 2);
  assert.deepEqual((await listing(b, 'educator')).rows.map(r => r.id), [own]);
  for (const [op, params] of [['detail', teacher(first)], ['detail', student(own)],
    ['manage', { classId: first, kind: 'roster', after: null }], ['archive', { classId: first, revision: 1 }],
    ['issueCode', { classId: first, maxUses: 5, days: 1, requestId: randomUUID() }]]) await status(403, b, op, params);
  await status(403, c, 'detail', student(first));
  const detail = await send(b, 'detail', student(first));
  for (const privateField of ['studentCount', 'ownerUid', 'members', 'canDelete']) assert.ok(!(privateField in detail));
  const memberId = (await manage(a, first)).rows[0].id;
  await status(403, c, 'remove', { classId: second, memberId });
  await send(a, 'remove', { classId: first, memberId });
  await status(403, b, 'detail', student(first));
  assert.equal((await redeem(b, key)).status, 400);
  assert.equal((await keyRef(key).get()).get('uses'), 1);
  assert.equal((await grant(b).get()).get('learningCount'), 1);
  assert.equal((await listing(b, 'student')).rows[0].id, second);
  assert.equal((await manage(a, first)).rows.length, 0);
});

test('archived history remains scoped, read-only and closed to new members', async () => {
  const a = await fixture('Class owner', true), b = await fixture('Member'), c = await fixture('Outsider');
  const classId = await create(a), key = await code(a, classId), one = await invite(a, classId, c);
  await join(b, key);
  await send(a, 'archive', { classId, revision: 1 });
  assert.equal((await send(b, 'detail', student(classId))).status, 'archived');
  assert.equal((await listing(a, 'educator')).rows[0].status, 'archived');
  assert.equal((await manage(a, classId, 'code')).rows[0].status, 'archived');
  await status(403, c, 'detail', student(classId));
  for (const token of [key, one]) assert.equal((await redeem(c, token)).status, 400);
  await status(400, a, 'edit', { ...details, classId, revision: 2 });
  await status(400, a, 'issueCode', { classId, days: 3, maxUses: 5, requestId: randomUUID() });
  await grant(b).update({ active: false });
  await status(403, b, 'detail', student(classId));
});

test('failed attempts count against a per-account window without blocking peers', async () => {
  const b = await fixture('Limited'), c = await fixture('Peer');
  for (let i = 0; i < 10; i++) await status(400, b, 'redeem', { token: 'invalid' });
  await status(429, b, 'redeem', { token: 'invalid' });
  await status(400, c, 'redeem', { token: 'invalid' });
});

test('Rules deny direct grants, membership, codes, audit, logs, predictions and collection scans', async () => {
  // Other serial suites may have written legitimate synthetic events already.
  // Compare IDs and versions to detect inserts, edits and deletes by this case.
  const logVersions = async () => (await db.collection('activity_logs').select().get())
    .docs.map(row => [row.id, row.updateTime.seconds, row.updateTime.nanoseconds]);
  const before = await logVersions();
  const a = await fixture('Teacher', true), b = await fixture('Sam');
  const id = await create(a), key = await code(a, id);
  await join(b, key);
  assert.equal((await rest(b, grant(b).path)).status, 200);
  for (const path of [grant(a).path, grant(b).path + '/student/' + id, 'classes/' + id,
    'classes/' + id + '/members/' + b.uid, keyRef(key).path, 'class_invites/fake', 'education_audit/fake',
    'activity_logs/fake', 'engagement_predictions/fake', 'education_limits/fake', 'education_commands/fake']) {
    for (const method of ['GET', 'PATCH', 'DELETE']) assert.equal((await rest(b, path, method)).status, 403);
  }
  for (const path of ['education_access', 'classes', 'classes/' + id + '/members'])
    assert.equal((await rest(a, path)).status, 403);
  assert.equal((await rest(b, grant(b).path, 'PATCH')).status, 403);
  assert.deepEqual(await logVersions(), before);
});

test('class cursor pages are stable, bounded and owner scoped', async () => {
  const a = await fixture('Many', true);
  for (let i = 0; i < 13; i++) await create(a, 'Workshop ' + i);
  const first = await listing(a, 'educator'), next = await listing(a, 'educator', first.next);
  assert.equal(first.rows.length, 12);
  assert.equal(next.rows.length, 1);
  assert.equal(new Set([...first.rows, ...next.rows].map(row => row.id)).size, 13);
  assert.equal(next.next, null);
});
