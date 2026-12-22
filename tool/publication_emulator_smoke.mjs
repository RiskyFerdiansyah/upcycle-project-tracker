import assert from 'node:assert/strict';
import { after, before, test } from 'node:test';
import { randomUUID } from 'node:crypto';
import { createRequire } from 'node:module';
import { person, fixture, call, ok, publish, requestFor, db, base, close } from './publication_fixtures.mjs';
const require = createRequire(new URL('../functions/index.js', import.meta.url));
const { budget, MAX_BYTES } = require('./publication_snapshot');
const sharp = require('sharp');
let owner, reader;
before(async () => {
  owner = await person('Maya Tan');
  reader = await person('Kai Lim');
});
after(close);
const read = (token, { publicationId, version }, slot) => call(token, slot ?
  { operation: 'image', publicationId, version, slot } : { operation: 'detail', publicationId, version });
test('legacy completed snapshot has safe attribution, ordered tutorial and stripped copies', async () => {
  const f = await fixture(owner);
  const reply = await publish(f);
  const head = (await db.doc('publications/' + reply.publicationId).get()).data();
  const tutorial = ok(await read(reader.token, reply));
  assert.equal(head.creatorDisplayName, 'Maya Tan');
  assert.equal(tutorial.rows[2].title, 'Prepare the tins');
  assert.doesNotMatch(JSON.stringify({ head, tutorial }), /PRIVATE|authorUid|ownerUid|projects\/|private\/|@|isChecked|mediaId|sourceRevision/);
  assert.ok(!JSON.stringify(head).includes(owner.uid));
  for (const slot of ['cover', 'result', 'thumbnail']) {
    const bytes = Buffer.from(ok(await read(reader.token, reply, slot)).jpeg, 'base64');
    const info = await sharp(bytes).metadata();
    assert.equal(info.format, 'jpeg');
    assert.equal(info.exif, undefined);
    if (slot === 'thumbnail') assert.ok(info.width <= 600);
  }
});

test('no implicit publication, signed-out, foreign and ungranted owners denied', async () => {
  const f = await fixture(owner);
  assert.equal((await call(null, f.input)).status, 401);
  assert.equal((await call(reader.token, f.input)).status, 403);
  assert.equal((await call(owner.token, { ...f.input, revision: 2 })).status, 409);
  for (const changes of [{ result: false }, { difficulty: 'Unknown' }, { categoryId: 'Other/invalid' },
    { creatorDisplayName: 'forged' }, { classId: 'class' }]) {
    assert.equal((await call(owner.token, { ...f.input, ...changes })).status, 400);
  }
  await f.ref.update({ ownerUid: reader.uid });
  assert.equal((await call(owner.token, f.input)).status, 403);
  await f.ref.update({ ownerUid: owner.uid });
  await db.doc('publication_fixtures/' + f.ref.id).delete();
  assert.equal((await call(owner.token, f.input)).status, 403);
  assert.ok(!(await db.doc('publication_links/' + f.ref.id).get()).exists);
});

test('authoritative completion, relationship and public-text checks fail closed', async () => {
  const f = await fixture(owner);
  const original = (await f.ref.get()).data();
  for (const patch of [
    { progressStatus: 'in_progress' }, { totalSteps: 0 }, { completedSteps: 1 }, { classId: 'private' },
    { assignmentId: 'private' }, { origin: 'remake' }, { structureVersion: 3 },
    { tutorial: { ...original.tutorial, checked: ['one'] } },
    { tutorial: { ...original.tutorial, required: ['one', 'one'] } },
    { description: ' ' }, { title: 'x@example.test' }, { description: 'private/uid/projects/id' },
    { materials: [] }, { title: 'x'.repeat(161) },
  ]) {
    await f.ref.set({ ...original, ...patch });
    assert.equal((await call(owner.token, f.input)).status, 400, Object.keys(patch)[0]);
  }
  assert.ok(!(await db.doc('publication_links/' + f.ref.id).get()).exists);
});

