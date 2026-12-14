
import assert from 'node:assert/strict';
import { randomBytes, randomUUID } from 'node:crypto';
import { after, before, test } from 'node:test';

const project = 'demo-upcycle';
assert.equal(process.env.GCLOUD_PROJECT, project, 'Run with the Upcycle demo project.');

function localOrigin(variable) {
  const address = process.env[variable];
  assert.match(address ?? '', /^(127\.0\.0\.1|localhost):[0-9]{1,5}$/, variable);
  return 'http://' + address;
}

const auth = localOrigin('FIREBASE_AUTH_EMULATOR_HOST');
const firestore = localOrigin('FIRESTORE_EMULATOR_HOST');
const database = 'projects/' + project + '/databases/(default)';
const documents = firestore + '/v1/' + database + '/documents';
const run = randomUUID();
const fixturePaths = new Set();
const identities = [];
let sequence = 0;
let alice;
let bob;
let aliceProject;
let bobProject;
let newerAliceProject;

async function request(url, { token, method = 'GET', body } = {}) {
  const headers = {};
  if (token) headers.Authorization = 'Bearer ' + token;
  if (body) headers['Content-Type'] = 'application/json';
  const response = await fetch(url, {
    method, headers, body: body && JSON.stringify(body),
    redirect: 'error', signal: AbortSignal.timeout(15000),
  });
  return { status: response.status, body: await response.json() };
}

function assertStatus(response, status, label) {
  assert.equal(response.status, status,
    label + ' (Firestore/Auth status ' + (response.body.error?.status ?? 'none') + ')');
  if (status === 403) assert.equal(response.body.error.status, 'PERMISSION_DENIED');
  return response.body;
}

function authCall(operation, body) {
  return request(auth + '/identitytoolkit.googleapis.com/v1/accounts:' +
    operation + '?key=demo-only', { method: 'POST', body });
}

async function identity(label) {
  const credentials = {
    email: run + '-' + label + '@example.test',
    password: randomUUID(),
    returnSecureToken: true,
  };
  const created = assertStatus(await authCall('signUp', credentials), 200, 'Synthetic signup');
  identities.push(created.idToken);
  const signedIn = assertStatus(await authCall('signInWithPassword', credentials), 200, 'Synthetic signin');
  assert.equal(signedIn.localId, created.localId);
  return { uid: signedIn.localId, token: signedIn.idToken, path: 'users/' + signedIn.localId };
}

function value(data) {
  if (typeof data === 'string') return { stringValue: data };
  if (typeof data === 'boolean') return { booleanValue: data };
  if (Number.isInteger(data)) return { integerValue: String(data) };
  if (typeof data === 'number') return { doubleValue: data };
  return data; // Explicit wire types for timestamp and malformed fixtures.
}

function write(token, path, values, {
  update = false,
  serverTimes = update ? ['updatedAt'] : ['createdAt', 'updatedAt'],
} = {}) {
  fixturePaths.add(path);
  if (!update && /\/(progress_logs|project_cover|media_tickets)\//.test(path)) {
    values = { schemaVersion: 1, ...values };
  }
  const fields = Object.fromEntries(Object.entries(values).map(([key, raw]) => [key, value(raw)]));
  const change = {
    update: { name: database + '/documents/' + path, fields },
    currentDocument: { exists: update },
    updateTransforms: serverTimes.map(fieldPath => ({ fieldPath, setToServerValue: 'REQUEST_TIME' })),
  };
  if (update) change.updateMask = { fieldPaths: Object.keys(fields) };
  return request(documents + ':commit', { token, method: 'POST', body: { writes: [change] } });
}

const get = (token, path) => request(documents + '/' + path, { token });
const remove = (token, path) => request(documents + '/' + path, { token, method: 'DELETE' });

function profile(overrides) {
  return {
    displayName: 'Synthetic fixture', lastWorkspace: 'community',
    accountStatus: 'active', schemaVersion: 1, ...overrides,
  };
}

function draft(uid, overrides) {
  return {
    ownerUid: uid, title: 'Synthetic draft', description: '',
    origin: 'original', progressStatus: 'not_started', completedSteps: 0,
    totalSteps: 0, revision: 1, schemaVersion: 1, ...overrides,
  };
}

function projectPath(person, suffix = String(++sequence)) {
  return 'projects/' + person.uid + '~' + run + '-' + suffix;
}

function query(token, { collection = 'projects', uid, limit = 10, after, progress } = {}) {
  const filters = [];
  if (uid) filters.push({ fieldFilter: {
    field: { fieldPath: 'ownerUid' }, op: 'EQUAL', value: value(uid),
  } });
  if (progress) filters.push({ fieldFilter: {
    field: { fieldPath: 'progressStatus' }, op: 'EQUAL', value: value(progress),
  } });
  const structuredQuery = {
    from: [{ collectionId: collection }],
    orderBy: [
      { field: { fieldPath: 'updatedAt' }, direction: 'DESCENDING' },
      { field: { fieldPath: '__name__' }, direction: 'ASCENDING' },
    ],
  };
  if (limit !== null) structuredQuery.limit = limit;
  if (after) structuredQuery.startAt = {
    before: false, values: [after.fields.updatedAt, { referenceValue: after.name }],
  };
  if (filters.length === 1) structuredQuery.where = filters[0];
  if (filters.length === 2) structuredQuery.where = { compositeFilter: { op: 'AND', filters } };
  return request(documents + ':runQuery', { token, method: 'POST', body: { structuredQuery } });
}

