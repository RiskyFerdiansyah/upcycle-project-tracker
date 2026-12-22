import assert from 'node:assert/strict';
import { before, after, test } from 'node:test';
import { randomUUID } from 'node:crypto';
import { createRequire } from 'node:module';
import { db, bucket, person, fixture, call, ok, close, base } from './publication_fixtures.mjs';

const require = createRequire(new URL('../functions/index.js', import.meta.url));
const sharp = require('sharp');
const { localFunction } = require('./publication_environment');
const { readCurrent } = require('./publication');
const { reserve, checkpoint, guard, windowMs } = require('./publication_staging');
const { hash, stageCopies, normalize } = require('./publication_media');
const { clean, authorize, sweep } = require('./publication_cleanup');
const { Timestamp } = require('firebase-admin/firestore');
const env = db.doc('publication_environment/local');
let owner, reader, jpeg, png;
const invoke = (data, account = owner) => call(account.token, data);
async function draft() {
  const f = await fixture(owner);
  await db.doc('publication_fixtures/' + f.ref.id).delete();
  const { projectId, revision } = f.input;
  return { ...f, source: { projectId, revision } };
}
const upload = (f, slot, selectionRevision, bytes = slot === 'cover' ? jpeg : png) => ({
  ...f.source, operation: 'uploadPhoto', selectionRevision, slot, ticket: randomUUID(),
  contentType: bytes === png ? 'image/png' : 'image/jpeg', bytes: bytes.toString('base64'),
});
const change = (f, operation, slot, selectionRevision, ticket) =>
  invoke({ ...f.source, operation, slot, selectionRevision, ...(ticket && { ticket }) });
async function pair(f) {
  for (const [index, slot] of ['cover', 'result'].entries()) {
    const pending = ok(await invoke(upload(f, slot, 2 * index))).pending;
    ok(await change(f, 'selectPhoto', slot, 2 * index + 1, pending.ticket));
  }
}
async function publication(f) {
  const { preview, publicationRevision } = ok(await invoke(f.input));
  return { ...f.input, operation: 'publish', requestId: randomUUID(), publicationRevision, preview, consent: preview };
}
before(async () => {
  assert.ok(['lifecycle','backend','b502','b503','b601','b602','b603','b604'].includes(process.env.B501_SUITE));
  owner = await person('Lea'); reader = await person('Jun');
  jpeg = await sharp({ create: { width: 800, height: 440, channels: 3, background: 'green' } })
    .jpeg().withMetadata({ orientation: 6 }).toBuffer();
  png = await sharp({ create: { width: 620, height: 500, channels: 4, background: '#00000000' } }).png().toBuffer();
});
after(close);

test('no ordinary activation without isolated ports, emulator runtime, demo project and protected marker', async () => {
  const local = { ...process.env, FUNCTIONS_EMULATOR: 'true' };
  assert.ok(localFunction(local));
  for (const key of ['GCLOUD_PROJECT', 'FUNCTIONS_EMULATOR', 'FIREBASE_AUTH_EMULATOR_HOST',
    'FIRESTORE_EMULATOR_HOST', 'FIREBASE_STORAGE_EMULATOR_HOST']) {
    assert.equal(localFunction({ ...local, [key]: 'production' }), false);
  }
  const f = await draft();
  assert.equal((await invoke(upload(f, 'cover', 0))).status, 403);
  for (const path of [env.path, 'publication_inputs/' + f.ref.id, 'publication_requests/test',
    'publication_operations/test', 'publication_references/test']) {
    const headers = { Authorization: 'Bearer ' + owner.token, 'Content-Type': 'application/json' };
    assert.equal((await fetch(base + '/' + path, { headers, method: 'PATCH',
      body: JSON.stringify({ fields: { mode: { stringValue: 'isolated-synthetic-accounts' } } }) })).status, 403);
    assert.equal((await fetch(base + '/' + path, { headers })).status, 403);
  }
  await env.create({ mode: 'isolated-synthetic-accounts' });
  assert.equal((await invoke(upload(f, 'cover', 0), reader)).status, 403);
  await db.doc('users/' + owner.uid).update({ accountStatus: 'inactive' });
  assert.equal((await invoke(upload(f, 'cover', 0))).status, 403);
  await db.doc('users/' + owner.uid).update({ accountStatus: 'active' });
});

