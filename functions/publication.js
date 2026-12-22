'use strict';

const { getApps, initializeApp } = require('firebase-admin/app');
const { FieldValue, getFirestore } = require('firebase-admin/firestore');
const { getStorage } = require('firebase-admin/storage');
const { onCall, HttpsError } = require('firebase-functions/v2/https');
const { hash, sourcePhotos, stageCopies, verifyPins, readCopy } = require('./publication_media');
const { snapshot, budget, MAX_CHUNKS } = require('./publication_snapshot');

const inputs = require('./publication_inputs');
const { eligible } = require('./academic_publication');
const { active: activeGrant, authorizedMember } = require('./education');
const { projectEvidence } = require('./submissions');
const library = require('./saved_projects');
const community = require('./community');
const { localFunction } = require('./publication_environment');
const { reserve, checkpoint, canStage, protect } = require('./publication_staging');
const now = () => FieldValue.serverTimestamp();
const abort = () => { throw new HttpsError('aborted', 'Refresh the project and preview again.'); };
const deny = () => { throw new HttpsError('permission-denied', 'Publication is disabled.'); };
const missing = () => { throw new HttpsError('not-found', 'Publication unavailable.'); };
const positive = n => Number.isSafeInteger(n) && n > 0;
const publicId = value => typeof value === 'string' && /^[a-zA-Z0-9]{20}$/.test(value);
const fingerprint = value => hash(JSON.stringify(value, (_, v) =>
  v && typeof v === 'object' && !Array.isArray(v)
    ? Object.fromEntries(Object.keys(v).sort().map(key => [key, v[key]])) : v));
const versionRef = (head, number) => head.collection('versions').doc(String(number));
const details = (description, chunks) => ({ description, rows: chunks.flatMap(chunk => chunk.rows) });

function validate(data, uid, { hasKeys, reject }) {
  if (data && typeof data.operation === 'string' && Object.hasOwn(community.operations, data.operation)) {
    return community.validate(data, hasKeys);
  }
  if (data && typeof data.operation === 'string' && Object.hasOwn(library.commands, data.operation)) {
    return library.validate(data, hasKeys);
  }
  const invalid = () => reject('invalid-argument', 'Invalid publication selection.');
  const command = ['operation', 'projectId', 'revision'];
  const selection = ['categoryId', 'difficulty', 'cover', 'result'];
  const mutation = ['publicationRevision', 'requestId'];
  const fields = {
    ...Object.fromEntries(Object.entries(inputs.operations).map(([name, fields]) =>
      [name, [...command, ...fields]])),
    status: command,
    preview: [...command, ...selection],
    publish: [...command, ...mutation, ...selection, 'preview'],
    archive: [...command, ...mutation],
    recreate: ['operation', 'publicationId', 'version'],
    detail: ['operation', 'publicationId', 'version'],
    image: ['operation', 'publicationId', 'version', 'slot'],
  };
  if (!data || typeof data.operation !== 'string' || !Object.hasOwn(fields, data.operation) ||
      !hasKeys(data, fields[data.operation], data.operation === 'publish' ? ['consent'] : [])) invalid();
  if (['detail', 'image', 'recreate'].includes(data.operation)) {
    if (!publicId(data.publicationId) || !positive(data.version) ||
        (data.operation === 'image' && !['cover', 'thumbnail', 'result'].includes(data.slot))) invalid();
    return;
  }
  if (typeof data.projectId !== 'string' || !data.projectId.startsWith(uid + '~') ||
      !/^[\w-]{1,128}$/.test(data.projectId.slice(uid.length + 1))) deny();
  if (!positive(data.revision)) invalid();
  if (Object.hasOwn(inputs.operations, data.operation)) return inputs.validatePhoto(data);
  if (data.operation === 'preview' || data.operation === 'publish') {
    if (!['Garden', 'Decor', 'Storage', 'Fashion', 'Other'].includes(data.categoryId) ||
        !['Easy', 'Medium', 'Hard'].includes(data.difficulty) ||
        data.cover !== true || data.result !== true) invalid();
  }
  if (data.operation === 'publish' || data.operation === 'archive') {
    if (!Number.isSafeInteger(data.publicationRevision) || data.publicationRevision < 0 ||
        typeof data.requestId !== 'string' || !/^[\w-]{16,80}$/.test(data.requestId)) invalid();
    if (data.operation === 'publish' &&
        (typeof data.preview !== 'string' || !/^[a-f0-9]{64}$/.test(data.preview))) invalid();
  }
}