before(async () => {
  alice = await identity('alice');
  bob = await identity('bob');
  for (const person of [alice, bob]) {
    assertStatus(await write(person.token, person.path, profile()), 200, 'Owner creates private profile');
  }
  aliceProject = projectPath(alice);
  bobProject = projectPath(bob);
  assertStatus(await write(alice.token, aliceProject, draft(alice.uid)), 200, 'Alice creates draft');
  assertStatus(await write(bob.token, bobProject, draft(bob.uid)), 200, 'Bob creates draft');
  newerAliceProject = projectPath(alice);
  assertStatus(await write(alice.token, newerAliceProject, draft(alice.uid)), 200, 'Second Alice draft');
});

after(async () => {
  // The emulator-only owner credential is reserved for fixture teardown and
  // the explicit ineligible-draft fixtures below. All assertions of app
  // authorization use an Auth emulator token or a signed-out request.
  const cleanups = await Promise.allSettled([
    ...[...fixturePaths].map(async path => {
      const result = await remove('owner', path);
      assert.ok([200, 404].includes(result.status), 'Remove synthetic Firestore fixture');
    }),
    ...identities.map(async idToken =>
      assertStatus(await authCall('delete', { idToken }), 200, 'Remove synthetic Auth identity')),
  ]);
  assert.ok(cleanups.every(result => result.status === 'fulfilled'), 'Synthetic fixture teardown');
});

test('owner creates, reads and edits a private profile', async () => {
  const record = assertStatus(await get(alice.token, alice.path), 200, 'Own profile read');
  assert.equal(record.fields.lastWorkspace.stringValue, 'community');
  assertStatus(await write(alice.token, alice.path,
    { displayName: 'Bunga 🌿', bio: 'Synthetic description', lastWorkspace: 'education',
      lastEducationContext: 'learning' },
    { update: true }), 200, 'Own profile edit');
  const changed = assertStatus(await get(alice.token, alice.path), 200, 'Read edited profile');
  assert.equal(changed.fields.lastWorkspace.stringValue, 'education');
  assert.equal(changed.fields.lastEducationContext.stringValue, 'learning');
  assert.equal(changed.fields.accountStatus.stringValue, 'active');
  assert.equal(changed.fields.createdAt.timestampValue, record.fields.createdAt.timestampValue);
});

test('owner creates and reads a standalone draft with valid server metadata', async () => {
  const result = assertStatus(await get(alice.token, aliceProject), 200, 'Own draft read');
  assert.equal(result.fields.ownerUid.stringValue, alice.uid);
  assert.equal(result.fields.revision.integerValue, '1');
  assert.equal(result.fields.createdAt.timestampValue, result.fields.updatedAt.timestampValue);
});

test('own missing draft ID reads as absent and foreign missing or existing IDs both deny', async () => {
  assertStatus(await get(alice.token, projectPath(alice)), 404, 'Own missing draft');
  assertStatus(await get(alice.token, projectPath(bob)), 403, 'Foreign missing draft');
  assertStatus(await get(alice.token, bobProject), 403, 'Foreign existing draft');
});

test('owner list is sorted, bounded, pageable and scoped to the owner', async () => {
  const first = assertStatus(await query(alice.token, { uid: alice.uid, limit: 1 }), 200, 'First page')
    .map(result => result.document).filter(Boolean);
  assert.equal(first.length, 1);
  assert.ok(first[0].name.endsWith('/' + newerAliceProject));
  const second = assertStatus(await query(alice.token, {
    uid: alice.uid, limit: 1, after: first[0],
  }), 200, 'Second page').map(result => result.document).filter(Boolean);
  assert.equal(second.length, 1);
  assert.ok(second[0].name.endsWith('/' + aliceProject));
});

test('owner can query drafts by progress with the same limit and order', async () => {
  const rows = assertStatus(await query(alice.token, {
    uid: alice.uid, progress: 'not_started', limit: 100,
  }), 200, 'Owner and progress query').map(result => result.document).filter(Boolean);
  assert.equal(rows.length, 2);
  assert.ok(rows.every(doc => doc.fields.ownerUid.stringValue === alice.uid));
});

test('owner can edit a draft only with the next revision', async () => {
  const path = projectPath(alice);
  assertStatus(await write(alice.token, path, draft(alice.uid)), 200, 'Draft fixture');
  assertStatus(await write(alice.token, path, { title: 'Edited', revision: 2 },
    { update: true }), 200, 'Next revision');
  const result = assertStatus(await get(alice.token, path), 200, 'Read edited draft');
  assert.equal(result.fields.revision.integerValue, '2');
  assert.equal(result.fields.title.stringValue, 'Edited');
});

test('owner can delete an eligible standalone draft', async () => {
  const path = projectPath(alice);
  assertStatus(await write(alice.token, path, draft(alice.uid)), 200, 'Draft fixture');
  assertStatus(await remove(alice.token, path), 200, 'Owner draft deletion');
  assertStatus(await get(alice.token, path), 404, 'Confirmed absence after deletion');
});

test('signed-out clients cannot read, list, create, update or delete', async () => {
  assertStatus(await get(null, alice.path), 403, 'Signed-out profile read');
  assertStatus(await get(null, aliceProject), 403, 'Signed-out draft read');
  assertStatus(await query(null, { uid: alice.uid }), 403, 'Signed-out query');
  assertStatus(await write(null, projectPath(alice), draft(alice.uid)), 403, 'Signed-out create');
  assertStatus(await write(null, aliceProject, { title: 'Blocked', revision: 2 },
    { update: true }), 403, 'Signed-out update');
  assertStatus(await remove(null, aliceProject), 403, 'Signed-out delete');
});

