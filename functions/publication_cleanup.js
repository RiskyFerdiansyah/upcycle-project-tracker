'use strict';

// Deliberately absent from index.js. Only the local operator CLI imports
// this module. No callable, scheduler, or role claim can run the sweep.
const { randomUUID } = require('node:crypto');
const { Timestamp } = require('firebase-admin/firestore');
const { isolated } = require('./publication_environment');
const { guard, windowMs } = require('./publication_staging');
const { readCopy } = require('./publication_media');

const slots = ['cover', 'thumbnail', 'result'];
const ambiguous = () => { throw new Ambiguous(); };
class Ambiguous extends Error {}
function authorize() {
  if (!isolated() || process.env.FUNCTIONS_EMULATOR === 'true' ||
      process.env.UPCYCLE_CLEANUP_WORKER !== 'local-staging-only' ||
      process.env.UPCYCLE_FUNCTIONS_EMULATOR_HOST !== '127.0.0.1:35001') {
    throw Error('Isolated cleanup operator required');
  }
}

function canonical(row, id) {
  if (!/^[a-f0-9]{64}$/.test(id) || !/^[A-Za-z0-9]{20}$/.test(row.publicationId) ||
      !Number.isSafeInteger(row.version) || row.version < 1 ||
      row.prefix !== ['publication_media', row.publicationId, row.version, id].join('/') ||
      row.result || row.committedAt ||
      row.expiresAt.toMillis() - row.createdAt.toMillis() !== windowMs ||
      Object.keys(row.copies ?? {}).some(k => !slots.includes(k))) ambiguous();
  return slots.map(slot => {
    const path = row.prefix + '/' + slot + '.jpg';
    const copy = row.copies?.[slot];
    if (copy && (copy.path !== path || !/^\d+$/.test(copy.generation) ||
        !/^[0-9a-f]{64}$/.test(copy.digest) || !Number.isSafeInteger(copy.size) ||
        copy.size < 1 || copy.size > 768 * 1024)) ambiguous();
    return { path, copy, slot };
  });
}

async function clean(db, bucket, id, { clock = Date.now, remove = async (file, generation) =>
  file.delete({ ifGenerationMatch: generation }) } = {}) {
  authorize();
  if (bucket.name !== 'demo-upcycle.appspot.com' || !/^[0-9a-f]{64}$/.test(id)) ambiguous();
  const ref = db.collection('publication_requests').doc(id);
  const claim = randomUUID();
  const audit = (tx, state, slot = null) => tx.create(ref.collection('cleanup_audit').doc(), {
    state, slot, claim, at: Timestamp.fromMillis(clock()),
  });
  const row = await db.runTransaction(async tx => {
    const r = (await tx.get(ref)).data();
    if (!r || !['staging', 'cleaning', 'retry'].includes(r.state) || r.result || r.committedAt ||
        !r.expiresAt || r.expiresAt.toMillis() > clock() || r.writerUntil?.toMillis() > clock() ||
        r.claimUntil?.toMillis() > clock()) return null;
    tx.update(ref, { state: 'cleaning', claim, claimUntil: Timestamp.fromMillis(clock() + 300000) });
    audit(tx, 'claimed');
    return r;
  });
  if (!row) return 'skipped';

  const owned = async tx => {
    const current = (await tx.get(ref)).data();
    if (current?.state !== 'cleaning' || current.claim !== claim || current.result ||
        current.claimUntil.toMillis() <= clock()) throw Error('Lost cleanup claim');
    return current;
  };
  async function check(objects) {
    // All trusted commits create a per-path guard in their transaction.
    // Check the immutable manifest too, including pre-guard history.
    await db.runTransaction(async tx => {
      const r = await owned(tx);
      if (JSON.stringify(canonical(r, id)) !== JSON.stringify(objects)) ambiguous();
      const [operation, version, ...pins] = await tx.getAll(
        db.collection('publication_operations').doc(id),
        db.doc('publications/' + row.publicationId + '/versions/' + row.version),
        ...objects.map(({ path }) => guard(db, path)));
      if (operation.exists || pins.some(d => d.exists) || (version.exists && (!version.data().copies ||
          Object.values(version.data().copies).some(c => c.path?.startsWith(row.prefix + '/'))))) ambiguous();
    });
  }
  const finish = async state => db.runTransaction(async tx => {
    await owned(tx);
    tx.update(ref, { state, claimUntil: null });
    audit(tx, state);
    return state;
  });
  try {
    const objects = canonical(row, id);
    await check(objects);
    const work = [];
    for (const item of objects) {
      const file = bucket.file(item.path);
      if (!(await file.exists())[0]) continue;
      if (!item.copy) ambiguous(); // Crash between object write and pin.
      if (String((await file.getMetadata())[0].generation) !== item.copy.generation) ambiguous();
      await readCopy(bucket, item.copy);
      work.push({ file, ...item });
    }
    for (const { file, slot, copy } of work) {
      await check(objects);
      if (String((await file.getMetadata())[0].generation) !== copy.generation) ambiguous();
      await remove(file, copy.generation);
      await db.runTransaction(async tx => {
        await owned(tx);
        audit(tx, 'deleted', slot);
      });
    }
    return finish('cleaned');
  } catch (error) {
    return finish(error instanceof Ambiguous || [412, 'aborted'].includes(error.code)
      ? 'quarantined' : 'retry');
  }
}

async function sweep(db, bucket) {
  authorize();
  const page = await db.collection('publication_requests')
    .where('state', 'in', ['staging', 'cleaning', 'retry'])
    .where('expiresAt', '<=', Timestamp.now()).orderBy('expiresAt').limit(25).get();
  const outcomes = {};
  for (const receipt of page.docs) {
    const state = await clean(db, bucket, receipt.id);
    outcomes[state] = (outcomes[state] ?? 0) + 1;
  }
  return outcomes;
}
module.exports = { clean, sweep, authorize };