test('duplicate requests converge, distinct concurrent requests cannot both commit', async () => {
  const f = await fixture(owner);
  const request = await requestFor(f);
  const competing = await Promise.all([request, { ...request, requestId: randomUUID() }].map(data => call(owner.token, data)));
  assert.deepEqual(competing.map(r => r.status).sort(), [200, 409]);
  const success = competing.find(r => r.status === 200).result;
  const receipt = await db.collection('publication_requests').where('result.publicationId', '==', success.publicationId).limit(2).get();
  assert.equal(receipt.size, 1);
  const g = await fixture(owner);
  const duplicate = await requestFor(g);
  const first = ok(await call(owner.token, duplicate));
  assert.deepEqual(ok(await call(owner.token, duplicate)), first);
  assert.equal((await call(owner.token, { ...duplicate, difficulty: 'Hard' })).status, 409);
  assert.equal((await call(owner.token, { ...duplicate, requestId: randomUUID() })).status, 409);
});

test('reopen racing publication serializes against the same authoritative revision', async () => {
  const f = await fixture(owner, 0, { count: 18 });
  const request = await requestFor(f);
  const [reopened, reply] = await Promise.all([
    call(owner.token, { operation: 'reopen', projectId: f.ref.id, revision: 1 }, 'privateProjectStructure'),
    call(owner.token, request),
  ]);
  ok(reopened);
  assert.ok([200, 409].includes(reply.status));
  const link = (await db.doc('publication_links/' + f.ref.id).get()).data();
  if (reply.status === 200) assert.equal(link.sourceRevision, 1);
  else assert.equal(link, undefined);
  assert.equal((await call(owner.token, { ...f.input, revision: 2 })).status, link ? 409 : 400);
});

test('private edits and photo retirement leave immutable content, archive revokes links, fresh version retains lineage', async () => {
  const f = await fixture(owner);
  const first = await publish(f);
  const ref = db.doc('publications/' + first.publicationId);
  const history = ref.collection('versions').doc('1');
  const saved = (await history.get()).data();
  const cover = ok(await read(reader.token, first, 'cover'));
  const { link } = f.files.cover;
  await link.delete();
  await f.ref.update({ revision: 2, progressStatus: 'in_progress', title: 'Changed privately' });
  assert.equal((await ref.get()).data().title, 'Tin can succulent garden');
  assert.deepEqual(ok(await read(reader.token, first, 'cover')), cover);
  const archive = { operation: 'archive', revision: 2, projectId: f.ref.id, publicationRevision: 1, requestId: randomUUID() };
  assert.equal((await call(reader.token, archive)).status, 403);
  assert.equal((await call(owner.token, { ...archive, publicationRevision: 0 })).status, 409);
  const archived = ok(await call(owner.token, archive));
  assert.deepEqual(ok(await call(owner.token, archive)), archived);
  assert.equal((await get(reader.token, ref.path)).status, 403);
  assert.equal((await read(reader.token, first)).status, 404);
  assert.equal((await read(reader.token, first, 'cover')).status, 404);
  assert.ok((await db.doc('publication_links/' + f.ref.id).get()).exists);
  await link.set({ schemaVersion: 1, revision: 2, mediaId: f.files.cover.ticket.id });
  await f.ref.update({ revision: 3, progressStatus: 'completed' });
  f.input.revision = 3;
  const next = await publish(f);
  assert.equal(next.publicationId, first.publicationId);
  assert.equal(next.version, 2);
  assert.equal((await ref.get()).data().creatorId, saved.card.creatorId);
  assert.equal((await ref.get()).data().title, 'Changed privately');
  assert.deepEqual((await history.get()).data(), saved);
  assert.equal((await read(reader.token, first, 'result')).status, 404);
  ok(await read(reader.token, next));
  ok(await call(owner.token, { ...archive, revision: 3, publicationRevision: 3, requestId: randomUUID() }));
  assert.equal((await call(owner.token, f.input)).status, 409);
});

test('stale selections, wrong tickets, undecodable and oversized images cannot publish', async () => {
  const f = await fixture(owner);
  const { link, bytes, file, ticket } = f.files.result;
  const request = await requestFor(f);
  await link.update({ revision: 2 });
  assert.equal((await call(owner.token, request)).status, 409);
  const retry = await requestFor(f);
  await file.save(bytes, { resumable: false, contentType: 'image/jpeg' });
  assert.equal((await call(owner.token, retry)).status, 409);
  await ticket.update({ slot: 'cover' });
  assert.equal((await call(owner.token, f.input)).status, 400);
  const huge = await sharp({ create: { width: 4097, height: 2, channels: 3, background: 'green' } }).jpeg().toBuffer();
  const png = await sharp(bytes).png().toBuffer();
  for (const invalid of [Buffer.alloc(20), huge, png]) {
    await ticket.update({ slot: 'result', byteCount: invalid.length });
    await file.save(invalid, { resumable: false, contentType: 'image/jpeg' });
    assert.equal((await call(owner.token, f.input)).status, 400);
  }
  await link.delete();
  assert.equal((await call(owner.token, f.input)).status, 400);
  assert.ok(!(await db.doc('publication_links/' + f.ref.id).get()).exists);
});

