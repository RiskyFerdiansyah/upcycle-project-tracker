'use strict';

const { isDeepStrictEqual } = require('node:util');
const { FieldValue } = require('firebase-admin/firestore');
const { hash } = require('./publication_media');

// One private working copy per owner and publication version. The source
// project, progress, media manifests and UID never enter this projection.
async function recreate(db, uid, { publicationId, version }, readTutorial, shared) {
  const { normalizeContent, emptyContent, progressOf, saveContent, reject, text } = shared;
  const head = db.collection('publications').doc(publicationId);
  const manifest = head.collection('versions').doc(String(version));
  const project = db.collection('projects').doc(uid + '~remake-' + hash(publicationId + ':' + version));
  return db.runTransaction(async tx => {
    const [member, current, history, existing] = await tx.getAll(
      db.collection('users').doc(uid), head, manifest, project);
    if (member.data()?.accountStatus !== 'active') reject('permission-denied', 'Active account required.');
    const card = current.data();
    if (card?.status !== 'published' || card.version !== version || card.origin !== 'original' ||
        card.synthetic !== true || card.schemaVersion !== 1 || !isDeepStrictEqual(history.data()?.card, card) ||
        !/^[a-f0-9]{64}$/.test(card.creatorId) || !text(card.creatorDisplayName, 80) || !text(card.title, 160)) {
      reject('not-found', 'This publication version is unavailable.');
    }
    const source = { publicationId, version, creatorId: card.creatorId,
      creatorName: card.creatorDisplayName, title: card.title };
    if (existing.exists) {
      const copy = existing.data();
      if (copy.ownerUid !== uid || copy.origin !== 'remake' || !isDeepStrictEqual(copy.source, source)) {
        reject('already-exists', 'Cannot reuse this project identifier.');
      }
      return { projectId: project.id, created: false };
    }
    const { description, rows } = await readTutorial(tx, manifest, history.data());
    const draft = emptyContent();
    for (const [i, row] of rows.entries()) {
      const id = 'entry-' + i;
      switch (row.kind) {
        case 'material':
          draft.materials.push({ id, name: row.name, quantity: row.quantity, unit: row.unit });
          break;
        case 'tool':
          draft.tools.push({ id, name: row.name });
          break;
        case 'step':
          draft.steps.push({ id, title: row.title, instruction: row.instruction, isRequired: row.isRequired });
          break;
        default: reject('failed-precondition', 'Invalid tutorial.');
      }
    }
    const content = normalizeContent(draft, emptyContent());
    const summary = progressOf(content);
    if (!summary.totalSteps || card.stepCount !== content.steps.length || !content.materials.length ||
        !text(description, 10000)) reject('failed-precondition', 'Incomplete tutorial.');
    tx.create(project, {
      ownerUid: uid, origin: 'remake', source, schemaVersion: 1, structureVersion: 2,
      title: card.title, description, ...summary, documentationEnabled: true, revision: 1,
      createdAt: FieldValue.serverTimestamp(), updatedAt: FieldValue.serverTimestamp(),
    });
    saveContent(tx, project, [], content);
    return { projectId: project.id, created: true };
  });
}

module.exports = { recreate };