test('another account cannot read, create, update, list or delete private profiles', async () => {
  const otherPath = 'users/' + run;
  assertStatus(await get(bob.token, alice.path), 403, 'Foreign profile read');
  assertStatus(await write(bob.token, otherPath, profile()), 403, 'Foreign profile creation');
  assertStatus(await write(bob.token, alice.path, { bio: 'Blocked' }, { update: true }), 403, 'Foreign profile update');
  assertStatus(await remove(bob.token, alice.path), 403, 'Foreign profile delete');
  assertStatus(await remove(alice.token, alice.path), 403, 'Own profile delete awaits workflow');
  assertStatus(await query(alice.token, { collection: 'users' }), 403, 'Profile list');
});

test('another account cannot read, query, update or delete a foreign draft', async () => {
  assertStatus(await get(bob.token, aliceProject), 403, 'Foreign draft read');
  assertStatus(await query(bob.token, { uid: alice.uid }), 403, 'Foreign owner query');
  assertStatus(await write(bob.token, aliceProject, { title: 'Blocked', revision: 2 },
    { update: true }), 403, 'Foreign draft update');
  assertStatus(await remove(bob.token, aliceProject), 403, 'Foreign draft delete');
});

test('project queries require the owner constraint and an explicit valid limit', async () => {
  assertStatus(await query(alice.token), 403, 'Unscoped query');
  assertStatus(await query(alice.token, { uid: alice.uid, limit: null }), 403, 'No limit');
  assertStatus(await query(alice.token, { uid: alice.uid, limit: 101 }), 403, 'Oversized limit');
});

test('project creation rejects forged ownership, foreign or unscoped IDs and absent profiles', async () => {
  assertStatus(await write(alice.token, projectPath(alice), draft(bob.uid)), 403, 'Forged owner');
  assertStatus(await write(alice.token, projectPath(bob), draft(alice.uid)), 403, 'Foreign ID namespace');
  assertStatus(await write(alice.token, 'projects/' + run, draft(alice.uid)), 403, 'Unscoped ID');
  const uninitialized = await identity('uninitialized');
  assertStatus(await write(uninitialized.token, projectPath(uninitialized),
    draft(uninitialized.uid)), 403, 'Owner profile required');
});

test('ownership and protected project fields cannot be changed', async () => {
  for (const fields of [
    { ownerUid: bob.uid }, { origin: 'remake' }, { schemaVersion: 2 },
    { createdAt: { timestampValue: '2026-01-01T00:00:00Z' } },
    { coverPath: 'synthetic/path' }, { unknown: true },
  ]) {
    assertStatus(await write(alice.token, aliceProject, { revision: 2, ...fields },
      { update: true }), 403, 'Protected field update ' + Object.keys(fields)[0]);
  }
});

test('profile initialization rejects privileged status, workspace, avatar and unknown fields', async () => {
  const identityWithoutProfile = await identity('profile-validation');
  for (const fields of [
    { accountStatus: 'admin' }, { lastWorkspace: 'education' },
    { lastEducationContext: 'teaching' },
    { avatarPath: 'synthetic/private/path' }, { educatorVerified: true }, { admin: true },
  ]) {
    assertStatus(await write(identityWithoutProfile.token, identityWithoutProfile.path,
      profile(fields)), 403, 'Protected profile create ' + Object.keys(fields)[0]);
  }
});

test('profile editing rejects privilege escalation and protected fields', async () => {
  for (const fields of [
    { admin: true }, { role: 'reviewer' }, { educatorVerified: true },
    { studentEligible: true }, { reviewer: true }, { lastEducationContext: 'admin' },
    { accountStatus: 'suspended' }, { avatarPath: 'synthetic/private/path' },
    { schemaVersion: 2 }, { uid: bob.uid },
  ]) {
    assertStatus(await write(alice.token, alice.path, fields, { update: true }), 403,
      'Protected profile field ' + Object.keys(fields)[0]);
  }
});

test('invalid profile schema, required fields and field types deny', async () => {
  const uninitialized = await identity('profile-schema');
  const missing = profile();
  delete missing.displayName;
  for (const fields of [
    missing, profile({ displayName: 4 }), profile({ displayName: '  ' }),
    profile({ displayName: '\u00a0\u000b\u0085\u3000\ufeff' }),
    profile({ bio: false }), profile({ schemaVersion: 2 }),
    profile({ displayName: 'x'.repeat(81) }), profile({ bio: 'x'.repeat(1001) }),
  ]) {
    assertStatus(await write(uninitialized.token, uninitialized.path, fields), 403, 'Invalid profile structure');
  }
});

test('invalid project schema, required fields and field types deny', async () => {
  const missing = draft(alice.uid);
  delete missing.description;
  for (const fields of [
    missing, draft(alice.uid, { description: false }), draft(alice.uid, { ownerUid: 42 }),
    draft(alice.uid, { schemaVersion: 2 }), draft(alice.uid, { title: 'x'.repeat(161) }),
    draft(alice.uid, { description: 'x'.repeat(10001) }), draft(alice.uid, { totalSteps: -1 }),
    draft(alice.uid, { unexpected: true }),
  ]) {
    assertStatus(await write(alice.token, projectPath(alice), fields), 403, 'Invalid draft structure');
  }
});