test('interrupted staging is invisible and the original request can recover', async () => {
  const f = await fixture(owner);
  const request = await requestFor(f);
  const { file, bytes } = f.files.cover;
  const { hash, sourcePhotos, stageCopies } = require('./publication_media');
  const receipt = db.doc('publication_requests/' + hash(owner.uid + ':' + request.requestId));
  // A deliberately mismatched generation reserves a receipt but cannot expose a head.
  await f.files.result.link.update({ revision: 2 });
  assert.equal((await call(owner.token, request)).status, 409);
  const stage = (await receipt.get()).data();
  assert.ok(stage.prefix && !stage.result);
  const { photos } = await sourcePhotos(file.bucket, Object.entries(f.files).map(([slot, source]) =>
    ({ slot, path: source.file.name, size: source.bytes.length, type: 'image/jpeg' })));
  await stageCopies(file.bucket, stage.prefix, { cover: photos.cover });
  assert.equal((await get(reader.token, 'publications/' + stage.publicationId)).status, 403);
  assert.equal((await read(reader.token, { publicationId: stage.publicationId, version: 1 }, 'cover')).status, 404);
  assert.notDeepEqual(photos.cover, bytes);
  await f.files.result.link.update({ revision: 1 });
  const recovered = ok(await call(owner.token, request));
  assert.equal(recovered.publicationId, stage.publicationId);
  ok(await read(reader.token, recovered, 'cover'));
});

test('measured ordinary and maximal multibyte projects, next row, missing rows and exact byte budget', async () => {
  assert.equal(budget('x'.repeat(MAX_BYTES - 2)), MAX_BYTES);
  assert.throws(() => budget('x'.repeat(MAX_BYTES - 1)), /publication requirements/);
  for (const count of [72, 240]) {
    const start = performance.now();
    const f = await fixture(owner, 0, { count, maximum: count === 240 });
    const reply = await publish(f);
    const ref = db.doc('publications/' + reply.publicationId + '/versions/1');
    const { bytes, chunkCount } = (await ref.get()).data();
    const tutorial = ok(await read(reader.token, reply));
    assert.equal(tutorial.rows.length, count);
    assert.equal(chunkCount, Math.ceil(count / 24));
    assert.ok(bytes <= MAX_BYTES);
    if (count === 240) assert.ok(bytes > 1048576);
    console.log('CAPACITY', { count, bytes, chunkCount, milliseconds: Math.round(performance.now() - start) });
  }
  const tooMany = await fixture(owner, 0, { count: 241 });
  assert.equal((await call(owner.token, tooMany.input)).status, 400);
  const broken = await fixture(owner, 0, { count: 20 });
  const last = broken.ref.collection('project_content').doc('steps~r18');
  await last.update({ instruction: '🌱'.repeat(1201) });
  assert.equal((await call(owner.token, broken.input)).status, 400);
  await last.delete();
  assert.equal((await call(owner.token, broken.input)).status, 400);
});

