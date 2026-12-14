import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { after, before, test } from 'node:test';

const project = 'demo-upcycle';
assert.equal(process.env.GCLOUD_PROJECT, project);
function origin(name) {
  const host = process.env[name];
  assert.match(host ?? '', /^127\.0\.0\.1:\d{1,5}$/);
  return 'http://' + host;
}
const auth = origin('FIREBASE_AUTH_EMULATOR_HOST');
const firestore = origin('FIRESTORE_EMULATOR_HOST');
const functions = origin('UPCYCLE_FUNCTIONS_EMULATOR_HOST');
const database = 'projects/' + project + '/databases/(default)/documents';
const documents = firestore + '/v1/' + database;
const commandUrl = functions + '/' + project + '/us-central1/privateProjectStructure';
const ids = [];
const people = [];
let owner;
let foreign;

async function request(url, { method = 'GET', token, body } = {}) {
  const response = await fetch(url, {
    method, redirect: 'error', signal: AbortSignal.timeout(15000),
    headers: {
      ...(token ? { Authorization: 'Bearer ' + token } : {}),
      ...(body ? { 'Content-Type': 'application/json' } : {}),
    },
    body: body && JSON.stringify(body),
  });
  return { status: response.status, body: await response.json() };
}

function wire(item) {
  if (typeof item === 'string') return { stringValue: item };
  if (typeof item === 'boolean') return { booleanValue: item };
  if (typeof item === 'number') {
    return Number.isInteger(item) ? { integerValue: String(item) } : { doubleValue: item };
  }
  if (Array.isArray(item)) return { arrayValue: { values: item.map(wire) } };
  return { mapValue: { fields: fields(item) } };
}
const fields = values => Object.fromEntries(Object.entries(values).map(([key, value]) => [key, wire(value)]));

function write(token, path, data, update = false) {
  return request(documents + ':commit', {
    token, method: 'POST', body: { writes: [{
      update: { name: database + '/' + path, fields: fields(data) },
      currentDocument: { exists: update },
      ...(update ? { updateMask: { fieldPaths: Object.keys(data) } } : {}),
      updateTransforms: (update ? ['updatedAt'] : ['createdAt', 'updatedAt'])
        .map(fieldPath => ({ fieldPath, setToServerValue: 'REQUEST_TIME' })),
    }] },
  });
}

function expect(response, status) {
  assert.equal(response.status, status, JSON.stringify(response.body.error ?? {}));
  return response.body;
}

function authCall(operation, body) {
  return request(auth + '/identitytoolkit.googleapis.com/v1/accounts:' + operation + '?key=demo-only',
    { method: 'POST', body });
}

function command(token, projectId, operation, params = {}) {
  return request(commandUrl, {
    method: 'POST', token,
    body: { data: { projectId, operation, ...params } },
  });
}

const material = (id, name, unit) => ({ id, name, quantity: 2, unit });
const tool = (id, name) => ({ id, name });
const step = (id, title, isRequired = true) =>
  ({ id, title, instruction: 'Use reclaimed material.', isRequired });
const draft = content => ({ title: 'Reclaimed storage crate', description: 'A workshop draft.', content });

function newId() {
  const id = owner.uid + '~' + randomUUID();
  ids.push(id);
  return id;
}

async function fire(token, id, relative = '') {
  return request(documents + '/projects/' + id + relative, { token });
}

async function signIn(person) {
  return expect(await authCall('signInWithPassword', person.credentials), 200).idToken;
}

before(async () => {
  for (const label of ['owner', 'other']) {
    const credentials = { email: label + '-' + randomUUID() + '@example.test', password: randomUUID(), returnSecureToken: true };
    const account = expect(await authCall('signUp', credentials), 200);
    people.push({ uid: account.localId, token: account.idToken, credentials });
  }
  [owner, foreign] = people;
  for (const person of people) {
    expect(await write(person.token, 'users/' + person.uid, {
      displayName: 'Synthetic Versioned Tester', lastWorkspace: 'community', accountStatus: 'active', schemaVersion: 1,
    }), 200);
  }
});