test('selection tickets survive reconnect, cancel and removal fence retries, progress never supplied', async () => {
  const f = await draft();
  assert.equal((await invoke(f.input)).status, 400);
  const read = async () => ok(await invoke({ ...f.source, operation: 'photos' }));
  const pending = ok(await invoke(upload(f, 'cover', 0))).pending;
  assert.deepEqual((await read()).pending, pending);
  assert.equal((await change(f, 'cancelPhoto', 'cover', 1)).status, 200);
  assert.equal((await change(f, 'selectPhoto', 'cover', 1, pending.ticket)).status, 409);
  const next = ok(await invoke(upload(f, 'cover', 2))).pending;
  ok(await change(f, 'selectPhoto', 'cover', 3, next.ticket));
  assert.ok((await read()).cover);
  assert.equal((await invoke(upload(f, 'result', 4, jpeg))).error.details, 'duplicate');
  ok(await change(f, 'removePhoto', 'cover', 4));
  assert.equal((await read()).cover, null);
  assert.equal((await f.ref.get()).data().revision, 1);
  assert.equal((await invoke(f.input)).status, 400);
});

test('actual format, 5 MiB and dimension checks, EXIF rotation, matte and metadata removal', async () => {
  const f = await draft();
  for (const bytes of [Buffer.from('not an image'), Buffer.alloc(5242881), await sharp({
    create: { width: 4097, height: 6, channels: 3, background: 'red' } }).jpeg().toBuffer()]) {
    assert.equal((await invoke(upload(f, 'cover', 0, bytes))).status, 400);
  }
  assert.equal((await invoke({ ...upload(f, 'cover', 0), contentType: 'image/png' })).status, 400);
  const rotated = await sharp(await normalize(jpeg, 'image/jpeg')).metadata();
  assert.deepEqual([rotated.width, rotated.height, rotated.exif], [440, 800, undefined]);
  const matte = await sharp(await normalize(png, 'image/png')).raw().toBuffer();
  assert.ok(matte[0] > 240 && matte[1] > 240 && matte[2] > 230);
});

test('ordinary preview bound to image revision, consent, source, active owner and actual required steps', async () => {
  const f = await draft();
  await pair(f);
  const request = await publication(f);
  assert.equal((await invoke({ ...request, consent: null })).status, 403);
  assert.equal((await invoke(request, reader)).status, 403);
  ok(await change(f, 'removePhoto', 'result', 4));
  const item = ok(await invoke(upload(f, 'result', 5))).pending;
  ok(await change(f, 'selectPhoto', 'result', 6, item.ticket));
  assert.equal((await invoke(request)).status, 409);
  const fresh = await publication(f);
  await f.ref.update({ 'tutorial.checked': ['one'] });
  assert.equal((await invoke(fresh)).status, 400);
  await f.ref.update({ progressStatus: 'in_progress', revision: 2 });
  assert.equal((await invoke(fresh)).status, 409);
  assert.equal((await invoke({ ...f.input, revision: 2 })).status, 400);
});

test('concurrent publication has one winner, durable operation survives simulated receipt expiry', async () => {
  const f = await draft();
  await pair(f);
  const request = await publication(f);
  const replies = await Promise.all([invoke(request), invoke(request)]);
  const result = ok(replies.find(r => r.status === 200));
  for (const reply of replies) assert.ok([200,409].includes(reply.status));
  const key = hash(owner.uid + ':' + request.requestId);
  const receipt = db.doc('publication_requests/' + key);
  assert.equal((await receipt.get()).data().state, 'committed');
  await receipt.delete(); // Simulates future expiry of this isolated receipt only.
  assert.deepEqual(ok(await invoke(request)), result);
  assert.equal((await invoke({ ...request, categoryId: 'Decor' })).status, 409);
  assert.equal((await db.collection('publications/' + result.publicationId + '/versions').get()).size, 1);
});

test('archive during byte read revokes response, documentation marker alone cannot republish', async () => {
  const f = await draft();
  await pair(f);
  const result = ok(await invoke(await publication(f)));
  const archive = { ...f.source, operation: 'archive', requestId: randomUUID(), publicationRevision: 1 };
  const delayed = { file(path) {
    const file = bucket.file(path);
    const get = file.getMetadata.bind(file);
    let calls = 0;
    file.getMetadata = async () => {
      const metadata = await get();
      if (++calls === 2) ok(await invoke(archive));
      return metadata;
    };
    return file;
  } };
  const data = { operation: 'image', publicationId: result.publicationId, version: 1, slot: 'cover' };
  await db.doc('users/' + reader.uid).update({ accountStatus: 'inactive' });
  assert.equal((await invoke(data, reader)).status, 403);
  assert.equal((await fetch(base + '/publications/' + result.publicationId,
    { headers: { Authorization: 'Bearer ' + reader.token } })).status, 403);
  await db.doc('users/' + reader.uid).update({ accountStatus: 'active' });
  await assert.rejects(readCurrent(db, delayed, data, reader.uid), e => e.code === 'not-found');
  for (const slot of ['cover','thumbnail','result']) assert.equal((await invoke({ ...data, slot }, reader)).status, 404);
  await f.ref.update({ revision: 2 });
  assert.equal((await invoke({ ...f.input, revision: 2 })).status, 409);
});