test('initial and updated timestamps must be authoritative', async () => {
  const clientTime = { timestampValue: '2026-01-01T00:00:00Z' };
  const uninitialized = await identity('profile-timestamps');
  for (const [token, path, fields] of [
    [alice.token, projectPath(alice), draft(alice.uid)],
    [uninitialized.token, uninitialized.path, profile()],
  ]) {
    assertStatus(await write(token, path, fields, { serverTimes: [] }), 403, 'Missing timestamps');
    assertStatus(await write(token, path, { ...fields, createdAt: clientTime, updatedAt: clientTime },
      { serverTimes: [] }), 403, 'Client-authored timestamps');
  }
  assertStatus(await write(alice.token, aliceProject, { revision: 2, updatedAt: clientTime },
    { update: true, serverTimes: [] }), 403, 'Client-authored project update time');
  assertStatus(await write(alice.token, alice.path, { bio: 'Blocked', updatedAt: clientTime },
    { update: true, serverTimes: [] }), 403, 'Client-authored profile update time');
});

test('initial, missing, invalid, stale and skipped revisions deny', async () => {
  for (const revision of [0, 2, '1', 1.5]) {
    assertStatus(await write(alice.token, projectPath(alice), draft(alice.uid, { revision })), 403, 'Invalid start revision');
  }
  for (const fields of [{}, { revision: 1 }, { revision: 3 }, { revision: '2' }, { revision: 1.5 }]) {
    assertStatus(await write(alice.token, aliceProject, { title: 'Blocked', ...fields },
      { update: true }), 403, 'Invalid next revision');
  }
});

test('client cannot create or transition progress, remake, publishing or managed relationships', async () => {
  for (const fields of [
    { progressStatus: 'in_progress' }, { progressStatus: 'completed' }, { progressStatus: 'draft' },
    { totalSteps: 1 }, { completedSteps: 1 }, { origin: 'remake' },
    { publicationId: 'fixture' }, { classId: 'fixture' }, { assignmentId: 'fixture' },
    { sourcePublicationId: 'fixture' }, { submissionId: 'fixture' },
  ]) {
    assertStatus(await write(alice.token, projectPath(alice), draft(alice.uid, fields)), 403, 'Unsupported draft creation');
    assertStatus(await write(alice.token, aliceProject, { revision: 2, ...fields },
      { update: true }), 403, 'Unsupported draft transition');
  }
});

test('client cannot edit or delete ineligible projects established by trusted fixtures', async () => {
  for (const fields of [
    { progressStatus: 'in_progress', totalSteps: 1 },
    { progressStatus: 'completed', completedSteps: 1, totalSteps: 1 },
    { origin: 'remake', sourcePublicationId: 'fixture' },
    { publicationId: 'fixture' }, { classId: 'fixture', assignmentId: 'fixture' },
    { submissionId: 'fixture' }, { sourceCreatorUid: bob.uid }, { schemaVersion: 2 },
  ]) {
    const path = projectPath(alice);
    assertStatus(await write('owner', path, draft(alice.uid, fields)), 200, 'Privileged fixture setup');
    assertStatus(await get(alice.token, path), 200, 'Owner can read trusted private project');
    assertStatus(await write(alice.token, path, { revision: 2, title: 'Blocked' }, { update: true }), 403, 'Ineligible edit');
    assertStatus(await remove(alice.token, path), 403, 'Ineligible delete');
  }
});

test('future collections and nested resources remain default-deny in both sessions', async () => {
  for (const path of [
    'p203_smoke/' + run, 'capabilities/' + alice.uid, 'educator_requests/' + run,
    'publications/' + run, 'public_profiles/' + alice.uid, 'classes/' + run,
    'classes/' + run + '/members/' + alice.uid,
    'classes/' + run + '/assignments/' + run + '/submissions/' + alice.uid,
    'classes/' + run + '/assignments/' + run + '/submissions/' + alice.uid + '/assessments/' + run,
    'engagement_predictions/' + run, aliceProject + '/steps/' + run,
    alice.path + '/notifications/' + run,
  ]) {
    for (const token of [null, alice.token]) {
      assertStatus(await get(token, path), 403, 'Unsupported collection read');
      assertStatus(await write(token, path, { synthetic: true }), 403, 'Unsupported collection write');
    }
  }
});

function wireStructureValue(data) {
  if (Array.isArray(data)) return { arrayValue: { values: data.map(wireStructureValue) } };
  if (data && typeof data === 'object') {
    return { mapValue: { fields: Object.fromEntries(Object.entries(data)
      .map(([key, entry]) => [key, wireStructureValue(entry)])) } };
  }
  return value(data);
}

const stepDefinition = { title: 'Fasten the join', instruction: 'Tie a secure knot.' };
const tutorialFixture = {
  order: ['cut', 'tie', 'label'],
  steps: {
    cut: { title: 'Cut the cloth', instruction: 'Cut one square.' },
    tie: stepDefinition,
    label: { title: 'Add a label', instruction: 'Mark the sample label.' },
  },
  required: ['cut', 'tie'],
  checked: [],
};

function structured(tutorial = tutorialFixture, overrides = {}) {
  const count = tutorial.checked.filter(id => tutorial.required.includes(id)).length;
  return {
    tutorial: wireStructureValue(tutorial),
    materials: wireStructureValue([{ name: 'Scrap cloth', quantity: 1.5, unit: 'metres' }]),
    tools: wireStructureValue([{ name: 'Scissors' }]),
    completedSteps: count,
    totalSteps: tutorial.required.length,
    progressStatus: count === 0 ? 'not_started' : 'in_progress',
    ...overrides,
  };
}

async function newStructured(tutorial = tutorialFixture) {
  const path = projectPath(alice);
  assertStatus(await write(alice.token, path, draft(alice.uid, structured(tutorial))), 200,
    'Create an unchecked structured private draft');
  return path;
}