function get(token, path, method = 'GET') {
  return fetch(base + '/' + path, { method, headers: token ? { Authorization: 'Bearer ' + token } : {} });
}
test('only authenticated current heads and bounded published queries are readable, all publication writes denied', async () => {
  const f = await fixture(owner);
  const r = await publish(f);
  const path = 'publications/' + r.publicationId;
  assert.equal((await get(reader.token, path)).status, 200);
  assert.equal((await get(null, path)).status, 403);
  assert.equal((await read(null, r)).status, 401);
  assert.equal((await read(null, r, 'result')).status, 401);
  for (const hidden of [path + '/versions/1', path + '/versions/1/chunks/0', 'publication_links/' + f.ref.id,
    'publication_fixtures/' + f.ref.id, 'projects/' + f.ref.id + '/project_result/result']) {
    assert.equal((await get(reader.token, hidden)).status, 403);
    assert.equal((await get(owner.token, hidden)).status, 403);
  }
  for (const protectedPath of [path, path + '/versions/1', path + '/versions/1/chunks/0',
    'publication_links/' + f.ref.id, 'publication_fixtures/' + f.ref.id, 'publication_requests/forged']) {
    assert.equal((await get(owner.token, protectedPath, 'DELETE')).status, 403);
    assert.equal((await fetch(base + '/' + protectedPath, { method: 'PATCH',
      headers: { Authorization: 'Bearer ' + owner.token, 'Content-Type': 'application/json' },
      body: JSON.stringify({ fields: { status: { stringValue: 'published' } } }) })).status, 403);
  }
  const { copies } = (await db.doc(path + '/versions/1').get()).data();
  for (const name of [copies.cover.path, f.files.cover.file.name, f.files.result.file.name]) {
    const url = 'http://127.0.0.1:39199/v0/b/demo-upcycle.appspot.com/o/' + encodeURIComponent(name) + '?alt=media';
    const response = await fetch(url, { headers: { Authorization: 'Firebase ' + reader.token } });
    assert.equal(response.status, 403);
  }
  for (const [token, limit, status, expected] of [[reader.token, 24, 'published', 200], [null, 12, 'published', 403],
    [reader.token, 25, 'published', 403], [reader.token, undefined, 'published', 403],
    [reader.token, 12, null, 403], [reader.token, 12, 'archived', 403]]) {
    const response = await fetch(base + ':runQuery', { method: 'POST', headers: {
      ...(token && { Authorization: 'Bearer ' + token }), 'Content-Type': 'application/json' },
    body: JSON.stringify({ structuredQuery: { from: [{ collectionId: 'publications' }], limit,
      where: status ? { fieldFilter: { field: { fieldPath: 'status' }, op: 'EQUAL', value: { stringValue: status } } } : undefined } }) });
    assert.equal(response.status, expected);
  }
});