async function staged() {
  const id = hash(randomUUID());
  const receipt = db.doc('publication_requests/' + id);
  const head = db.collection('publications').doc();
  const prefix = 'publication_media/' + head.id + '/1/' + id;
  await db.runTransaction(async tx => reserve(tx, receipt, hash(id), prefix, head.id, 1));
  const copies = await stageCopies(bucket, prefix, { cover: jpeg, result: jpeg, thumbnail: jpeg },
    (slot, copy) => checkpoint(db, receipt, slot, copy));
  const expiry = (await receipt.get()).data().expiresAt.toMillis();
  return { id, receipt, head, copies, expiry, clock: () => expiry + 1 };
}

test('restricted worker rejects clients, respects 24 hours, claims once and fences racing retry', async () => {
  assert.throws(authorize);
  process.env.UPCYCLE_CLEANUP_WORKER = 'local-staging-only';
  const f = await staged();
  assert.equal(await clean(db, bucket, f.id, { clock: () => f.expiry - 1 }), 'skipped');
  const claims = await Promise.all([clean(db, bucket, f.id, f), clean(db, bucket, f.id, f)]);
  assert.deepEqual(claims.sort(), ['cleaned', 'skipped']);
  await assert.rejects(checkpoint(db, f.receipt, 'cover'), e => e.code === 'aborted');
  assert.equal(await clean(db, bucket, f.id, f), 'skipped');
  assert.equal((await f.receipt.collection('cleanup_audit').get()).size, 5);
  for (const copy of Object.values(f.copies)) assert.equal((await bucket.file(copy.path).exists())[0], false);
});

test('partial deletion retries only remaining pinned generations', async () => {
  const f = await staged();
  let count = 0;
  const remove = async (file, generation) => {
    if (++count === 2) throw Error('simulated transient failure');
    assert.equal(generation, f.copies.cover.generation);
    await file.delete({ ifGenerationMatch: generation });
  };
  assert.equal(await clean(db, bucket, f.id, { ...f, remove }), 'retry');
  assert.equal((await bucket.file(f.copies.cover.path).exists())[0], false);
  assert.equal(await clean(db, bucket, f.id, f), 'cleaned');
  assert.equal(await clean(db, bucket, f.id, f), 'skipped');
});

test('protected history, guard pins, ambiguous paths, replaced generations and committed media are preserved', async () => {
  for (const reason of ['history', 'pin', 'operation', 'path', 'generation', 'committed']) {
    const f = await staged();
    const file = bucket.file(f.copies.result.path);
    if (reason === 'operation') await db.doc('publication_operations/' + f.id).create({ result: { version: 1 } });
    if (reason === 'history') await f.head.collection('versions').doc('1').create({ copies: f.copies });
    if (reason === 'pin') await guard(db, file.name).create({ protected: true });
    if (reason === 'path') await f.receipt.update({ 'copies.result.path': 'private/something' });
    if (reason === 'generation') await file.save(jpeg, { resumable: false, contentType: 'image/jpeg' });
    if (reason === 'committed') await f.receipt.update({ state: 'committed', result: { version: 1 } });
    assert.equal(await clean(db, bucket, f.id, f), reason === 'committed' ? 'skipped' : 'quarantined');
    for (const item of Object.values(f.copies)) assert.equal((await bucket.file(item.path).exists())[0], true);
  }
});

test('bounded operator sweep finds expired synthetic operations and remains idempotent', async () => {
  const f = await staged();
  const expiresAt = Timestamp.fromMillis(Date.now() - 1000);
  await f.receipt.update({ expiresAt, createdAt: Timestamp.fromMillis(expiresAt.toMillis() - windowMs),
    writerUntil: null });
  assert.equal((await sweep(db, bucket)).cleaned, 1);
  assert.deepEqual(await sweep(db, bucket), {});
});