test('owner attaches bounded structure to a legacy draft and persists the full-size order', async () => {
  const path = projectPath(alice);
  assertStatus(await write(alice.token, path, draft(alice.uid)), 200, 'Create B4-01 draft');
  const ids = Array.from({ length: 4 }, (_, index) => 'step-' + index);
  const tutorial = {
    order: ids, steps: Object.fromEntries(ids.map(id => [id, stepDefinition])),
    required: ids, checked: [],
  };
  const full = structured(tutorial, {
    materials: wireStructureValue(ids.slice(0, 1).map(name => ({ name, quantity: 1, unit: 'piece' }))),
    tools: wireStructureValue([]),
  });
  assertStatus(await write(alice.token, path, { revision: 2, ...full }, { update: true }),
    200, 'Owner saves five entries combining the most expensive sections');
  const order = [...ids].reverse();
  assertStatus(await write(alice.token, path, {
    revision: 3, tutorial: wireStructureValue({ ...tutorial, order }),
  }, { update: true }), 200, 'Persist new order without changing stable IDs');
  const stored = assertStatus(await get(alice.token, path), 200, 'Read reordered project');
  assert.deepEqual(stored.fields.tutorial.mapValue.fields.order.arrayValue.values.map(item => item.stringValue), order);
  assert.equal(stored.fields.revision.integerValue, '3');
  assertStatus(await remove(alice.token, path), 200, 'Delete is atomic for an unchecked standalone project');
  assertStatus(await get(alice.token, path), 404, 'No persisted project remains');
  const createdPath = projectPath(alice);
  assertStatus(await write(alice.token, createdPath, draft(alice.uid, full)), 200,
    'The full-size structure can also be created with the draft');
  assertStatus(await write(alice.token, createdPath, {
    revision: 2, tools: wireStructureValue([{ name: 'Saw' }]),
  }, { update: true }), 403, 'The combined entry limit applies to every write');
  for (let index = 0; index < ids.length; index++) {
    const checked = { ...tutorial, checked: ids.slice(0, index + 1) };
    assertStatus(await write(alice.token, createdPath, {
      revision: index + 2,
      tutorial: wireStructureValue(checked),
      completedSteps: index + 1,
      progressStatus: 'in_progress',
    }, { update: true }), 200, 'The maximum-size checklist accepts each authorized toggle');
  }
  assertStatus(await write(alice.token, createdPath, { revision: 6, progressStatus: 'completed' },
    { update: true }), 200, 'The maximum-size valid checklist can be completed');
  assertStatus(await write(alice.token, createdPath, { revision: 7, progressStatus: 'in_progress' },
    { update: true }), 200, 'The maximum-size completed project can be reopened');
  const short = { order: [ids[0]], steps: { [ids[0]]: stepDefinition },
    required: [ids[0]], checked: [] };
  const supplies = structured(short, {
    materials: wireStructureValue(ids.map(name => ({ name, quantity: 1, unit: 'piece' }))),
    tools: wireStructureValue([]),
  });
  assertStatus(await write(alice.token, createdPath, { ...supplies, revision: 8 },
    { update: true }), 200, 'An existing max-size project can replace all content and reset its checks');
  const tools = structured(short, {
    materials: wireStructureValue([]), tools: wireStructureValue(ids.map(name => ({ name }))),
  });
  assertStatus(await write(alice.token, createdPath, { ...tools, revision: 9 },
    { update: true }), 200, 'The limit allows four tools and a tutorial step');
});

test('structured fields validate every item, all identifiers, membership and size limits', async () => {
  const path = await newStructured();
  const tools = Array.from({ length: 4 }, (_, index) => ({ name: index === 3 ? '' : 'Tool ' + index }));
  const suppliesPath = await newStructured({ order: [], steps: {}, required: [], checked: [] });
  assertStatus(await write(alice.token, suppliesPath, { revision: 2, tools: wireStructureValue(tools) },
    { update: true }), 403, 'Invalid last entry is denied even with room for all tools');
  for (const changes of [
    { materials: wireStructureValue([{ name: 'Wood', quantity: 0, unit: 'piece' }]) },
    { materials: wireStructureValue([{ name: 'Wood', quantity: '1', unit: 'piece' }]) },
    { materials: wireStructureValue([{ name: '\u00a0\ufeff', quantity: 1, unit: 'piece' }]) },
    { tools: wireStructureValue(tools) },
    { tools: wireStructureValue([...tools, { name: 'Extra' }]) },
    { tutorial: wireStructureValue({ ...tutorialFixture, order: ['tie', 'tie', 'label'] }) },
    { tutorial: wireStructureValue({ ...tutorialFixture, required: ['missing'] }) },
    { tutorial: wireStructureValue({ ...tutorialFixture, required: ['tie', 'tie'] }) },
    { tutorial: wireStructureValue({ ...tutorialFixture, checked: ['missing'] }) },
    { tutorial: wireStructureValue({ ...tutorialFixture, steps: { ...tutorialFixture.steps,
      tie: { ...stepDefinition, imagePath: 'fake/path' },
    } }) },
    { tutorial: wireStructureValue({ ...tutorialFixture, steps: { ...tutorialFixture.steps,
      tie: { ...stepDefinition, instruction: ' ' },
    } }) },
    { tutorial: wireStructureValue({ ...tutorialFixture, steps: { ...tutorialFixture.steps,
      tie: { ...stepDefinition, instruction: 'x'.repeat(1201) },
    } }) },
  ]) {
    assertStatus(await write(alice.token, path, { revision: 2, ...changes }, { update: true }),
      403, 'Malformed structure is denied');
  }
  const invalidCreate = structured({ ...tutorialFixture, checked: ['label'] });
  assertStatus(await write(alice.token, projectPath(alice), draft(alice.uid, invalidCreate)), 403,
    'Initial create cannot precheck steps');
});