async function readTutorial(reader, ref, version) {
  if (!positive(version.chunkCount) || version.chunkCount > MAX_CHUNKS) missing();
  const chunks = await reader.getAll(...Array.from({ length: version.chunkCount },
    (_, index) => ref.collection('chunks').doc(String(index))));
  const ordered = chunks.sort((a, b) => Number(a.id) - Number(b.id)).map(doc => doc.data());
  if (ordered.some(chunk => !Array.isArray(chunk?.rows) || chunk.rows.length > 24)) missing();
  const content = details(version.description, ordered);
  if (fingerprint(content) !== version.contentHash) missing();
  return content;
}

async function readCurrent(db, bucket, data, uid) {
  const head = db.collection('publications').doc(data.publicationId);
  const current = async () => {
    const [entry, profile] = await db.getAll(head, db.collection('users').doc(uid));
    if (profile.data()?.accountStatus !== 'active') deny();
    const row = entry.data();
    if (row?.status !== 'published' || row.version !== data.version) missing();
  };
  await current();
  const ref = versionRef(head, data.version);
  const version = (await ref.get()).data();
  if (!version || version.card.version !== data.version) missing();
  let result;
  if (data.operation === 'image') {
    const bytes = await readCopy(bucket, version.copies[data.slot]);
    result = { jpeg: bytes.toString('base64') };
  } else {
    result = await readTutorial(db, ref, version);
  }
  await current();
  return result;
}

async function authorCommand(db, bucket, uid, data, shared) {
  const project = db.collection('projects').doc(data.projectId);
  const grant = db.collection('publication_fixtures').doc(project.id);
  const link = db.collection('publication_links').doc(project.id);
  const heads = db.collection('publications');
  const receipt = data.requestId && db.collection('publication_requests').doc(hash(uid + ':' + data.requestId));
  const operationKey = receipt && db.collection('publication_operations').doc(receipt.id);
  const signature = fingerprint(Object.keys(data).sort().map(key => [key, data[key]]));
  const load = async (tx, final = false) => {
    const [permission, user, source, association, environment, academic] = await tx.getAll(
      grant, db.collection('users').doc(uid), project, link, db.doc('publication_environment/local'),
      db.collection('education_projects').doc(project.id));
    const ordinary = environment.data()?.mode === 'isolated-synthetic-accounts';
    if ((!ordinary && permission.data()?.syntheticOwner !== uid) ||
        user.data()?.accountStatus !== 'active' || source.data()?.ownerUid !== uid) deny();
    if (ordinary && data.operation === 'publish' && data.consent !== data.preview) deny();
    let approval;
    if (academic.exists) {
      if (!ordinary || academic.get('studentUid') !== uid) deny();
      if (data.operation !== 'archive') {
        approval = await eligible({ ...shared, db, tx, deny, hash, projectEvidence,
          active: activeGrant, authorizedMember }, source, academic.data(), true);
      }
    }
    const previous = receipt && ((await tx.get(operationKey)).data() ?? (await tx.get(receipt)).data());
    if (previous && previous.signature !== signature) abort();
    if (previous?.result) {
      if (approval && (association.get('status') !== 'published' ||
          previous.result.publicationRevision !== association.get('revision'))) abort();
      return { result: previous.result };
    }
    if (previous && !canStage(previous)) {
      throw new HttpsError('failed-precondition', 'Upload another selection before retrying.', 'expired');
    }
    const p = source.data();
    const prior = association.data();
    if (p.revision !== data.revision || (prior && prior.uid !== uid)) abort();
    if (Object.hasOwn(inputs.operations, data.operation)) return { p, ordinary, prior, shared };
    const publicationRevision = prior?.revision ?? 0;
    if (receipt && data.publicationRevision !== publicationRevision) abort();
    const head = heads.doc(prior?.publicationId ?? previous?.publicationId ?? heads.doc().id);
    const active = (await tx.get(head)).data();
    if (prior ? active?.version !== prior.version || active.status !== prior.status ||
        active.revision !== prior.revision : active) abort();
    // A completed project allows only a one-time documentation marker
    // or reopen. A marker by itself cannot authorize a new publication.
    const fresh = !prior || p.revision >= prior.sourceRevision + 2;
    const status = { publicationRevision, status: prior?.status ?? 'draft', version: prior?.version ?? 0 };
    if (data.operation === 'status') return { result: { ...status, fresh } };
    if (data.operation === 'archive') {
      if (status.status !== 'published') abort();
      const revision = publicationRevision + 1;
      const change = { status: 'archived', revision, updatedAt: now() };
      const result = { ...status, status: 'archived', publicationRevision: revision, publicationId: head.id };
      tx.update(link, change);
      tx.set(head, { ...change, version: prior.version });
      tx.create(receipt, { signature, result, state: 'committed', createdAt: now() });
      tx.create(operationKey, { signature, result });
      return { result };
    }
    if (prior && (prior.status !== 'archived' || !fresh)) abort();
    const dedicated = ordinary
      ? inputs.sources((await tx.get(db.collection('publication_inputs').doc(project.id))).data(), uid)
      : null;
    const projection = await snapshot(tx, project, p, user.data(), data, shared, dedicated);
    const version = status.version + 1;
    const card = { ...projection.card, version, revision: publicationRevision + 1 };
    const prefix = 'publication_media/' + head.id + '/' + version + '/' + (receipt?.id ?? '');
    if (receipt && !previous && !final) {
      reserve(tx, receipt, signature, prefix, head.id, version);
    }
    if (final && previous?.prefix !== prefix) abort();
    return { head, projection, version, publicationRevision, card, prefix, approval };
  };

  if (Object.hasOwn(inputs.operations, data.operation)) {
    return inputs.photoCommand(db, bucket, uid, data, load);
  }
  const initial = await db.runTransaction(tx => load(tx));
  if (initial.result) return initial.result;
  const { pins, photos } = await sourcePhotos(bucket, initial.projection.sources);
  const rendered = Object.fromEntries(Object.entries(photos).map(([slot, bytes]) => [slot, hash(bytes)]));
  const digest = state => fingerprint([project.id, data.revision, state.card, state.projection, pins, rendered,
    ...(state.approval ? [state.approval] : [])]);
  const preview = digest(initial);
  if (data.operation === 'preview') {
    return {
      preview, card: initial.card, publicationRevision: initial.publicationRevision,
      ...details(initial.projection.description, initial.projection.chunks),
      cover: photos.cover.toString('base64'), result: photos.result.toString('base64'),
    };
  }
  if (data.preview !== preview) abort();
  const copies = await stageCopies(bucket, initial.prefix, photos,
    (slot, copy) => checkpoint(db, receipt, slot, copy));
  return db.runTransaction(async tx => {
    // Nothing external is written from this retryable transaction.
    const state = await load(tx, true);
    if (state.result) return state.result;
    if (digest(state) !== preview) abort();
    const { head, projection, version, card } = state;
    const { chunks, sources, description, bytes } = projection;
    await verifyPins(bucket, sources, pins, copies);
    const ref = versionRef(head, version);
    const published = { ...card, publishedAt: now() };
    if (state.approval) tx.create(db.collection('education_audit').doc(), {
      ...state.approval, actorUid: uid, action: 'publish', publicationId: head.id,
      publicationVersion: version, createdAt: now(),
    });
    const history = { card: published, description, copies, bytes, chunkCount: chunks.length,
      contentHash: fingerprint(details(description, chunks)) };
    budget(history, 96 * 1024);
    protect(tx, db, copies, ref);
    // 10 chunk creates + immutable manifest, head, link, receipt, durable operation key and 3 pins.
    chunks.forEach((chunk, i) => tx.create(ref.collection('chunks').doc(String(i)), chunk));
    tx.create(ref, history);
    tx.set(head, published);
    tx.set(link, { uid, publicationId: head.id, version, status: card.status,
      revision: card.revision, sourceRevision: data.revision, updatedAt: now() });
    const result = { publicationId: head.id, version, status: card.status, publicationRevision: card.revision };
    tx.update(receipt, { result, state: 'committed', committedAt: now() });
    tx.create(operationKey, { signature, result });
    return result;
  });
}