test('all eight indexed orders, combined filters, Unicode prefix and equal-key cursor pages', async () => {
  const { readFile } = await import('node:fs/promises');
  const indexes = JSON.parse(await readFile(new URL('../firestore.indexes.json', import.meta.url)))
    .indexes.filter(index => index.collectionGroup === 'publications');
  const creatorOrders = indexes.filter(index => index.fields.some(f => f.fieldPath === 'creatorId'));
  assert.equal(indexes.length - creatorOrders.length, 8);
  assert.deepEqual(creatorOrders.map(index => index.fields.map(f => f.fieldPath + ':' + f.order).join(',' )).sort(), [
    'status:ASCENDING,creatorId:ASCENDING,publishedAt:DESCENDING',
    'status:ASCENDING,creatorId:ASCENDING,publishedAt:DESCENDING,__name__:ASCENDING',
  ]);
  const r = await publish(await fixture(reader, 1));
  const source = (await db.doc('publications/' + r.publicationId).get()).data();
  const batch = db.batch();
  const expected = [];
  const titleKey = 'weave 🌱 mat';
  const publishedAt = new Date('2026-12-14T00:00:00Z');
  for (let i = 0; i < 30; i++) {
    const ref = db.collection('publications').doc();
    batch.create(ref, { ...source, publishedAt, titleKey, title: 'Weave 🌱 mat',
      status: i === 29 ? 'archived' : 'published',
      categoryId: i === 28 ? 'Decor' : 'Fashion', difficulty: i === 27 ? 'Easy' : 'Medium' });
    if (i < 27) expected.push(ref.id);
  }
  await batch.commit();
  const query = async (category, difficulty, alpha, prefix, cursor) => {
    const fields = ['status', ...(category ? ['categoryId'] : []), ...(difficulty ? ['difficulty'] : [])];
    const sort = alpha ? 'titleKey' : 'publishedAt';
    const orders = [...fields, sort, '__name__'].map(fieldPath =>
      ({ fieldPath, order: fieldPath === 'publishedAt' ? 'DESCENDING' : 'ASCENDING' }));
    assert.ok(indexes.some(i => i.queryScope === 'COLLECTION' && JSON.stringify(i.fields) === JSON.stringify(orders)));
    const filter = (fieldPath, value, op = 'EQUAL') =>
      ({ fieldFilter: { field: { fieldPath }, op, value: { stringValue: value } } });
    const filters = [filter('status', 'published')];
    if (category) filters.push(filter('categoryId', 'Fashion'));
    if (difficulty) filters.push(filter('difficulty', 'Medium'));
    if (prefix) filters.push(filter('titleKey', 'weave ', 'GREATER_THAN_OR_EQUAL'), filter('titleKey', 'weave!', 'LESS_THAN'));
    const structuredQuery = {
      from: [{ collectionId: 'publications' }], limit: 12,
      where: { compositeFilter: { op: 'AND', filters } },
      orderBy: orders.slice(-2).map(({ fieldPath, order }) => ({ field: { fieldPath }, direction: order })),
      ...(cursor && { startAt: { before: false, values: [cursor.fields[sort], { referenceValue: cursor.name }] } }),
    };
    const res = await fetch(base + ':runQuery', { method: 'POST', headers: {
      Authorization: 'Bearer ' + owner.token, 'Content-Type': 'application/json',
    }, body: JSON.stringify({ structuredQuery }) });
    assert.equal(res.status, 200);
    return (await res.json()).flatMap(row => row.document ?? []);
  };
  for (const category of [false, true]) for (const difficulty of [false, true]) for (const alpha of [false, true]) {
    const docs = await query(category, difficulty, alpha, alpha);
    assert.equal(docs.length, 12);
    for (const { fields } of docs) {
      assert.equal(fields.status.stringValue, 'published');
      if (category) assert.equal(fields.categoryId.stringValue, 'Fashion');
      if (difficulty) assert.equal(fields.difficulty.stringValue, 'Medium');
      if (alpha) assert.equal(fields.titleKey.stringValue, titleKey);
    }
  }
  for (const alpha of [false, true]) {
    let cursor;
    const ids = [];
    for (let page = 0; page < 4; page++) {
      const docs = await query(true, true, alpha, alpha, cursor);
      ids.push(...docs.filter(d => d.fields.titleKey.stringValue === titleKey).map(d => d.name.split('/').at(-1)));
      if (docs.length < 12) break;
      cursor = docs.at(-1);
    }
    assert.deepEqual(ids, expected.sort());
  }
});

test('protected association alone bars legacy and versioned standalone deletion', async () => {
  for (const versioned of [false, true]) {
    const f = await fixture(owner, 0, versioned ? { count: 8 } : {});
    const source = (await f.ref.get()).data();
    const { documentationEnabled, tutorial, materials, tools, ...standalone } = source;
    const batch = db.batch();
    if (versioned) {
      const rows = await f.ref.collection('project_content').limit(8).get();
      for (const row of rows.docs) if (row.get('kind') === 'steps') batch.update(row.ref, { isChecked: false });
    }
    batch.set(f.ref, { ...standalone, ...(versioned ? { structureHasChecks: false } : { totalSteps: 0 }),
      progressStatus: 'not_started', completedSteps: 0 });
    batch.create(db.doc('publication_links/' + f.ref.id), { uid: owner.uid, status: 'archived' });
    await batch.commit();
    assert.equal((await get(owner.token, f.ref.path, 'DELETE')).status, 403);
    if (versioned) assert.equal((await call(owner.token, {
      operation: 'delete', projectId: f.ref.id, revision: 1,
    }, 'privateProjectStructure')).status, 403);
    assert.ok((await f.ref.get()).exists);
  }
});

test('parallel delivery of one idempotency key yields a single immutable, readable version', async () => {
  const f = await fixture(owner);
  const request = await requestFor(f);
  const results = await Promise.all([call(owner.token, request), call(owner.token, request)]);
  const committed = ok(await call(owner.token, request));
  assert.ok(results.some(result => result.status === 200));
  for (const response of results) {
    if (response.status === 200) assert.deepEqual(response.result, committed);
    else assert.equal(response.status, 409);
  }
  const versions = await db.collection('publications/' + committed.publicationId + '/versions').limit(2).get();
  assert.equal(versions.size, 1);
  ok(await read(reader.token, committed, 'cover'));
  ok(await read(reader.token, committed, 'result'));
});