test('checklist counters are authoritative for required steps and each toggle is isolated', async () => {
  const path = await newStructured();
  for (const fields of [
    { completedSteps: 2, progressStatus: 'in_progress' },
    { totalSteps: 0 },
    structured({ ...tutorialFixture, checked: ['cut', 'tie'] }),
    structured({ ...tutorialFixture, checked: ['cut'] }, { title: 'Bundled content edit' }),
    structured({ ...tutorialFixture, checked: ['label'] }, { completedSteps: 1 }),
  ]) {
    assertStatus(await write(alice.token, path, { ...fields, revision: 2 }, { update: true }),
      403, 'Counter, combined update or bulk checkbox manipulation denied');
  }
  const optional = { ...tutorialFixture, checked: ['label'] };
  assertStatus(await write(alice.token, path, { ...structured(optional), revision: 2 }, { update: true }),
    200, 'Optional check leaves required progress at zero');
  assertStatus(await remove(alice.token, path), 403, 'A project with checked steps is ineligible for draft deletion');
  const first = { ...tutorialFixture, checked: ['label', 'cut'] };
  assertStatus(await write(alice.token, path, { ...structured(first), revision: 3 }, { update: true }),
    200, 'Required check moves progress to in progress');
  const stored = assertStatus(await get(alice.token, path), 200, 'Read required counter');
  assert.equal(stored.fields.progressStatus.stringValue, 'in_progress');
  assert.equal(stored.fields.completedSteps.integerValue, '1');

  const edited = { ...first, steps: { ...first.steps, cut: {
    ...first.steps.cut, instruction: 'Changed acceptance instructions.',
  } } };
  assertStatus(await write(alice.token, path, { ...structured(edited), revision: 4 }, { update: true }),
    403, 'A changed instruction cannot keep its previous check');
  assertStatus(await write(alice.token, path, {
    ...structured({ ...edited, checked: ['label'] }), revision: 4,
  }, { update: true }), 200, 'Changing an instruction clears its check');
});

test('completion denies empty, optional-only, incomplete and combined checklist writes', async () => {
  const empty = projectPath(alice);
  assertStatus(await write(alice.token, empty, draft(alice.uid)), 200, 'Old empty draft');
  const optional = await newStructured({ ...tutorialFixture, required: [] });
  const incomplete = await newStructured();
  for (const path of [empty, optional, incomplete]) {
    assertStatus(await write(alice.token, path, { revision: 2, progressStatus: 'completed' },
      { update: true }), 403, 'Direct incomplete completion is denied');
  }
  const first = { ...tutorialFixture, checked: ['cut'] };
  assertStatus(await write(alice.token, incomplete, { ...structured(first), revision: 2 },
    { update: true }), 200, 'One required step checked');
  assertStatus(await write(alice.token, incomplete, {
    ...structured({ ...first, checked: ['cut', 'tie'] }), progressStatus: 'completed', revision: 3,
  }, { update: true }), 403, 'Checking the last step and completing in one write is denied');
});

test('fully checked project requires explicit completion and explicit reopen with preserved checks', async () => {
  const path = await newStructured();
  const relatedSnapshot = 'publications/' + run + '-historical';
  assertStatus(await write('owner', relatedSnapshot, { title: 'Independent historical snapshot' }),
    200, 'Create independent snapshot fixture');
  const previous = assertStatus(await get('owner', relatedSnapshot), 200, 'Read snapshot fixture');
  for (const [revision, checked] of [[2, ['cut']], [3, ['cut', 'tie']]]) {
    assertStatus(await write(alice.token, path, { ...structured({ ...tutorialFixture, checked }), revision },
      { update: true }), 200, 'Complete one required checklist item');
  }
  const ready = assertStatus(await get(alice.token, path), 200, 'Read fully checked draft');
  assert.equal(ready.fields.progressStatus.stringValue, 'in_progress');
  assertStatus(await write(alice.token, path, { progressStatus: 'completed', revision: 4 },
    { update: true }), 200, 'Explicit status-only completion');
  assertStatus(await remove(alice.token, path), 403, 'Completed private draft cannot be deleted');
  assertStatus(await write(alice.token, path, { revision: 5, title: 'Blocked edit' },
    { update: true }), 403, 'Completed project contents are frozen');
  for (const field of ['publicationId', 'classId', 'assignmentId', 'submissionId']) {
    assertStatus(await write(alice.token, path, { progressStatus: 'in_progress', revision: 5, [field]: 'fake' },
      { update: true }), 403, 'Reopening cannot alter protected relationships');
  }
  assertStatus(await write(alice.token, path, { progressStatus: 'in_progress', revision: 5 },
    { update: true }), 200, 'Explicit reopening keeps existing checks');
  const reopened = assertStatus(await get(alice.token, path), 200, 'Read reopened record');
  assert.deepEqual(reopened.fields.tutorial, ready.fields.tutorial);
  assert.deepEqual((await get('owner', relatedSnapshot)).body, previous);
});

