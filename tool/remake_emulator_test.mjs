import assert from 'node:assert/strict';
import { after, before, test } from 'node:test';
import { randomUUID } from 'node:crypto';
import { base, person, fixture, publish, db, call, ok, close } from './publication_fixtures.mjs';

let a, b;
before(async () => { a = await person('Original maker'); b = await person('New maker'); });
after(close);
const invoke = (user, data) => call(user?.token, data);
const run = (user, data) => call(user.token, data, 'privateProjectStructure');
const command = ({publicationId, version}) => ({operation: 'recreate', publicationId, version});
const direct = (user, path, method = 'GET', body) => fetch(base + '/' + path, {
  method, headers: { Authorization: 'Bearer ' + user.token, 'Content-Type': 'application/json' },
  body: body && JSON.stringify(body),
});
const archive = async f => ok(await invoke(a, { operation: 'archive', projectId: f.ref.id,
  revision: 1, requestId: randomUUID(), publicationRevision: 1 }));

test('concurrent recreate converges on one scoped private draft with fresh rows and frozen lineage', async () => {
  const f = await fixture(a);
  const data = command(await publish(f));
  const replies = await Promise.all([invoke(b, data), invoke(b, data)]);
  const results = replies.map(ok);
  assert.deepEqual(results.map(x => x.created).sort(), [false, true]);
  const { projectId } = results[0];
  assert.equal(results[1].projectId, projectId);
  const path = 'projects/' + projectId;
  const copy = (await db.doc(path).get()).data();
  const head = (await db.doc('publications/' + data.publicationId).get()).data();
  assert.deepEqual(copy.source, { publicationId: data.publicationId, version: 1, title: head.title,
    creatorName: 'Original maker', creatorId: head.creatorId });
  assert.equal(copy.ownerUid, b.uid);
  assert.equal(copy.origin, 'remake');
  assert.equal(copy.progressStatus, 'not_started');
  assert.equal(copy.completedSteps, 0);
  assert.equal(copy.totalSteps, 2);
  assert.equal(copy.structureCount, 4);
  assert.ok(!JSON.stringify(copy).includes(a.uid));
  assert.doesNotMatch(JSON.stringify(copy), /PRIVATE|mediaId|private\/|publishedAt|publicationRevision/);
  assert.equal((await db.doc('publication_links/' + projectId).get()).exists, false);
  const read = { operation: 'read', projectId, revision: 1 };
  const content = ok(await run(b, read));
  assert.equal(content.materials[0].name, 'Clean tins');
  assert.equal(content.tools[0].name, 'Paintbrush');
  assert.equal(content.steps[1].title, 'Add the plants');
  assert.ok(content.steps.every(step => !step.isChecked && step.isRequired));
  assert.equal((await run(a, read)).status, 403);
  assert.equal((await direct(a, path)).status, 403);
  assert.equal((await direct(b, path, 'PATCH', {fields: {origin: {stringValue:'original'}}})).status, 403);
  assert.equal((await direct(b, path, 'DELETE')).status, 403);
  assert.equal((await run(b, { ...read, operation:'delete' })).status, 403);
  assert.equal((await run(b, { ...read, operation:'complete' })).status, 400);
  ok(await run(b, { ...read, operation:'save', draft:{title:'My independent project', description:'A new idea'} }));
  assert.equal((await run(b, { ...read, operation:'save', draft:{title:'stale', description:''} })).status, 409);
  assert.equal(ok(await invoke(b, data)).created, false);
  assert.equal((await db.doc(path).get()).data().title, 'My independent project');
  assert.equal((await f.ref.get()).data().title, head.title);
  assert.equal((await db.doc('publications/' + data.publicationId).get()).data().title, head.title);
  await archive(f);
  assert.equal((await invoke(b, data)).status, 404);
  for (const [i, step] of content.steps.entries()) {
    ok(await run(b, {operation:'check', projectId, revision:i + 2, stepId:step.id, checked:true}));
  }
  ok(await run(b, {operation:'complete', projectId, revision:4}));
  ok(await run(b, {operation:'reopen', projectId, revision:5}));
  assert.deepEqual((await db.doc(path).get()).data().source, copy.source);
  await f.ref.update({revision:3});
  f.input.revision=3;
  const next = command(await publish(f));
  assert.equal(next.version, 2);
  assert.equal((await invoke(b, data)).status, 404);
  assert.notEqual(ok(await invoke(b, next)).projectId, projectId);
});

test('missing, forged, unsigned, inactive and stale remake requests fail closed', async () => {
  const f = await fixture(a);
  const input = command(await publish(f));
  assert.equal((await invoke(null,input)).status,401);
  assert.equal((await invoke(b,{...input, ownerUid:a.uid})).status,400);
  assert.equal((await invoke(b,{...input, creatorId:'fake'})).status,400);
  assert.equal((await invoke(b,{...input, version:2})).status,404);
  assert.equal((await invoke(b,{...input, publicationId:'a'.repeat(20)})).status,404);
  await db.doc('users/' + b.uid).update({accountStatus:'inactive'});
  assert.equal((await invoke(b,input)).status,403);
  await db.doc('users/' + b.uid).update({accountStatus:'active'});
  await db.doc('publications/' + input.publicationId + '/versions/1/chunks/0').update({rows:[]});
  assert.equal((await invoke(b,input)).status,404);
});

test('archive and recreate serialize, archived version stays closed',async () => {
  const f = await fixture(a);
  const data = command(await publish(f));
  const [reply] = await Promise.all([invoke(b,data), archive(f)]);
  assert.ok([200,404,409].includes(reply.status));
  assert.equal((await invoke(b,data)).status,404);
  if (reply.status === 200) assert.equal((await db.doc('projects/' + reply.result.projectId).get()).data().source.version,1);
});

test('ten snapshot chunks become 240 independently managed child documents',async () => {
  const data = command(await publish(await fixture(a, 0, {count:240, maximum:true})));
  const {projectId} = ok(await invoke(b,data));
  const content = ok(await run(b,{operation:'read',projectId,revision:1}));
  assert.equal(content.steps.length,239);
  assert.ok(content.steps.every(step => !step.isChecked));
});