// Internal test seam for a deterministic archive between byte read and
// response. Only createCallable is bound to the emulator in index.js.
exports.readCurrent = readCurrent;
exports.createCallable = shared => onCall({ region: 'us-central1' }, async request => {
  const { PROJECT, reject } = shared;
  if (!localFunction() || PROJECT !== 'demo-upcycle') reject('unavailable', 'Local emulators required.');
  const uid = request.auth?.uid;
  if (!uid || request.auth.token.aud !== PROJECT) reject('unauthenticated', 'Sign in first.');
  const data = request.data;
  validate(data, uid, shared);
  const app = getApps()[0] ?? initializeApp({ projectId: PROJECT });
  const db = getFirestore(app);
  const bucket = getStorage(app).bucket(PROJECT + '.appspot.com');
  try {
    if (Object.hasOwn(community.operations, data.operation)) return await community.execute(db, uid, data);
    if (Object.hasOwn(library.commands, data.operation)) return await library.mutate(db, uid, data);
    if (data.operation === 'recreate') {
      return await require('./remake').recreate(db, uid, data, readTutorial, shared);
    }
    return await (['image', 'detail'].includes(data.operation)
      ? readCurrent(db, bucket, data, uid)
      : authorCommand(db, bucket, uid, data, shared));
  } catch (error) {
    if (error instanceof HttpsError) throw error;
    if ([6, 10].includes(error?.code)) abort();
    reject('unavailable', 'Publication unavailable. Retry the same request.');
  }
});
