'use strict';

const { HttpsError } = require('firebase-functions/v2/https');
const { FieldValue } = require('firebase-admin/firestore');
const sharp = require('sharp');
const { hash, normalize, stageCopies } = require('./publication_media');

const operations = {
  photos: [],
  uploadPhoto: ['slot', 'selectionRevision', 'ticket', 'contentType', 'bytes'],
  selectPhoto: ['slot', 'selectionRevision', 'ticket'],
  cancelPhoto: ['slot', 'selectionRevision'],
  removePhoto: ['slot', 'selectionRevision'],
};
const invalid = reason => { throw new HttpsError('failed-precondition', 'Check the selected photo.', reason); };
const conflict = () => { throw new HttpsError('aborted', 'Reload the photo selection.'); };
const deny = () => { throw new HttpsError('permission-denied', 'Private selection unavailable.'); };

function validatePhoto(data) {
  if (data.operation === 'photos') return;
  if (!['cover', 'result'].includes(data.slot) ||
      !Number.isSafeInteger(data.selectionRevision) || data.selectionRevision < 0 ||
      (Object.hasOwn(data, 'ticket') && (typeof data.ticket !== 'string' ||
        !/^[\w-]{16,80}$/.test(data.ticket)))) invalid('photos');
  if (data.operation === 'uploadPhoto' && (
    !['image/jpeg', 'image/png'].includes(data.contentType) ||
    typeof data.bytes !== 'string' || data.bytes.length > 6990508)) invalid('photos');
}

function sources(state, uid) {
  return ['cover', 'result'].map(slot => {
    const item = state?.[slot];
    if (!item || state.uid !== uid || state.pending) invalid(slot);
    return { slot, type: 'image/jpeg', path: item.path, size: item.size,
      revision: state.revision, pin: { generation: item.generation, digest: item.digest } };
  });
}

function response(state) {
  return {
    selectionRevision: state.revision,
    cover: state.cover?.thumbnail ?? null, result: state.result?.thumbnail ?? null,
    pending: state.pending ?? null,
  };
}

// A single private, resumable upload ticket per project. Replacing a slot
// never changes the previous selection until the new generation is verified.
async function photoCommand(db, bucket, uid, data, load) {
  const ref = db.collection('publication_inputs').doc(data.projectId);
  const ticket = ref.collection('tickets').doc('pending');
  const { slot, operation } = data;
  async function read(tx) {
    const { p, ordinary, prior, shared } = await load(tx);
    if (!ordinary || !shared.mutableProject(p) || prior?.status === 'published') deny();
    if (p.progressStatus !== 'completed') invalid('completion');
    const state = (await tx.get(ref)).data() ?? { uid, revision: 0 };
    if (state.uid !== uid) deny();
    return { ...state, fresh: !prior || p.revision >= prior.sourceRevision + 2 };
  }
  const first = await db.runTransaction(read);
  if (operation === 'photos') return { ...response(first), fresh: first.fresh };
  if (first.revision !== data.selectionRevision) conflict();
  let pending, jpeg, selected;
  if (operation === 'uploadPhoto') {
    const bytes = Buffer.from(data.bytes, 'base64');
    if (bytes.toString('base64') !== data.bytes) invalid('photos');
    jpeg = await normalize(bytes, data.contentType);
    pending = { slot, ticket: data.ticket, digest: hash(jpeg),
      thumbnail: (await sharp(jpeg).resize(300, 300, { fit: 'inside', withoutEnlargement: true })
        .jpeg().toBuffer()).toString('base64') };
  } else if (operation === 'selectPhoto') {
    const item = first.pending;
    if (item?.slot !== slot || item.ticket !== data.ticket) conflict();
    const saved = (await ticket.get()).data();
    if (!saved || hash(saved.jpeg) !== item.digest) conflict();
    // Derive the immutable key on the server. It cannot target a progress
    // attachment, another account, or a publication-owned copy.
    const prefix = 'publication_inputs/' + hash(uid + ':' + ref.id + ':' + item.digest);
    const copies = await stageCopies(bucket, prefix, { [slot]: saved.jpeg });
    selected = { ...copies[slot], thumbnail: item.thumbnail };
  }
  return db.runTransaction(async tx => {
    const state = await read(tx);
    if (state.revision !== data.selectionRevision) conflict();
    if (operation === 'uploadPhoto') {
      if (state.pending) conflict();
      if (state[slot === 'cover' ? 'result' : 'cover']?.digest === pending.digest) invalid('duplicate');
      tx.set(ticket, { jpeg, createdAt: FieldValue.serverTimestamp() });
      state.pending = pending;
    } else if (operation === 'removePhoto') {
      if (state.pending) conflict();
      delete state[slot];
    } else {
      if (state.pending?.slot !== slot) conflict();
      if (selected) {
        if (state.pending.ticket !== data.ticket || state.pending.digest !== selected.digest) conflict();
        state[slot] = selected;
      }
      delete state.pending;
      tx.delete(ticket);
    }
    state.revision++;
    delete state.fresh;
    tx.set(ref, state);
    return response(state);
  });
}
module.exports = { operations, validatePhoto, photoCommand, sources };