test('structured projects enforce owner scope and serialize concurrent revisions', async () => {
  const path = await newStructured();
  assertStatus(await get(bob.token, path), 403, 'Other UID cannot read structured data');
  assertStatus(await write(bob.token, path, { revision: 2, title: 'Foreign edit' }, { update: true }),
    403, 'Other UID cannot edit structured data');
  assertStatus(await write(alice.token, path + '/steps/cut', stepDefinition), 403,
    'Individual child paths remain default-deny');
  const outcomes = await Promise.all([
    write(alice.token, path, { ...structured({ ...tutorialFixture, checked: ['cut'] }), revision: 2 },
      { update: true }),
    write(alice.token, path, { title: 'Concurrent edit', revision: 2 }, { update: true }),
  ]);
  assert.deepEqual(outcomes.map(result => result.status).sort(), [200, 403]);
  const updated = assertStatus(await get(alice.token, path), 200, 'Exactly one revision committed');
  assert.equal(updated.fields.revision.integerValue, '2');
});

const storage = process.env.FIREBASE_STORAGE_EMULATOR_HOST
  ? localOrigin('FIREBASE_STORAGE_EMULATOR_HOST') : null;
const storageRoot = storage && storage + '/v0/b/demo-upcycle.appspot.com/o';
const png = Buffer.from(
  'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAE0lEQVR4nGPQTfN7tS6TAYiBLAApKgXFCJ8ZRAAAAABJRU5ErkJggg==',
  'base64',
);
const objects = new Set();
const secretId = () => randomBytes(18).toString('base64url');
const objectPath = (project, id) => 'private/' + alice.uid + '/' + project + '/' + id;
const objectUrl = object => storageRoot + '/' + encodeURIComponent(object);

function storeRequest(url, token, options = {}) {
  return fetch(url, {
    ...options, redirect: 'error', signal: AbortSignal.timeout(10000),
    headers: {
      ...(token ? { Authorization: token === 'owner' ? 'Bearer owner' : 'Firebase ' + token } : {}),
      ...options.headers,
    },
  });
}

async function startUpload(token, object, type = 'image/png', size = png.length) {
  objects.add(object);
  const response = await storeRequest(storageRoot + '?name=' + encodeURIComponent(object), token, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'X-Goog-Upload-Protocol': 'resumable',
      'X-Goog-Upload-Command': 'start',
      'X-Goog-Upload-Header-Content-Type': type,
      'X-Goog-Upload-Header-Content-Length': String(size),
    },
    body: JSON.stringify({ name: object, contentType: type }),
  });
  assert.equal(response.status, 200, 'Local resumable session');
  const url = response.headers.get('x-goog-upload-url');
  assert.equal(new URL(url).origin, storage);
  return url;
}

function finishUpload(url, token, bytes = png) {
  return storeRequest(url, token, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/octet-stream',
      'X-Goog-Upload-Command': 'upload, finalize',
      'X-Goog-Upload-Offset': '0',
    },
    body: bytes,
  });
}

async function documented() {
  const project = projectPath(alice);
  assertStatus(await write(alice.token, project, draft(alice.uid)), 200, 'Create empty draft');
  assertStatus(await write(alice.token, project, { documentationEnabled: true, revision: 2 },
    { update: true }), 200, 'Enable private documentation');
  return project;
}

function ticket(project, id, slot, overrides) {
  return write(alice.token, project + '/media_tickets/' + id, {
    authorUid: alice.uid, slot, contentType: 'image/png',
    byteCount: png.length, mediaState: 'staged', revision: 1, ...overrides,
  });
}

function history(token, project, limit) {
  return request(documents + '/' + project + ':runQuery', {
    token, method: 'POST', body: { structuredQuery: {
      from: [{ collectionId: 'progress_logs' }],
      ...(limit == null ? {} : { limit }),
    } },
  });
}

after(async () => {
  for (const object of objects) {
    const response = await storeRequest(objectUrl(object), 'owner', { method: 'DELETE' });
    assert.ok([200, 204, 404].includes(response.status), 'Remove exact Storage fixture');
    assert.equal((await storeRequest(objectUrl(object), 'owner')).status, 404);
  }
});

test('private documentation enforces owner-only history, revisions and managed deletion', async () => {
  const project = projectPath(alice);
  const note = project + '/progress_logs/' + secretId();
  assertStatus(await write(alice.token, project, draft(alice.uid)), 200, 'Create empty draft');
  const first = { note: 'Synthetic progress checkpoint', mediaId: '', revision: 1 };
  assertStatus(await write(alice.token, note, first), 403, 'Children require permanent marker');
  assertStatus(await write(bob.token, project, { documentationEnabled: true, revision: 2 },
    { update: true }), 403, 'Other account cannot enable documentation');
  assertStatus(await write(alice.token, project, { documentationEnabled: true, revision: 2 },
    { update: true }), 200, 'Owner enables documentation');
  assertStatus(await write(alice.token, note, { ...first, note: ' ' }), 403, 'Reject empty entry');
  assertStatus(await write(alice.token, note, { ...first, authorUid: bob.uid }), 403, 'No forged author');
  assertStatus(await write(alice.token, note, first), 200, 'Owner saves note');
  assertStatus(await history(alice.token, project, 15), 200, 'Bounded history');
  assertStatus(await history(alice.token, project), 403, 'Unbounded history denied');
  assertStatus(await history(bob.token, project, 15), 403, 'Foreign history denied');
  assertStatus(await get(null, note), 403, 'Signed-out note read denied');
  assertStatus(await get(bob.token, note), 403, 'Foreign note read denied');
  assertStatus(await write(bob.token, note, { note: 'Foreign edit', revision: 2 },
    { update: true }), 403, 'Foreign edit denied');
  assertStatus(await remove(bob.token, note), 403, 'Foreign deletion denied');
  assertStatus(await write(alice.token, note, { note: 'Saved edit', revision: 2 },
    { update: true }), 200, 'Owner revisioned edit');
  assertStatus(await write(alice.token, note, { note: 'Stale edit', revision: 2 },
    { update: true }), 403, 'Stale edit denied');
  assertStatus(await remove(alice.token, note), 200, 'Owner removes note');
  assertStatus(await remove(alice.token, project), 403, 'Managed parent remains protected');
  assertStatus(await write(alice.token, project, { documentationEnabled: false, revision: 3 },
    { update: true }), 403, 'Cannot revert cleanup marker');
  assertStatus(await write(alice.token, project, { title: 'Documented draft', revision: 3 },
    { update: true }), 200, 'Marker preserves ordinary editing');
  assertStatus(await get(alice.token, 'demo_projects/tin-can-planter'), 403,
    'Maintenance seed catalog stays outside application data');
});

