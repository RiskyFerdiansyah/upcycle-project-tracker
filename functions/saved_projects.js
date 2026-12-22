'use strict';

const { FieldValue } = require('firebase-admin/firestore');
const { HttpsError } = require('firebase-functions/v2/https');

const maxCollections = 30;
const maxItems = 200;
const commands = {
  save: ['publicationId', 'version', 'saveId'],
  unsave: ['publicationId', 'saveId', 'revision'],
  createCollection: ['collectionId', 'name'],
  renameCollection: ['collectionId', 'revision', 'name'],
  deleteCollection: ['collectionId', 'revision'],
  addItem: ['collectionId', 'publicationId', 'saveId', 'version', 'revision'],
  removeItem: ['collectionId', 'publicationId', 'saveId', 'revision'],
};
const fail = (code, reason) => { throw new HttpsError(code, 'Check your saved projects.', reason); };
const conflict = () => fail('aborted', 'changed');
const stamp = () => FieldValue.serverTimestamp();
const metadata = () => ({ schemaVersion: 1, createdAt: stamp(), updatedAt: stamp() });
const change = (row, patch) => ({ ...patch, revision: row.revision + 1, updatedAt: stamp() });

function validate(data, hasKeys) {
  const fields = commands[data.operation];
  if (!hasKeys(data, ['operation', ...fields])) fail('invalid-argument', 'fields');
  for (const key of fields) {
    const value = data[key];
    if (key === 'name') {
      if (typeof value !== 'string' || /[\x00-\x1f\x7f]/u.test(value) || !value.trim() ||
          [...value.normalize('NFC').trim()].length > 60) fail('invalid-argument', 'name');
    } else if (key === 'revision' || key === 'version') {
      if (!Number.isSafeInteger(value) || value < 1) fail('invalid-argument', key);
    } else if (typeof value !== 'string' || !(key === 'publicationId'
      ? /^[a-zA-Z0-9]{20}$/ : /^[a-zA-Z0-9_-]{24}$/).test(value)) fail('invalid-argument', key);
  }
}

async function editCollection(tx, user, data) {
  const collections = user.collection('collections');
  const collection = collections.doc(data.collectionId);
  // Serialize name uniqueness and the per-account collection count,
  // including concurrent creates when the catalogue starts empty.
  const catalog = user.collection('library_state').doc('catalog');
  await tx.get(catalog);
  const groups = await tx.get(collections.limit(maxCollections + 1));
  const existing = groups.docs.find(doc => doc.id === collection.id)?.data();
  if (data.operation !== 'createCollection' && existing?.revision !== data.revision) conflict();
  if (data.operation === 'deleteCollection') {
    const items = await tx.get(collection.collection('items').limit(maxItems + 1));
    if (items.size > maxItems || items.size !== existing.count) conflict();
    const saved = items.empty ? [] : await tx.getAll(...items.docs.map(doc =>
      user.collection('bookmarks').doc(doc.id)));
    for (const doc of saved) {
      const bookmark = doc.data();
      if (!bookmark?.collectionIds.includes(collection.id)) conflict();
      tx.update(doc.ref, change(bookmark, {
        collectionIds: bookmark.collectionIds.filter(id => id !== collection.id),
      }));
      tx.delete(collection.collection('items').doc(doc.id));
    }
    tx.delete(collection);
  } else {
    const name = data.name.normalize('NFC').trim().replace(/\s+/gu, ' ');
    if (data.operation === 'createCollection' && existing) {
      if (existing.name === name) return {};
      conflict();
    }
    if (groups.docs.some(doc => doc.id !== collection.id &&
        doc.get('name').toLowerCase() === name.toLowerCase())) fail('already-exists', 'name-taken');
    if (existing) tx.update(collection, change(existing, { name }));
    else {
      if (groups.size >= maxCollections) fail('failed-precondition', 'collection-limit');
      tx.create(collection, { ...metadata(), revision: 1, name, count: 0 });
    }
  }
  tx.set(catalog, { updatedAt: stamp() });
  return {};
}

async function mutate(db, uid, data) {
  const user = db.collection('users').doc(uid);
  return db.runTransaction(async tx => {
    if ((await tx.get(user)).data()?.accountStatus !== 'active') fail('permission-denied', 'account');
    if (!data.publicationId) return editCollection(tx, user, data);
    const ref = user.collection('bookmarks').doc(data.publicationId);
    const row = (await tx.get(ref)).data();
    if (data.operation === 'save' || data.operation === 'addItem') {
      const head = (await tx.get(db.collection('publications').doc(data.publicationId))).data();
      if (head?.status !== 'published' || head.version !== data.version ||
          head.origin !== 'original' || head.synthetic !== true) fail('not-found', 'unavailable');
    }
    if (data.operation === 'save') {
      if (!row) tx.create(ref, { ...metadata(), publicationId: ref.id,
        saveId: data.saveId, revision: 1, collectionIds: [] });
      return {};
    }
    if (data.operation === 'unsave' && !row) return {};
    if (!row || row.saveId !== data.saveId) conflict();
    if (data.operation === 'unsave') {
      if (data.revision !== row.revision || row.collectionIds.length > maxCollections) conflict();
      const groups = row.collectionIds.map(id => user.collection('collections').doc(id));
      for (const group of groups.length ? await tx.getAll(...groups) : []) {
        if (!(group.get('count') > 0)) conflict();
        tx.update(group.ref, change(group.data(), { count: group.get('count') - 1 }));
        tx.delete(group.ref.collection('items').doc(ref.id));
      }
      tx.delete(ref);
      return {};
    }
    const group = user.collection('collections').doc(data.collectionId);
    const collection = (await tx.get(group)).data();
    if (!collection) conflict();
    const ids = new Set(row.collectionIds);
    const add = data.operation === 'addItem';
    if (ids.has(group.id) === add) return {};
    if (row.revision !== data.revision) conflict();
    const item = group.collection('items').doc(ref.id);
    if (add) {
      if (collection.count >= maxItems || ids.size >= maxCollections) fail('failed-precondition', 'item-limit');
      ids.add(group.id);
      tx.create(item, { ...metadata(), publicationId: ref.id });
    } else {
      if (collection.count < 1) conflict();
      ids.delete(group.id);
      tx.delete(item);
    }
    tx.update(group, change(collection, { count: collection.count + (add ? 1 : -1) }));
    tx.update(ref, change(row, { collectionIds: [...ids] }));
    return {};
  });
}
module.exports = { commands, validate, mutate };
