import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';

const project = 'demo-upcycle';
const address = process.env.FIRESTORE_EMULATOR_HOST;
assert.equal(process.env.GCLOUD_PROJECT, project, 'Run under the demo-upcycle emulator.');
assert.match(address ?? '', /^127\.0\.0\.1:[0-9]{1,5}$/, 'A loopback Firestore emulator is required.');
const [mode = '--dry-run', ...extra] = process.argv.slice(2);
assert.ok(['--apply', '--dry-run'].includes(mode) && extra.length === 0,
  'Specify --dry-run or --apply.');

const root = 'http://' + address + '/v1/projects/' + project +
  '/databases/(default)/documents/demo_projects';
const catalog = JSON.parse(await readFile(new URL('./demo_project_catalog.json', import.meta.url)));
assert.equal(catalog.length, 5);
assert.equal(new Set(catalog.map(item => item.id)).size, catalog.length);

function wire(value) {
  return Array.isArray(value)
    ? { arrayValue: { values: value.map(wire) } }
    : { stringValue: value };
}

function fields(record) {
  return {
    ...Object.fromEntries(Object.entries(record).map(([name, value]) => [name, wire(value)])),
    dataset: wire('upcycle-prototype-v1'),
    schemaVersion: { integerValue: '1' },
  };
}

function fetchDocument(url, options = {}) {
  return fetch(url, {
    ...options,
    redirect: 'error',
    signal: AbortSignal.timeout(10000),
    // The emulator provides this administrator credential locally.
    headers: { Authorization: 'Bearer owner', 'Content-Type': 'application/json' },
  });
}

async function existing(record) {
  const response = await fetchDocument(root + '/' + record.id);
  if (response.status === 404) return false;
  assert.equal(response.status, 200, 'Read demo entry ' + record.id);
  assert.deepEqual((await response.json()).fields, fields(record),
    'Existing demo entry differs and requires review: ' + record.id);
  return true;
}

const missing = [];
for (const record of catalog) {
  assert.match(record.id, /^[a-z][a-z0-9-]+$/);
  if (!await existing(record)) missing.push(record);
}
if (mode === '--dry-run') {
  console.log('Demo catalog dry run: ' + missing.length + ' to create, ' +
    (catalog.length - missing.length) + ' already present.');
} else {
  let created = 0;
  for (const record of missing) {
    const response = await fetchDocument(root + '?documentId=' + encodeURIComponent(record.id), {
      method: 'POST',
      body: JSON.stringify({ fields: fields(record) }),
    });
    if (response.status === 409) {
      assert.equal(await existing(record), true, 'Verify concurrent create ' + record.id);
    } else {
      assert.equal(response.status, 200, 'Create demo entry ' + record.id);
      created++;
    }
  }
  for (const record of catalog) assert.equal(await existing(record), true);
  console.log('Demo catalog verified: ' + created + ' created, ' +
    (catalog.length - created) + ' already present.');
}