test('Storage requires a matching ticket and attachment and denies foreign access',
  { skip: !storage }, async () => {
    const project = await documented();
    const id = secretId();
    const object = objectPath(project, id);
    const cover = project + '/project_cover/cover';
    assertStatus(await ticket(project, id, 'cover', { byteCount: 5242881 }), 403, 'Oversize ticket');
    assertStatus(await ticket(project, id, 'cover', { contentType: 'text/plain' }), 403, 'Unsupported type');
    assertStatus(await ticket(project, id, 'cover', { authorUid: bob.uid }), 403, 'Forged ticket owner');
    assert.equal((await finishUpload(await startUpload(alice.token, object), alice.token)).status,
      403, 'Unticketed upload denied');
    assertStatus(await ticket(project, id, 'cover'), 200, 'Create matching ticket');
    for (const [token, type] of [[bob.token, 'image/png'], [alice.token, 'text/plain']]) {
      assert.equal((await finishUpload(await startUpload(token, object, type), token)).status,
        403, 'Reject wrong UID or content type');
    }
    const truncated = png.subarray(0, png.length - 1);
    assert.equal((await finishUpload(await startUpload(alice.token, object, 'image/png', truncated.length),
      alice.token, truncated)).status, 403, 'Reject mismatched byte count');
    const uploaded = await finishUpload(await startUpload(alice.token, object), alice.token);
    assert.equal(uploaded.status, 200, 'Owner upload');
    assert.equal((await storeRequest(objectUrl(object) + '?alt=media', alice.token)).status, 403,
      'Staging bytes stay unreadable');
    assertStatus(await write(alice.token, project + '/progress_logs/' + secretId(),
      { mediaId: id, note: '', revision: 1 }), 403, 'Ticket belongs to another slot');
    assertStatus(await write(alice.token, cover, { mediaId: id, revision: 1 }), 200, 'Attach cover reference');
    const owner = await storeRequest(objectUrl(object) + '?alt=media', alice.token);
    assert.equal(owner.status, 200, 'Owner downloads authenticated bytes');
    assert.deepEqual(Buffer.from(await owner.arrayBuffer()), png);
    for (const token of [bob.token, null]) {
      assert.equal((await storeRequest(objectUrl(object) + '?alt=media', token)).status, 403);
      assert.equal((await storeRequest(objectUrl(object), token, { method: 'DELETE' })).status, 403);
    }
    assert.equal((await storeRequest(objectUrl(object), alice.token, { method: 'DELETE' })).status, 403);
    assertStatus(await write(alice.token, project + '/media_tickets/' + id,
      { mediaState: 'retired', revision: 2 }, { update: true }), 403, 'Cannot retire live attachment');
  });

test('detached media can be cleaned and a retired resumable upload cannot finalize',
  { skip: !storage }, async () => {
    const project = await documented();
    const slot = secretId();
    const note = project + '/progress_logs/' + slot;
    const id = secretId();
    const object = objectPath(project, id);
    const path = project + '/media_tickets/' + id;
    assertStatus(await ticket(project, id, slot), 200, 'Create ticket');
    assert.equal((await finishUpload(await startUpload(alice.token, object), alice.token)).status, 200);
    assertStatus(await write(alice.token, note, { note: 'Progress photo', mediaId: id, revision: 1 }),
      200, 'Attach progress photo');
    assertStatus(await write(alice.token, note, { mediaId: '', revision: 2 }, { update: true }), 200,
      'Detach image and retain note');
    assertStatus(await write(alice.token, path, { mediaState: 'retired', revision: 2 }, { update: true }),
      200, 'Retire detached image');
    assert.ok([200, 204].includes((await storeRequest(objectUrl(object), alice.token, { method: 'DELETE' })).status));
    assertStatus(await write(alice.token, path, { mediaState: 'cleaned', revision: 3 }, { update: true }),
      200, 'Record cleanup');
    assertStatus(await write(alice.token, note, { mediaId: id, revision: 3 }, { update: true }),
      403, 'Reject attaching a cleaned ticket');
    const interrupted = secretId();
    assertStatus(await ticket(project, interrupted, slot), 200, 'Open interrupted upload ticket');
    const pending = await startUpload(alice.token, objectPath(project, interrupted));
    assertStatus(await write(alice.token, project + '/media_tickets/' + interrupted,
      { mediaState: 'retired', revision: 2 }, { update: true }), 200, 'Retire failed upload');
    assert.equal((await finishUpload(pending, alice.token)).status, 403,
      'Earlier session cannot finalize after retirement');
  });
