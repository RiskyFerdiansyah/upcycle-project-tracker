'use strict';

const { Timestamp } = require('firebase-admin/firestore');
const { HttpsError } = require('firebase-functions/v2/https');
const { hash } = require('./publication_media');

const windowMs = 24 * 60 * 60 * 1000;
const guard = (db, path) => db.collection('publication_references').doc(hash(path));

function reserve(tx, receipt, signature, prefix, publicationId, version) {
  const createdAt = Timestamp.now();
  tx.create(receipt, { signature, prefix, publicationId, version, state: 'staging',
    createdAt, expiresAt: Timestamp.fromMillis(createdAt.toMillis() + windowMs) });
}

function canStage(row, now = Date.now()) {
  return row?.state === 'staging' && !row.result && row.expiresAt.toMillis() > now;
}

async function checkpoint(db, receipt, slot, copy) {
  await db.runTransaction(async tx => {
    const row = (await tx.get(receipt)).data();
    if (!canStage(row)) throw new HttpsError('aborted', 'Request is closed.');
    // The lease outlasts the local callable timeout. Cleanup skips a
    // writer straddling the deadline even if its final transaction fails.
    if (!copy) tx.update(receipt, { writerUntil: Timestamp.fromMillis(Date.now() + 180000) });
    else tx.update(receipt, { ['copies.' + slot]: copy });
  });
}

function protect(tx, db, copies, version) {
  for (const copy of Object.values(copies)) {
    tx.create(guard(db, copy.path), { version: version.path, generation: copy.generation });
  }
}
module.exports = { guard, reserve, canStage, checkpoint, protect, windowMs };