after(async () => {
  for (const id of ids) {
    for (const collection of ['project_content', 'progress_logs', 'media_tickets', 'project_cover']) {
      const listed = expect(await fire('owner', id, '/' + collection), 200).documents ?? [];
      for (const doc of listed) {
        assert.ok(doc.name.startsWith(database + '/projects/' + id + '/' + collection + '/'));
        expect(await request(firestore + '/v1/' + doc.name, {
          token: 'owner', method: 'DELETE',
        }), 200);
      }
    }
    expect(await request(documents + '/projects/' + id, { token: 'owner', method: 'DELETE' }), 200);
  }
  for (const person of people) {
    expect(await request(documents + '/users/' + person.uid, { token: 'owner', method: 'DELETE' }), 200);
    expect(await authCall('delete', { idToken: person.token }), 200);
  }
});

test('migrates confirmed legacy data on a larger save and preserves authorization, ordering, media references and lifecycle', async () => {
  const id = newId();
  const root = 'projects/' + id;
  const legacyMaterial = material('legacy-0', 'Plywood offcuts', 'sheets');
  const legacyTool = tool('legacy-0', 'Clamp');
  const steps = [step('cut', 'Cut plywood'), step('join', 'Join panels'), step('label', 'Label', false)];
  const order = steps.map(item => item.id);
  const tutorial = {
    order, checked: [], required: ['cut', 'join'],
    steps: Object.fromEntries(steps.map(item => [item.id, { title: item.title, instruction: item.instruction }])),
  };
  const { id: _materialId, ...oldMaterial } = legacyMaterial;
  const { id: _toolId, ...oldTool } = legacyTool;
  expect(await write(owner.token, root, {
    ownerUid: owner.uid, origin: 'original', schemaVersion: 1, revision: 1, title: 'Reclaimed storage crate',
    description: '', progressStatus: 'not_started', totalSteps: 2, completedSteps: 0,
    materials: [oldMaterial], tools: [oldTool], tutorial,
  }), 200);
  expect(await write(owner.token, root, {
    revision: 2, tutorial: {...tutorial, checked: ['cut']}, progressStatus: 'in_progress', completedSteps: 1,
  }, true), 200);
  expect(await write(owner.token, root, { revision: 3, documentationEnabled: true }, true), 200);
  const media = 'A'.repeat(24);
  expect(await write(owner.token, root + '/media_tickets/' + media, {
    authorUid: owner.uid, slot: 'cover', contentType: 'image/png', byteCount: 16,
    mediaState: 'staged', schemaVersion: 1, revision: 1,
  }), 200);
  expect(await write(owner.token, root + '/project_cover/cover', {
    mediaId: media, schemaVersion: 1, revision: 1,
  }), 200);
  const initialCover = expect(await fire(owner.token, id, '/project_cover/cover'), 200);
  const legacy = expect(await fire(owner.token, id), 200).fields;
  assert.ok(legacy.tutorial);
  assert.equal(legacy.structureVersion, undefined);
  const content = {
    materials: [legacyMaterial, material('screws', 'Wood screws', 'pieces'), material('paint', 'Paint', 'mL')],
    tools: [legacyTool, tool('drill', 'Drill')],
    steps: [steps[1], steps[0], steps[2]],
  };
  assert.equal(Object.values(content).flat().length, 8);
  expect(await command(undefined, id, 'read', { revision: 3 }), 401);
  expect(await command(foreign.token, id, 'save', { revision: 3, draft: draft(content) }), 403);
  expect(await command(owner.token, id, 'save', { revision: 2, draft: draft(content) }), 409);
  expect(await command(owner.token, id, 'save', {
    revision: 3, draft: draft({...content, steps: [{ ...steps[0], isChecked: true }]}),
  }), 400);
  expect(await command(owner.token, id, 'save', { revision: 3, draft: draft(content) }), 200);

  const migrated = expect(await fire(owner.token, id), 200).fields;
  assert.equal(migrated.structureVersion.integerValue, '2');
  assert.equal(migrated.revision.integerValue, '4');
  assert.equal(migrated.completedSteps.integerValue, '1');
  assert.equal(migrated.documentationEnabled.booleanValue, true);
  assert.deepEqual(migrated.createdAt, legacy.createdAt);
  assert.deepEqual(migrated.ownerUid, legacy.ownerUid);
  for (const field of ['tutorial', 'materials', 'tools', 'publicationId']) assert.equal(migrated[field], undefined);
  assert.deepEqual(expect(await fire(owner.token, id, '/project_cover/cover'), 200), initialCover);
  expect(await fire(owner.token, id, '/project_content/steps~cut'), 403);
  expect(await fire(foreign.token, id), 403);
  expect(await command(foreign.token, id, 'read', { revision: 4 }), 403);
  expect(await write(owner.token, root + '/project_content/steps~injected', { title: 'Injection' }), 403);
  expect(await write(owner.token, root, {
    revision: 5, progressStatus: 'completed', completedSteps: 2,
  }, true), 403);
  expect(await write(owner.token, root, { revision: 5, ownerUid: foreign.uid }, true), 403);
  expect(await command(owner.token, id, 'complete', { revision: 4 }), 400);
  const token = await signIn(owner);
  const restored = expect(await command(token, id, 'read', { revision: 4 }), 200).result;
  assert.deepEqual(restored.steps.map(item => item.id), ['join', 'cut', 'label']);
  assert.deepEqual(restored.steps.filter(item => item.isChecked).map(item => item.id), ['cut']);
  const competing = await Promise.all(['join', 'label'].map(stepId => command(token, id, 'check',
    { revision: 4, stepId, checked: true })));
  assert.deepEqual(competing.map(item => item.status).sort(), [200, 409]);
  let revision = 5;
  if (competing[0].status !== 200) {
    expect(await command(token, id, 'check', { revision, stepId: 'join', checked: true }), 200);
    revision++;
  }
  expect(await command(token, id, 'complete', { revision }), 200);
  expect(await command(token, id, 'check', { revision: ++revision, stepId: 'cut', checked: false }), 403);
  expect(await command(token, id, 'reopen', { revision }), 200);
  expect(await command(token, id, 'delete', { revision: ++revision }), 403);
  assert.equal(expect(await fire(token, id), 200).fields.progressStatus.stringValue, 'in_progress');
});

