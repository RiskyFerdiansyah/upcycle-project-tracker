import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';

const require = createRequire(new URL('../functions/index.js', import.meta.url));
const { initializeApp, deleteApp } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');
const { getStorage } = require('firebase-admin/storage');
const sharp = require('sharp');
const projectId = 'demo-upcycle';
const bucketName = projectId + '.appspot.com';
assert.equal(process.env.GCLOUD_PROJECT, projectId);
for (const [name, port] of Object.entries({
  FIRESTORE_EMULATOR_HOST: 38080, FIREBASE_STORAGE_EMULATOR_HOST: 39199,
  FIREBASE_AUTH_EMULATOR_HOST: 39099, UPCYCLE_FUNCTIONS_EMULATOR_HOST: 35001,
})) assert.equal(process.env[name], '127.0.0.1:' + port, name);

const app = initializeApp({ projectId, storageBucket: bucketName });
export const db = getFirestore(app);
export const bucket = getStorage(app).bucket();
export async function close() {
  // The Admin app does not own the Firestore client's gRPC pool teardown.
  try {
    await db.terminate();
  } finally {
    await deleteApp(app);
  }
}
export const base = 'http://127.0.0.1:38080/v1/projects/demo-upcycle/databases/(default)/documents';
export const functions = 'http://127.0.0.1:35001/demo-upcycle/us-central1/';
export const call = async (token, data, method = 'communityPublication') => {
  const response = await fetch(functions + method, {
    method: 'POST', headers: { 'Content-Type': 'application/json', ...(token && { Authorization: 'Bearer ' + token }) },
    body: JSON.stringify({ data }), redirect: 'error', signal: AbortSignal.timeout(60000),
  });
  const { result, error } = await response.json();
  return { status: response.status, result, error };
};
export function ok(response) {
  assert.equal(response.status, 200, JSON.stringify(response.error));
  return response.result;
}
export async function person(displayName) {
  const email = randomUUID() + '@example.test';
  const password = randomUUID();
  const response = await fetch('http://127.0.0.1:39099/identitytoolkit.googleapis.com/v1/accounts:signUp?key=demo-only',
    { method: 'POST', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email, password, returnSecureToken: true }) });
  assert.equal(response.status, 200);
  const { localId: uid, idToken: token } = await response.json();
  await db.doc('users/' + uid).create({ displayName, bio: 'PRIVATE BIO', lastWorkspace: 'community',
    accountStatus: 'active', schemaVersion: 1, createdAt: new Date(), updatedAt: new Date() });
  return { uid, token, email, password };
}