test('new versioned drafts preserve empty checklist denial and support scoped standalone cleanup', async () => {
  const id = newId();
  const content = {
    materials: Array.from({ length: 9 }, (_, n) => material('wood-' + n, 'Reclaimed board ' + n, 'pieces')),
    tools: [],
    steps: [step('note', 'Record condition', false)],
  };
  expect(await command(owner.token, id, 'create', { draft: draft(content) }), 200);
  expect(await command(owner.token, id, 'create', { draft: draft(content) }), 409);
  assert.equal(expect(await command(owner.token, id, 'read', { revision: 1 }), 200).result.materials.length, 9);
  expect(await command(owner.token, id, 'complete', { revision: 1 }), 400);
  expect(await request(documents + '/projects/' + id, { token: owner.token, method: 'DELETE' }), 403);
  expect(await command(foreign.token, id, 'delete', { revision: 1 }), 403);
  expect(await command(owner.token, id, 'delete', { revision: 1 }), 200);
  expect(await fire(owner.token, id), 404);
  assert.deepEqual(expect(await fire('owner', id, '/project_content'), 200).documents ?? [], []);
});

test('a versioned project can enable documentation without opening client structure or progress writes', async () => {
  const id = newId();
  const root = 'projects/' + id;
  expect(await command(owner.token, id, 'create', {
    draft: draft({ materials: [], tools: [], steps: [step('start', 'Prepare materials')] }),
  }), 200);
  expect(await write(foreign.token, root, { revision: 2, documentationEnabled: true }, true), 403);
  expect(await write(owner.token, root, {
    revision: 2, documentationEnabled: true, progressStatus: 'completed',
  }, true), 403);
  expect(await write(owner.token, root, { revision: 2, documentationEnabled: true }, true), 200);
  const note = root + '/progress_logs/' + 'N'.repeat(24);
  expect(await write(owner.token, note, {
    note: 'Checked the reclaimed material.', mediaId: '', revision: 1, schemaVersion: 1,
  }), 200);
  expect(await request(documents + '/' + note, { token: foreign.token }), 403);
  expect(await command(owner.token, id, 'delete', { revision: 2 }), 403);
  const restored = expect(await command(owner.token, id, 'read', { revision: 2 }), 200).result;
  assert.deepEqual(restored.steps.map(item => item.id), ['start']);
});