export const projects = [
  ['Tin can succulent garden', 'Garden', 'Easy', 'Give three empty tins a second life on a sunny windowsill. A coat of paint brings the little garden together.',
    'Clean tins', 3, 'Paintbrush', 'Prepare the tins', 'Wash and dry the tins. Use only smooth, finished rims.', 'Add the plants', 'Paint the outside, let it dry and nest a potted succulent inside each tin.'],
  ['Denim market tote', 'Fashion', 'Medium', 'Keep a favourite jeans pocket in reach on a patchwork carryall.',
    'Old jeans', 1, 'Sewing machine', 'Piece the fabric', 'Lay out the denim panels with the pocket facing out and join them.', 'Finish the bag', 'Stitch the sides and base, fold the rim and attach the two handles.'],
  ['Cardboard desk organiser', 'Storage', 'Easy', 'Bring order to loose stationery with a tiered caddy made from packaging.',
    'Cardboard boxes', 3, 'Ruler', 'Arrange the boxes', 'Line up the smallest box at the front and the tallest behind it.', 'Join the tiers', 'Cover each box with kraft paper. Glue the sides together and allow to dry.'],
];
export async function fixture(owner, index = 0, { count, maximum = false, title } = {}) {
  const [name, categoryId, difficulty, description, material, quantity, tool, first, one, second, two] = projects[index];
  const projectId = owner.uid + '~' + randomUUID();
  const ref = db.doc('projects/' + projectId);
  const materials = [{ name: material, quantity, unit: 'pieces' }];
  const tools = [{ name: tool }];
  const steps = [{ title: first, instruction: one }, { title: second, instruction: two }];
  const meta = { createdAt: new Date(), updatedAt: new Date(), schemaVersion: 1, revision: 1 };
  const batch = db.batch();
  const shape = count ? { structureVersion: 2, structureHasChecks: true, structureCount: count } : {
    materials, tools, tutorial: { order: ['one', 'two'], checked: ['two', 'one'], required: ['one', 'two'],
      steps: { one: steps[0], two: steps[1] } },
  };
  if (count) {
    const row = (kind, position, fields) => batch.create(ref.collection('project_content').doc(kind + '~r' + position),
      { kind, position, id: 'r' + position, ...fields });
    row('materials', 0, materials[0]);
    for (let i = 0; i < count - 1; i++) row('steps', i, {
      title: maximum ? '🌱'.repeat(120) : 'Make panel ' + (i + 1),
      instruction: maximum ? '🌱'.repeat(1200) : 'Fold the cardboard along the scored edge. '.repeat(6),
      isRequired: true, isChecked: true,
    });
  }
  batch.create(ref, { ...meta, ...shape, ownerUid: owner.uid, origin: 'original', title: title ?? name,
    description: maximum ? '🌱'.repeat(10000) : description, progressStatus: 'completed',
    totalSteps: count ? count - 1 : 2, completedSteps: count ? count - 1 : 2, documentationEnabled: true });
  batch.create(db.doc('publication_fixtures/' + projectId), { syntheticOwner: owner.uid });
  batch.create(ref.collection('progress_logs').doc('p'.repeat(24)), { ...meta, note: 'PRIVATE NOTE', mediaId: '' });
  const files = {};
  for (const [i, slot] of ['cover', 'result'].entries()) {
    const mediaId = randomUUID().replaceAll('-', '').slice(0, 24);
    const bytes = await sharp(fileURLToPath(new URL('./fixtures/workshop.png', import.meta.url)))
      .extract({ left: i * 768 + 6, top: index * 341 + 6, width: 756, height: 329 })
      .jpeg({ quality: 92 }).withExif({ IFD0: { Artist: 'PRIVATE EXIF' } }).toBuffer();
    const file = bucket.file('private/' + owner.uid + '/projects/' + projectId + '/' + mediaId);
    const saveFixture = () => file.save(bytes, { resumable: false, contentType: 'image/jpeg' });
    try {
      await saveFixture();
    } catch (error) {
      // Only repeat the identical, unreferenced emulator fixture on a socket abort.
      // Never retry an assertion, the batch commit or a publication command.
      if (error.code !== 'ECONNABORTED') throw error;
      console.warn('Retrying one interrupted synthetic Storage fixture upload');
      await saveFixture();
    }
    const ticket = ref.collection('media_tickets').doc(mediaId);
    const link = ref.collection('project_' + slot).doc(slot);
    batch.create(ticket, { ...meta, slot, authorUid: owner.uid, mediaState: 'staged',
      contentType: 'image/jpeg', byteCount: bytes.length });
    batch.create(link, { ...meta, mediaId });
    files[slot] = { file, ticket, link, bytes };
  }
  await batch.commit();
  return { ref, files, token: owner.token, input: { projectId, revision: 1, categoryId, difficulty,
    cover: true, result: true, operation: 'preview' } };
}

export async function requestFor(f) {
  const { preview, publicationRevision } = ok(await call(f.token, f.input));
  return { ...f.input, operation: 'publish', preview, publicationRevision, requestId: randomUUID() };
}
export async function publish(f) {
  return ok(await call(f.token, await requestFor(f)));
}
export async function gallery() {
  for (const [index, name] of [[2, 'Ravi Tan'], [1, 'Mei Lim'], [0, 'Aina Noor']]) {
    await publish(await fixture(await person(name), index));
  }
  await close();
}
