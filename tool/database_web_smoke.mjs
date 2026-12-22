import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { randomUUID } from 'node:crypto';
import { once } from 'node:events';
import { createServer } from 'node:http';
import { mkdir, mkdtemp, readFile, writeFile, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { setTimeout as delay } from 'node:timers/promises';

const [build, probe, ...options] = process.argv.slice(2);
const journey = options.includes('--journey');
const remakes = options.includes('--remakes');
const social = options.includes('--social');
const assignments = options.includes('--assignments');
const assessment = options.includes('--assessment');
const learning = options.includes('--learning');
const analytics = options.includes('--analytics');
const notifications = options.includes('--notifications');
const education = options.includes('--education') || assignments || assessment || learning || analytics || notifications;
const community = options.includes('--community') || journey || remakes || social || education;
const mediaCalls = [];
const privateCrud = options.includes('--private-crud');
const workspace = options.includes('--workspace');
const projectProgress = options.includes('--project-progress');
const documentation = options.includes('--documentation');
const versionedStructure = options.includes('--versioned-structure');
let fileChooserNode;
assert.ok(build && probe, 'Provide the app and probe web build directories.');
const evidence = process.env.P205_EVIDENCE ?? '.dart_tool/p205-evidence';
await mkdir(evidence, { recursive: true });
const authOrigin = emulatorOrigin('FIREBASE_AUTH_EMULATOR_HOST');
const firestoreOrigin = emulatorOrigin('FIRESTORE_EMULATOR_HOST');
const storageOrigin = process.env.FIREBASE_STORAGE_EMULATOR_HOST
  ? emulatorOrigin('FIREBASE_STORAGE_EMULATOR_HOST') : null;
const functionsOrigin = versionedStructure || community
  ? emulatorOrigin('UPCYCLE_FUNCTIONS_EMULATOR_HOST') : null;
assert.ok(!documentation || storageOrigin, 'Media verification requires loopback Storage.');
assert.equal(process.env.GCLOUD_PROJECT, 'demo-upcycle');
assert.ok(process.env.FLUTTER_ROOT, 'Set FLUTTER_ROOT to the Flutter SDK directory.');
const roboto = await readFile(path.join(process.env.FLUTTER_ROOT,
  'bin/cache/artifacts/material_fonts/roboto-regular.ttf'));
let profile;
let chrome;
let chromeOutput = '';
let launchError;
let pauseFirestore = false;
const pausedFirestore = new Set();
const types = { '.html': 'text/html', '.js': 'text/javascript', '.mjs': 'text/javascript', '.wasm': 'application/wasm', '.json': 'application/json', '.png': 'image/png', '.otf': 'font/otf', '.ttf': 'font/ttf' };

function emulatorOrigin(name) {
  const address = process.env[name];
  assert.match(address ?? '', /^127\.0\.0\.1:[0-9]{1,5}$/, name);
  return 'http://' + address;
}

const server = createServer(async (request, response) => {
  const url = new URL(request.url, 'http://127.0.0.1');
  const inProbe = url.pathname.startsWith('/probe/');
  const root = path.resolve(inProbe ? probe : build);
  const name = (inProbe ? url.pathname.slice(7) : url.pathname.slice(1)) || 'index.html';
  const filepath = path.resolve(root, name);
  if (!filepath.startsWith(root + path.sep)) return response.writeHead(403).end();
  try {
    const body = await readFile(filepath);
    response.writeHead(200, { 'Content-Type': types[path.extname(filepath)] ?? 'application/octet-stream', 'Cache-Control': 'no-store' }).end(body);
  } catch {
    response.writeHead(404).end();
  }
});

server.listen(0, '127.0.0.1');
await once(server, 'listening');
const origin = 'http://127.0.0.1:' + server.address().port;
function launchChrome() {
  chromeOutput = '';
  launchError = undefined;
  chrome = spawn(process.env.CHROME_EXECUTABLE ?? 'chrome', [
    '--headless=new', '--disable-gpu', '--disable-background-networking',
    '--disable-extensions', '--no-first-run', '--no-default-browser-check',
    '--remote-debugging-port=0', '--user-data-dir=' + profile, 'about:blank',
  ], { windowsHide: true });
  chrome.on('error', error => { launchError = error; });
  chrome.stderr.setEncoding('utf8').on('data', part => { chromeOutput += part; });
}

let ws;
let requestId = 0;
const calls = new Map();
const observations = { auth: 0, firestore: 0, storage: 0, functions: 0, staticSdk: 0 };
const blocked = new Set();
const errors = [];
const run = randomUUID();
const accounts = ['first', 'second'].map((label, index) => ({
  name: 'Synthetic Creator ' + (index + 1),
  email: label + '-' + run + '@example.test',
  password: randomUUID(),
}));
const resetPassword = randomUUID();
const signupRequests = new Set();
let failSignIn = false;
let delaySignup = false;
let pendingSignup;
let uiCases = 0;

function send(method, params = {}) {
  const id = ++requestId;
  return new Promise((resolve, reject) => {
    calls.set(id, { resolve, reject });
    ws.send(JSON.stringify({ id, method, params }));
  });
}

async function evaluate(expression) {
  const reply = await send('Runtime.evaluate', { expression, returnByValue: true });
  return reply.result.value;
}

async function waitFor(label, check, milliseconds = 20000) {
  const deadline = Date.now() + milliseconds;
  while (Date.now() < deadline) {
    try {
      const value = await check();
      if (value) return value;
    } catch {}
    if (launchError) throw launchError;
    await delay(120);
  }
  throw new Error('Timed out waiting for ' + label);
}

async function screenshot(filename) {
  const { data } = await send('Page.captureScreenshot', { format: 'png' });
  await writeFile(path.join(evidence, filename), Buffer.from(data, 'base64'));
}

async function click(x, y) {
  for (const type of ['mousePressed', 'mouseReleased']) {
    await send('Input.dispatchMouseEvent', { type, x, y, button: 'left', clickCount: 1 });
  }
}

const searchElements = `const all = (root, selector) => [
  ...root.querySelectorAll(selector),
  ...Array.from(root.querySelectorAll('*')).filter(node => node.shadowRoot)
    .flatMap(node => all(node.shadowRoot, selector)),
];`;

function elementScript(label, operation, role, partial = false) {
  return `(() => {
    ${searchElements}
    const label = ${JSON.stringify(label)};
    const role = ${JSON.stringify(role ?? '')};
    const match = (value) => ${partial} ? value?.includes(label) : value?.trim() === label;
    const nodes = all(document, 'flt-semantics, flt-semantics input, flt-semantics textarea');
    const matches = nodes.filter(node =>
      (!role || node.getAttribute('role') === role || node.matches('input, textarea')) &&
      (match(node.getAttribute('aria-label')) || match(node.textContent)) &&
      node.getBoundingClientRect().width > 0);
    const area = node => {
      const {width, height} = node.getBoundingClientRect();
      return width * height;
    };
    const node = ${partial} ? matches.sort((a, b) => area(a) - area(b))[0] : matches[0];
    if (!node) return null;
    ${operation}
  })()`;
}

const see = (label) => waitFor(label, () => evaluate(elementScript(label, 'return true;', null, true)));
const casePassed = (label) => console.log('PASS B3-01 ' + (++uiCases) + ' ' + label);

async function target(label, role, partial = false) {
  return waitFor(label, () => evaluate(elementScript(label, `
    node.scrollIntoView({block: 'center', inline: 'nearest'});
    const box = node.getBoundingClientRect();
    return {x: box.x + box.width / 2, y: box.y + box.height / 2};
  `, role, partial)));
}

async function tap(label, role, partial = false) {
  const { x, y } = await target(label, role, partial);
  await click(x, y);
}

async function field(label, value, role) {
  await waitFor('enter text in ' + label, async () => {
    await tap(label, role);
    await delay(90);
    await send('Input.dispatchKeyEvent', { type: 'keyDown', key: 'a', code: 'KeyA', modifiers: 2, windowsVirtualKeyCode: 65 });
    await send('Input.dispatchKeyEvent', { type: 'keyUp', key: 'a', code: 'KeyA', modifiers: 2, windowsVirtualKeyCode: 65 });
    await send('Input.insertText', { text: value });
    return evaluate(`(() => {
      let focus = document.activeElement;
      while (focus?.shadowRoot?.activeElement) focus = focus.shadowRoot.activeElement;
      return focus?.matches('input, textarea') && focus.value === ${JSON.stringify(value)};
    })()`);
  });
  await delay(100);
}

async function appRoute(route) {
  await evaluate('location.hash = ' + JSON.stringify('#' + route));
}

// A full navigation tears down the SDK, unlike an in-app route change.
// Close the live listen channel first so unloading isn't a transport failure.
async function leaveFirestorePage() {
  const result = await send('Runtime.evaluate', {
    expression: `(async () => {
      const sdk = globalThis.firebase_firestore;
      await sdk.disableNetwork(sdk.getFirestore(globalThis.firebase_core.getApp('demo-upcycle')));
      return true;
    })()`,
    awaitPromise: true, returnByValue: true,
  });
  assert.equal(result.result.value, true, 'Disconnect before leaving the app');
}

function route(expected) {
  return waitFor('route ' + expected, () => evaluate(
    'location.hash.split("?")[0] === ' + JSON.stringify('#' + expected),
  ));
}

async function enableSemantics() {
  await waitFor('Flutter accessibility tree', () => evaluate(`(() => {
    ${searchElements}
    if (all(document, 'flt-semantics').length) return true;
    all(document, 'flt-semantics-placeholder')[0]?.click();
    return false;
  })()`), 35000);
}

async function enterRegistration(account) {
  await delay(350);
  await field('Full name', account.name);
  await field('Email', account.email);
  await field('Password', account.password);
  await field('Confirm password', account.password);
  await tap('I agree to the Terms and Conditions');
}

async function enterSignIn(email, password) {
  await delay(350);
  await field('Email', email);
  await field('Password', password);
}

async function logOut() {
  await appRoute('/profile');
  await route('/profile');
  await tap('Log out', 'button');
  await see('Log out?');
  await tap('Log out', 'button');
  await route('/onboarding');
}

function authCall(operation, body) {
  return fetch(authOrigin + '/identitytoolkit.googleapis.com/v1/accounts:' +
    operation + '?key=demo-only', {
      method: 'POST', headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(body), redirect: 'error', signal: AbortSignal.timeout(10000),
    });
}

const profileUrl = (uid) => firestoreOrigin +
  '/v1/projects/demo-upcycle/databases/(default)/documents/users/' + uid;

async function verifyProfile(account, password = account.password) {
  const result = await authCall('signInWithPassword', { email: account.email, password, returnSecureToken: true });
  assert.equal(result.status, 200, 'Registered account signs in against local Auth');
  const { localId, idToken } = await result.json();
  account.uid = localId;
  const response = await fetch(profileUrl(localId), {
    headers: { Authorization: 'Bearer ' + idToken }, signal: AbortSignal.timeout(10000),
  });
  assert.equal(response.status, 200, 'UID owns its server-confirmed profile');
  const { fields } = await response.json();
  assert.equal(fields.displayName.stringValue === account.name, true, 'Profile name matches registration');
  assert.equal(fields.lastWorkspace.stringValue, 'community');
  assert.equal(fields.accountStatus.stringValue, 'active');
  assert.deepEqual(Object.keys(fields).sort(),
    ['accountStatus', 'createdAt', 'displayName', 'lastWorkspace', 'schemaVersion', 'updatedAt']);
  return { fields, idToken };
}

async function emailAction(email, requestType) {
  return waitFor(requestType + ' code from local Auth', async () => {
    const response = await fetch(authOrigin + '/emulator/v1/projects/demo-upcycle/oobCodes',
      { signal: AbortSignal.timeout(5000) });
    assert.equal(response.status, 200);
    const { oobCodes } = await response.json();
    return oobCodes.find(code => code.email === email && code.requestType === requestType)?.oobCode;
  });
}

async function verifyAppIdentity() {
  const [first, second] = accounts;
  const direct = '/profile/account';
  await send('Page.navigate', { url: origin + '/#' + direct });
  await enableSemantics();
  await route('/auth/login');
  await see('Welcome back');
  assert.equal(await evaluate("new URLSearchParams(location.hash.split('?')[1]).get('from')"), direct);
  const authBefore = observations.auth;
  await enterSignIn('invalid-address', 'short');
  await tap('Login', 'button');
  await see('Enter a valid email address.');
  await see('Use at least 6 characters.');
  assert.equal(observations.auth, authBefore, 'Invalid form never submits to Auth');
  casePassed('Protected deep link is guarded and invalid local input never reaches Auth.');

  await tap('New here? Create an account', 'button');
  await route('/auth/register');
  await enterRegistration(first);
  const submit = await target('Create account', 'button');
  delaySignup = true;
  await click(submit.x, submit.y);
  await waitFor('one in-flight signup', () => pendingSignup);
  await delay(150);
  assert.equal(await evaluate(elementScript('Create account', 'return true;', 'button')), null);
  await click(submit.x, submit.y);
  delaySignup = false;
  await send('Fetch.continueRequest', { requestId: pendingSignup });
  await route(direct);
  await see(first.name);
  assert.equal(signupRequests.size, 1, 'Only one Auth signup request was submitted');
  const initial = await verifyProfile(first);
  const passwordInText = await evaluate(`(() => {
    ${searchElements}
    return all(document, 'flt-semantics').some(node =>
      [node.textContent, node.getAttribute('aria-label')].some(value =>
        value?.includes(${JSON.stringify(first.password)})));
  })()`);
  assert.equal(passwordInText, false, 'No visible credential in the account view');
  await see('Edit profile');
  assert.equal(await evaluate(elementScript('Delete account', 'return true;')), null);
  casePassed('Registration, request deduplication, UID bootstrap, return link and credential-free account view.');

  await tap('Send verification link', 'button');
  const verifyCode = await emailAction(first.email, 'VERIFY_EMAIL');
  assert.equal((await authCall('update', { oobCode: verifyCode })).status, 200);
  await tap('Check verification', 'button');
  await see('Verified');
  casePassed('App requested email verification, emulator applied the code and the account showed Verified.');

  await leaveFirestorePage();
  await send('Page.reload', { ignoreCache: true });
  await enableSemantics();
  await route(direct);
  await see(first.name);
  await see('Verified');
  const restored = await verifyProfile(first);
  assert.deepEqual(restored.fields, initial.fields, 'Restoration does not rewrite the profile');
  casePassed('Reload restored the same UID and verification status without rewriting the profile.');

  await appRoute('/community/explore');
  await route('/community/explore');
  await field('Search project titles', 'first session only');
  await see('No projects found');
  await logOut();
  await appRoute(direct);
  await route('/auth/login');
  await send('Page.reload', { ignoreCache: true });
  await enableSemantics();
  await route('/auth/login');
  await see('Welcome back');
  casePassed('Logout cleared the protected stack and reload still denied the direct account link.');

  await tap('New here? Create an account', 'button');
  await route('/auth/register');
  await enterRegistration(first);
  await tap('Create account', 'button');
  await see('This email is already registered. Sign in or reset your password.');
  await tap('Already have an account? Login', 'button');
  await route('/auth/login');
  await enterSignIn(first.email, second.password);
  await tap('Login', 'button');
  await see('The email or password is incorrect.');
  failSignIn = true;
  await enterSignIn(first.email, first.password);
  await tap('Login', 'button');
  await see('Authentication is unavailable. Check your connection and try again.');
  failSignIn = false;
  casePassed('Duplicate registration, invalid credentials and unavailable Auth produced distinct safe errors.');

  await tap('Forgot password?', 'button');
  await field('Email', first.email);
  await tap('Send reset link', 'button');
  await see('If an account uses this email, a password reset link will be sent.');
  const resetCode = await emailAction(first.email, 'PASSWORD_RESET');
  assert.equal((await authCall('resetPassword', { oobCode: resetCode, newPassword: resetPassword })).status, 200);
  await tap('Back to sign in', 'button');
  await enterSignIn(first.email, first.password);
  await tap('Login', 'button');
  await see('The email or password is incorrect.');
  await enterSignIn(first.email, resetPassword);
  await tap('Login', 'button');
  await route(direct);
  await see(first.name);
  casePassed('Password recovery changed the emulator credential and only the replacement could sign in.');

  await logOut();
  await appRoute('/auth/register');
  await route('/auth/register');
  await enterRegistration(second);
  await tap('Create account', 'button');
  await route('/community/home');
  const other = await verifyProfile(second);
  assert.notEqual(first.uid, second.uid);
  const crossAccount = await fetch(profileUrl(first.uid), {
    headers: { Authorization: 'Bearer ' + other.idToken }, signal: AbortSignal.timeout(10000),
  });
  assert.equal(crossAccount.status, 403, 'Firestore rejected the other UID');
  await appRoute(direct);
  await route(direct);
  await see(second.name);
  assert.equal(await evaluate(elementScript(first.name, 'return true;')), null);
  await appRoute('/community/explore');
  await route('/community/explore');
  await see('Search project titles');
  await see('No published projects yet');
  assert.equal(await evaluate(elementScript('No projects found', 'return true;', null, true)), null);
  await appRoute('/education/educator/home');
  await route('/community/home');
  casePassed('Second UID received a fresh UI scope and could not read the first profile or open Teaching.');
}

const documents = firestoreOrigin + '/v1/projects/demo-upcycle/databases/(default)/documents';
const getProject = (id, token, method = 'GET') => fetch(documents + '/projects/' + id, {
  method,
  headers: token ? { Authorization: 'Bearer ' + token } : {},
  redirect: 'error',
  signal: AbortSignal.timeout(10000),
});

async function ownedProjects(uid, token) {
  const response = await fetch(documents + ':runQuery', {
    method: 'POST',
    headers: { Authorization: 'Bearer ' + token, 'Content-Type': 'application/json' },
    body: JSON.stringify({ structuredQuery: {
      from: [{ collectionId: 'projects' }],
      where: { fieldFilter: {
        field: { fieldPath: 'ownerUid' }, op: 'EQUAL', value: { stringValue: uid },
      } },
      orderBy: [
        { field: { fieldPath: 'updatedAt' }, direction: 'DESCENDING' },
        { field: { fieldPath: '__name__' }, direction: 'ASCENDING' },
      ],
      limit: 100,
    } }),
    signal: AbortSignal.timeout(10000),
  });
  assert.equal(response.status, 200, 'Owner can run a bounded server query');
  return (await response.json()).flatMap(row => row.document ? [row.document] : []);
}

async function resumeFirestore() {
  pauseFirestore = false;
  const pending = [...pausedFirestore];
  pausedFirestore.clear();
  await Promise.all(pending.map(requestId =>
    send('Fetch.continueRequest', { requestId }).catch(() => {})));
}

async function stopBrowser() {
  if (ws?.readyState === WebSocket.OPEN) {
    // Let Chrome close its child processes and flush the old temporary profile.
    await Promise.race([send('Browser.close').catch(() => {}), delay(1000)]);
    ws.close();
  }
  if (chrome && chrome.exitCode === null && chrome.signalCode === null) {
    await Promise.race([once(chrome, 'exit').catch(() => {}), delay(1000)]);
    if (chrome.exitCode === null && chrome.signalCode === null) chrome.kill();
  }
  if (profile) await rm(profile, { recursive: true, force: true, maxRetries: 3, retryDelay: 250 }).catch(() => {});
  ws = undefined;
  calls.clear();
}

async function signInAt(account, password, destination, freshBrowser = false) {
  if (freshBrowser) {
    await stopBrowser();
    await startBrowser();
    await send('Page.navigate', { url: origin + '/#' + destination });
  } else {
    await appRoute(destination);
  }
  await route('/auth/login');
  await enableSemantics();
  await see('Welcome back');
  await enterSignIn(account.email, password);
  await tap('Login', 'button');
  await route(destination);
}

async function verifyPrivateCrud() {
  const [other, owner] = accounts;
  const projects = '/community/projects';
  const originalTitle = 'Practical 2 Cardboard Seed Tray';
  const finalTitle = 'Practical 2 Reused Cardboard Seed Tray';
  const finalDescription = 'Fold reclaimed cardboard into a seed tray with six sections.';
  const profile = await verifyProfile(owner);

  // Home preloads the owner's first page. Enter on the account route in a
  // fresh browser so My Projects must actually make the interrupted read.
  await signInAt(owner, owner.password, '/profile/account', true);
  await see(owner.name);
  // Close any existing listen channel before pausing new requests. An already
  // open WebChannel can otherwise deliver the first page past the interceptor.
  const reconnectFirestore = async () => {
    const result = await send('Runtime.evaluate', {
      expression: `(async () => {
        const sdk = globalThis.firebase_firestore;
        const database = sdk.getFirestore(globalThis.firebase_core.getApp('demo-upcycle'));
        await sdk.disableNetwork(database);
        await sdk.enableNetwork(database);
        return true;
      })()`,
      awaitPromise: true, returnByValue: true,
    });
    assert.equal(result.result.value, true, 'Restore the local Firestore connection');
  };
  pauseFirestore = true;
  try {
    await reconnectFirestore();
    await appRoute(projects);
    await route(projects);
    await see('Loading your projects');
    await screenshot('01-loading.png');
    await waitFor('paused loopback Firestore traffic', () => pausedFirestore.size > 0);
    await see('Could not load your projects');
    await see('Retry');
    await screenshot('02-error-retry.png');
  } finally {
    await resumeFirestore();
  }
  // Reconnect WebChannel gracefully before testing the screen's Retry action.
  await reconnectFirestore();
  let retries = 0;
  await waitFor('server-confirmed empty list after Retry', async () => {
    if (await evaluate(elementScript('No projects yet', 'return true;', null, true))) {
      return retries > 0;
    }
    if (retries < 3 && await evaluate(elementScript('Retry', 'return true;', 'button'))) {
      await tap('Retry', 'button');
      retries++;
      await delay(400);
    }
    return false;
  }, 45000);
  assert.deepEqual(await ownedProjects(owner.uid, profile.idToken), []);
  await screenshot('03-empty.png');
  console.log('PASS B4-01 loading, real database timeout with Retry, and confirmed empty');

  await tap('Create a draft', 'button');
  await route('/community/project/new');
  await see('New private draft');
  await tap('Save private draft', 'button');
  await see('Enter a project title.');
  assert.deepEqual(await ownedProjects(owner.uid, profile.idToken), []);
  await signInAt(owner, owner.password, '/community/project/new', true);
  await see('New private draft');
  await field('Project title', originalTitle);
  await field('Description (optional)', 'Make a seed tray from reclaimed cardboard.');
  await screenshot('04-create-form.png');

  const save = await target('Save private draft', 'button');
  pauseFirestore = true;
  try {
    await click(save.x, save.y);
    await see('Saving draft');
    await click(save.x, save.y);
  } finally {
    await resumeFirestore();
  }
  await route(projects);
  await see(originalTitle);
  await see('Confirmed by the database');
  await screenshot('05-created-list.png');
  const [created, ...unexpected] = await ownedProjects(owner.uid, profile.idToken);
  assert.ok(created);
  assert.deepEqual(unexpected, []);
  assert.equal(created.fields.ownerUid.stringValue, owner.uid);
  assert.equal(created.fields.title.stringValue, originalTitle);
  assert.equal(created.fields.revision.integerValue, '1');
  assert.equal(created.fields.updatedAt.timestampValue, created.fields.createdAt.timestampValue);
  assert.equal(created.fields.publicationId, undefined);
  const id = created.name.split('/').at(-1);
  const detail = projects + '/' + id;
  const edit = detail + '/edit';
  console.log('PASS B4-01 invalid form writes nothing and repeated submit creates exactly one server draft');

  await tap(originalTitle, undefined, true);
  await route(detail);
  await see('Private draft');
  await screenshot('06-read-details.png');
  await tap('Edit project', 'button');
  await route(edit);
  await field('Project title', finalTitle);
  const concurrent = await fetch(documents + ':commit', {
    method: 'POST',
    headers: { Authorization: 'Bearer ' + profile.idToken, 'Content-Type': 'application/json' },
    body: JSON.stringify({ writes: [{
      update: { name: created.name, fields: {
        description: { stringValue: 'Changed by another signed-in client.' },
        revision: { integerValue: '2' },
      } },
      updateMask: { fieldPaths: ['description', 'revision'] },
      updateTransforms: [{ fieldPath: 'updatedAt', setToServerValue: 'REQUEST_TIME' }],
    }] }),
    signal: AbortSignal.timeout(10000),
  });
  assert.equal(concurrent.status, 200, 'Second owner client advances the revision');
  await tap('Save changes', 'button');
  await see('This project changed since you opened it.');
  await screenshot('07-revision-conflict.png');
  await tap('Reload and discard edits', 'button');
  await see('Edit private draft');
  await field('Project title', finalTitle);
  await field('Description (optional)', finalDescription);
  await screenshot('08-update-form.png');
  await tap('Save changes', 'button');
  await route(detail);
  await see(finalTitle);
  await see(finalDescription);
  await screenshot('09-updated-details.png');
  const response = await getProject(id, profile.idToken);
  assert.equal(response.status, 200);
  const updated = await response.json();
  assert.equal(updated.fields.revision.integerValue, '3');
  assert.equal(updated.fields.title.stringValue, finalTitle);
  assert.equal(updated.fields.description.stringValue, finalDescription);
  assert.equal(updated.fields.createdAt.timestampValue, created.fields.createdAt.timestampValue);
  assert.notEqual(updated.fields.updatedAt.timestampValue, created.fields.updatedAt.timestampValue);
  await writeFile(path.join(evidence, 'related-records.json'), JSON.stringify({
    environment: 'demo-upcycle emulator',
    user: { path: 'users/' + owner.uid, fields: profile.fields },
    project: { path: 'projects/' + id, fields: updated.fields },
  }, null, 2));
  console.log('PASS B4-01 concurrent edit refused stale update; reload and retry persisted revision 3');

  await signInAt(owner, owner.password, projects, true);
  await see(finalTitle);
  await see('Confirmed by the database');
  await screenshot('10-read-after-restart.png');
  assert.equal((await getProject(id, profile.idToken)).status, 200);
  console.log('PASS B4-01 fresh Chrome profile and app process read updated draft from the running emulator');

  await appRoute('/community/explore');
  await route('/community/explore');
  await see('Explore projects');
  await field('Search project titles', finalTitle);
  await see('No projects found');
  await screenshot('11-gallery-excludes-draft.png');
  await logOut();
  await appRoute(detail);
  await route('/auth/login');
  assert.equal((await getProject(id)).status, 403);
  await see('Welcome back');
  await screenshot('12-signed-out-private-route.png');
  await signInAt(other, resetPassword, detail);
  await see('Your account does not have access to this project or operation.');
  await screenshot('13-cross-account-denial.png');
  const otherProfile = await verifyProfile(other, resetPassword);
  assert.equal((await getProject(id, otherProfile.idToken)).status, 403);
  await appRoute(projects);
  await route(projects);
  await see('No projects yet');
  console.log('PASS B4-01 draft excluded from Gallery and denied to signed-out and other-UID clients');

  await logOut();
  await signInAt(owner, owner.password, detail);
  await see(finalTitle);
  await tap('Delete draft', 'button');
  await see('Delete private draft?');
  await screenshot('14-delete-confirmation.png');
  await tap('Cancel', 'button');
  await waitFor('deletion dialog dismissed', async () =>
    !(await evaluate(elementScript('Delete private draft?', 'return true;', null, true))));
  await delay(300);
  assert.equal((await getProject(id, profile.idToken)).status, 200);
  await tap('Delete draft', 'button');
  await see('Delete private draft?');
  await delay(300);
  await tap('Delete draft', 'button');
  await route(projects);
  await see('No projects yet');
  await screenshot('15-deleted-list.png');
  assert.equal((await getProject(id, profile.idToken)).status, 404);
  await signInAt(owner, owner.password, projects, true);
  await see('No projects yet');
  await screenshot('16-deletion-after-restart.png');
  assert.deepEqual(await ownedProjects(owner.uid, profile.idToken), []);
  assert.equal((await getProject(id, profile.idToken)).status, 404);
  console.log('PASS B4-01 cancel preserved the draft; confirmed delete remained absent after a second fresh app session');
}

async function setSyntheticEligibility(uid, claims) {
  const response = await fetch(authOrigin +
    '/identitytoolkit.googleapis.com/v1/projects/demo-upcycle/accounts:update', {
    method: 'POST',
    headers: { Authorization: 'Bearer owner', 'Content-Type': 'application/json' },
    body: JSON.stringify({ localId: uid, customAttributes: JSON.stringify(claims) }),
    redirect: 'error',
    signal: AbortSignal.timeout(10000),
  });
  assert.equal(response.status, 200, 'Set trusted emulator-only fixture claims');
}

async function verifyProjectProgress() {
  const [other, owner] = accounts;
  const projects = '/community/projects';
  const title = 'Synthetic Tutorial Tray';
  const ownerProfile = await verifyProfile(owner);
  const read = async (id) => {
    const result = await getProject(id, ownerProfile.idToken);
    assert.equal(result.status, 200);
    return (await result.json()).fields;
  };

  await appRoute('/community/project/new');
  await route('/community/project/new');
  await field('Project title', title);
  await field('Description (optional)', 'Build a tray from a reclaimed carton.');
  await tap('Save private draft', 'button');
  await route(projects);
  await see(title);
  const record = (await ownedProjects(owner.uid, ownerProfile.idToken))
    .find(item => item.fields.title.stringValue === title);
  assert.ok(record);
  const id = record.name.split('/').at(-1);
  const details = projects + '/' + id;

  await appRoute(details);
  await route(details);
  await see('No materials yet.');
  await tap('Complete project', 'button');
  await see('Add a required tutorial step before completing this project.');
  assert.equal((await read(id)).revision.integerValue, '1');

  await tap('Edit project', 'button');
  await route(details + '/edit');
  await see('Edit private draft');

  async function toggleSection(label) {
    await tap(label, undefined, true);
    await delay(350);
  }

  await toggleSection('Materials');
  await tap('Add material', 'button');
  await field('Material name', 'Reclaimed cardboard');
  await field('Quantity', '2');
  await tap('pieces', undefined, true);
  await tap('sheets', undefined, true);
  await tap('Save entry', 'button');
  await see('Reclaimed cardboard');
  await delay(350);
  await toggleSection('Materials');

  await toggleSection('Tools');
  await tap('Add tool', 'button');
  await field('Tool name', 'Scissors');
  await tap('Save entry', 'button');
  await see('Scissors');
  await delay(350);
  await toggleSection('Tools');

  await toggleSection('Tutorial steps');
  async function addStep(name, instruction, required = true) {
    await tap('Add step', 'button');
    await field('Step title', name);
    await field('Instructions', instruction);
    if (!required) {
      await tap('Required for completion', 'checkbox', true);
    }
    await tap('Save entry', 'button');
    await see(name);
    await delay(350);
  }
  await addStep('Fold the base', 'Fold the reclaimed cardboard into a tray.');
  await addStep('Cut the cardboard', 'Cut two matching sheets.');
  await addStep('Label the tray', 'Write a label for the tray.', false);
  await tap('Move Cut the cardboard up', 'button', true);
  await see('1. Cut the cardboard');
  await screenshot('b402-tutorial-editor.png');
  await tap('Save changes', 'button');
  await route(details);
  await see('2 sheets · Reclaimed cardboard');
  await see('Scissors');
  await see('1. Cut the cardboard');
  await see('Not started · 0 of 2 required steps');

  const saved = await read(id);
  const tutorial = saved.tutorial.mapValue.fields;
  const order = tutorial.order.arrayValue.values.map(entry => entry.stringValue);
  const definitions = tutorial.steps.mapValue.fields;
  assert.equal(definitions[order[0]].mapValue.fields.title.stringValue, 'Cut the cardboard');
  assert.equal(definitions[order[1]].mapValue.fields.title.stringValue, 'Fold the base');
  assert.equal(tutorial.required.arrayValue.values.length, 2);
  const quantity = saved.materials.arrayValue.values[0].mapValue.fields.quantity;
  assert.equal(Number(quantity.integerValue ?? quantity.doubleValue), 2);
  assert.equal(saved.tools.arrayValue.values[0].mapValue.fields.name.stringValue, 'Scissors');
  console.log('PASS B4-02 structure authored through the app, reordered and confirmed by the server');

  await tap('Label the tray', 'checkbox', true);
  await waitFor('optional step persisted', async () =>
    (await read(id)).tutorial.mapValue.fields.checked.arrayValue.values?.length === 1);
  await waitFor('confirmed optional checkbox', () => evaluate(
    elementScript('Label the tray', "return node.getAttribute('aria-checked') === 'true';", 'checkbox', true),
  ));
  await see('Not started · 0 of 2 required steps');
  await tap('Cut the cardboard', 'checkbox', true);
  await see('In progress · 1 of 2 required steps');
  await tap('Complete project', 'button');
  await see('Check off every required step before completing this project.');
  await screenshot('b402-incomplete-checklist.png');
  console.log('PASS B4-02 optional step excluded from progress and incomplete completion refused');

  await signInAt(owner, owner.password, details, true);
  await see('In progress · 1 of 2 required steps');
  const restored = await read(id);
  assert.equal(restored.completedSteps.integerValue, '1');
  assert.equal(restored.tutorial.mapValue.fields.checked.arrayValue.values.length, 2);
  await screenshot('b402-checklist-restart.png');
  console.log('PASS B4-02 checklist and ordering survived a fresh app process against the same emulator');

  await tap('Fold the base', 'checkbox', true);
  await see('In progress · 2 of 2 required steps');
  assert.equal((await read(id)).progressStatus.stringValue, 'in_progress');
  await tap('Complete project', 'button');
  await see('Completed · 2 of 2 required steps');
  const completed = await read(id);
  assert.equal(completed.progressStatus.stringValue, 'completed');
  assert.equal(completed.publicationId, undefined);
  await screenshot('b402-explicit-completion.png');
  await tap('Reopen project', 'button');
  await see('In progress · 2 of 2 required steps');
  const reopened = await read(id);
  assert.equal(reopened.revision.integerValue, String(Number(completed.revision.integerValue) + 1));
  assert.deepEqual(reopened.tutorial, completed.tutorial);
  await screenshot('b402-explicit-reopen.png');

  await appRoute(projects);
  await route(projects);
  await see('In progress · 2 of 2 required steps');
  await logOut();
  await signInAt(other, resetPassword, details);
  await see('Your account does not have access to this project or operation.');
  const otherProfile = await verifyProfile(other, resetPassword);
  assert.equal((await getProject(id, otherProfile.idToken)).status, 403);
  console.log('PASS B4-02 explicit complete/reopen, confirmed list refresh and cross-account denial');
}

async function verifyWorkspace() {
  const [other, owner] = accounts;
  const accountPage = '/profile/account';
  const learning = '/education/student/home';
  const teaching = '/education/educator/home';
  const profile = await verifyProfile(owner);
  const name = 'Synthetic Workspace Profile';
  const bio = 'Synthetic private profile for Phase 3.';
  let navigation = 0;

  async function load(destination) {
    await leaveFirestorePage();
    await send('Page.navigate', { url: origin + '/?workspace=' + ++navigation + '#' + destination });
    await enableSemantics();
  }

  async function choose(label, destination) {
    await appRoute('/workspaces');
    await route('/workspaces');
    await see('Switch workspace');
    await tap(label, undefined, true);
    await route(destination);
  }

  async function storedProfile() {
    const response = await fetch(profileUrl(owner.uid), {
      headers: { Authorization: 'Bearer ' + profile.idToken },
      signal: AbortSignal.timeout(10000),
    });
    assert.equal(response.status, 200, 'Owner reads the persisted profile');
    return (await response.json()).fields;
  }

  await signInAt(owner, owner.password, accountPage, true);
  await tap('Edit profile', 'button');
  await field('Full name', name);
  await field('Bio', bio);
  await tap('Save profile', 'button');
  await see('Profile details saved.');
  const edited = await storedProfile();
  assert.equal(edited.displayName.stringValue, name);
  assert.equal(edited.bio.stringValue, bio);
  assert.equal(edited.createdAt.timestampValue, profile.fields.createdAt.timestampValue);
  await signInAt(owner, owner.password, accountPage, true);
  await see(name);
  await see(bio);
  assert.equal(await evaluate(elementScript('Delete account', 'return true;', 'button')), null);
  await see('Deletion requires an approved privacy and retention policy.');
  await tap('Send password reset link', 'button');
  await see('Confirm your password');
  await field('Current password', other.password);
  await tap('Confirm and send', 'button');
  await see('The email or password is incorrect.');
  await field('Current password', owner.password);
  await tap('Confirm and send', 'button');
  await see('A password reset link was requested.');
  await emailAction(owner.email, 'PASSWORD_RESET');
  console.log('PASS B3-02 profile write, fresh-session read, reauthentication and deletion boundary');

  await appRoute('/workspaces/education-access');
  await route('/workspaces/education-access');
  await see('Class Join Code');
  await see('Individual Invitation');
  await see('Educator verification requires review.');
  const forged = await authCall('update', {
    idToken: profile.idToken, customAttributes: '{"educatorVerified":true,"studentEligible":true}',
  });
  assert.ok([400, 403].includes(forged.status), 'Client cannot set its own Auth claims');
  await load(learning);
  await route('/community/home');
  await load(teaching);
  await route('/community/home');
  console.log('PASS B3-02 Community-only denial, activation boundaries and client claim write denial');

  await setSyntheticEligibility(owner.uid, { studentEligible: true });
  await load(learning);
  await route(learning);
  await see('Education workspace');
  await appRoute(teaching);
  await route('/community/home');
  await setSyntheticEligibility(owner.uid, { educatorVerified: true });
  await load(teaching);
  await route(teaching);
  await see('Education workspace');
  await appRoute(learning);
  await route('/community/home');
  console.log('PASS B3-02 independent synthetic Learning and Teaching eligibility');

  await setSyntheticEligibility(owner.uid, { studentEligible: true, educatorVerified: true });
  await load('/workspaces');
  await see('Open Learning');
  await see('Open Teaching');
  await choose('Open Learning', learning);
  assert.equal((await storedProfile()).lastEducationContext.stringValue, 'learning');
  await choose('Open Teaching', teaching);
  const stored = await storedProfile();
  assert.equal(stored.lastWorkspace.stringValue, 'education');
  assert.equal(stored.lastEducationContext.stringValue, 'teaching');
  await load('/');
  await route(teaching);
  await see('Education workspace');
  const auth = await authCall('signInWithPassword', {
    email: owner.email, password: owner.password, returnSecureToken: true,
  });
  assert.equal(auth.status, 200);
  const { idToken } = await auth.json();
  for (const fixture of ['classes/synthetic-class', 'classes/synthetic-class/members/' + owner.uid]) {
    const response = await fetch(documents + '/' + fixture, {
      headers: { Authorization: 'Bearer ' + idToken },
    });
    assert.equal(response.status, 403, 'Workspace claims grant no class document access');
  }
  await appRoute('/education/classes/synthetic-class');
  await see('Page not found');
  await appRoute(teaching);
  await route(teaching);
  console.log('PASS B3-02 dual-role switching, preference restart and class authorization boundary');

  await setSyntheticEligibility(owner.uid, {});
  await waitFor('live Teaching revocation', () =>
    evaluate("location.hash === '#/community/home'"), 45000);
  const revoked = await storedProfile();
  assert.equal(revoked.lastEducationContext.stringValue, 'teaching');
  await load('/');
  await route('/community/home');
  await logOut();
  await signInAt(other, resetPassword, accountPage);
  await see(other.name);
  assert.equal(await evaluate(elementScript(name, 'return true;', null, true)), null);
  const foreign = await verifyProfile(other, resetPassword);
  assert.equal((await fetch(profileUrl(owner.uid), {
    headers: { Authorization: 'Bearer ' + foreign.idToken },
  })).status, 403);
  await appRoute(teaching);
  await route('/community/home');
  console.log('PASS B3-02 live revocation, stale preference denial and UID teardown');
}

async function projectChildren(id, collection, token) {
  if (collection === 'project_cover') {
    const cover = await fetch(documents + '/projects/' + id + '/project_cover/cover', {
      headers: { Authorization: 'Bearer ' + token },
      signal: AbortSignal.timeout(10000), redirect: 'error',
    });
    if (cover.status === 404) return [];
    assert.equal(cover.status, 200, 'Read the single project cover');
    return [await cover.json()];
  }
  const response = await fetch(documents + '/projects/' + id + ':runQuery', {
    method: 'POST',
    headers: { Authorization: 'Bearer ' + token, 'Content-Type': 'application/json' },
    body: JSON.stringify({ structuredQuery: { from: [{ collectionId: collection }], limit: 25 } }),
    signal: AbortSignal.timeout(10000), redirect: 'error',
  });
  assert.equal(response.status, 200, 'Read exact project child records');
  return (await response.json()).flatMap(row => row.document ? [row.document] : []);
}

async function verifyVersionedStructure() {
  const [, owner] = accounts;
  const projects = '/community/projects';
  const title = 'Synthetic Workshop Storage Crate';
  const profile = await verifyProfile(owner);
  await logOut();
  await signInAt(owner, owner.password, projects);
  await waitFor('confirmed owner project list', async () =>
    (await evaluate(elementScript('Confirmed by the database', 'return true;', null, true))) ||
    (await evaluate(elementScript('No projects yet', 'return true;', null, true))));
  await logOut();
  await signInAt(owner, owner.password, '/community/project/new');
  await field('Project title', title);
  await tap('Save private draft', 'button');
  await route(projects);
  await see(title);
  const draft = (await ownedProjects(owner.uid, profile.idToken))
    .find(row => row.fields.title.stringValue === title);
  assert.ok(draft);
  assert.equal(draft.fields.structureVersion, undefined);
  const id = draft.name.split('/').at(-1);
  const details = projects + '/' + id;

  await send('Emulation.setDeviceMetricsOverride', {
    width: 1200, height: 1120, deviceScaleFactor: 1, mobile: false,
  });
  await appRoute(details + '/edit');
  await route(details + '/edit');
  await see('Edit private draft');
  await see('Add material');
  await see('Add tool');
  await see('Add step');

  async function addMaterial(name, unit) {
    await tap('Add material', 'button');
    await field('Material name', name);
    if (unit) {
      await tap('pieces', undefined, true);
      await tap('Custom unit', undefined, true);
      await field('Custom unit', unit, 'textbox');
    }
    await tap('Save entry', 'button');
    await see(name);
    await delay(350);
  }
  await addMaterial('Plywood offcuts', 'offcut bundle');
  await addMaterial('Recovered screws');
  await addMaterial('Water-based paint');
  await tap('Materials', undefined, true);
  await delay(350);
  for (const tool of ['Clamp', 'Drill']) {
    await tap('Add tool', 'button');
    await field('Tool name', tool);
    await tap('Save entry', 'button');
    await see(tool);
    await delay(350);
  }
  await tap('Tools', undefined, true);
  await delay(350);
  for (const [name, required] of [
    ['Assemble the sides', true], ['Cut the panels', true], ['Paint the crate', false],
  ]) {
    await tap('Add step', 'button');
    await field('Step title', name);
    await field('Instructions', 'Use reclaimed material for ' + name.toLowerCase() + '.');
    if (!required) await tap('Required for completion', 'checkbox', true);
    await tap('Save entry', 'button');
    await see(name);
    await delay(350);
  }
  await tap('Move Cut the panels up', 'button', true);
  await see('1. Cut the panels');
  await screenshot('phase4-editor-wide.png');
  await tap('Save changes', 'button');
  await route(details);
  await see('offcut bundle');
  await see('1. Cut the panels');
  const persisted = await (await getProject(id, profile.idToken)).json();
  assert.equal(persisted.fields.structureVersion.integerValue, '2');
  assert.equal(persisted.fields.tutorial, undefined);
  assert.equal((await projectChildren(id, 'project_content', 'owner')).length, 8);
  await tap('Cut the panels', 'checkbox', true);
  await see('In progress · 1 of 2 required steps');
  await tap('Complete project', 'button');
  await see('Check off every required step before completing this project.');

  await signInAt(owner, owner.password, details, true);
  await see('offcut bundle');
  await see('1. Cut the panels');
  await see('In progress · 1 of 2 required steps');
  await tap('Assemble the sides', 'checkbox', true);
  await see('In progress · 2 of 2 required steps');
  await tap('Complete project', 'button');
  await see('Completed · 2 of 2 required steps');
  await tap('Reopen project', 'button');
  await see('In progress · 2 of 2 required steps');
  await screenshot('phase4-versioned-restored.png');
  console.log('PASS Phase 4 eight editor entries, custom unit, ordering, restart and trusted checklist lifecycle');
}

function storageObjectUrl(uid, id, mediaId) {
  return storageOrigin + '/v0/b/demo-upcycle.appspot.com/o/' +
    encodeURIComponent('private/' + uid + '/projects/' + id + '/' + mediaId);
}

function storageObject(uid, id, mediaId, token, method = 'GET') {
  assert.match(mediaId, /^[A-Za-z0-9_-]{24}$/);
  return fetch(storageObjectUrl(uid, id, mediaId) + (method === 'GET' ? '?alt=media' : ''), {
    headers: { Authorization: token === 'owner' ? 'Bearer owner' : 'Firebase ' + token },
    method, redirect: 'error', signal: AbortSignal.timeout(10000),
  });
}

async function cleanupProjectChildren(uid, id) {
  for (const collection of [
    'progress_logs', 'project_cover', 'media_tickets',
    ...(versionedStructure ? ['project_content'] : []),
  ]) {
    for (const record of await projectChildren(id, collection, 'owner')) {
      const child = record.name.split('/').at(-1);
      assert.ok(collection === 'project_cover' ? child === 'cover'
        : collection === 'project_content' ? /^(materials|tools|steps)~[A-Za-z0-9_-]{1,128}$/.test(child)
        : /^[A-Za-z0-9_-]{24}$/.test(child));
      if (collection === 'media_tickets') {
        const removed = await storageObject(uid, id, child, 'owner', 'DELETE');
        assert.ok([200, 204, 404].includes(removed.status));
        assert.equal((await storageObject(uid, id, child, 'owner')).status, 404);
      }
      const removed = await fetch(documents + '/projects/' + id + '/' + collection + '/' + child, {
        method: 'DELETE', headers: { Authorization: 'Bearer owner' },
        redirect: 'error', signal: AbortSignal.timeout(10000),
      });
      assert.ok([200, 404].includes(removed.status));
    }
    assert.deepEqual(await projectChildren(id, collection, 'owner'), []);
  }
}

async function chooseLocalImage(fixture, button = 'Choose image', ready = 'Selected image preview') {
  fileChooserNode = undefined;
  await send('DOM.enable');
  await send('Page.setInterceptFileChooserDialog', { enabled: true });
  try {
    await tap(button, 'button');
    const backendNodeId = await waitFor('browser image chooser', () => fileChooserNode);
    await send('DOM.setFileInputFiles', { files: [fixture], backendNodeId });
    await see(ready);
  } finally {
    await send('Page.setInterceptFileChooserDialog', { enabled: false });
  }
}

async function scrollDocumentation() {
  await send('Input.dispatchMouseEvent', {
    type: 'mouseWheel', x: 450, y: 890, deltaX: 0, deltaY: 510,
  });
  await delay(350);
}

async function openDocumentationRemoval(button, confirmation) {
  await scrollDocumentation();
  const isOpen = elementScript(confirmation, 'return true;', null, true);
  await waitFor(confirmation, async () => {
    if (await evaluate(isOpen)) return true;
    await tap(button, 'button');
    await delay(350);
    return evaluate(isOpen);
  });
}

async function verifyDocumentation() {
  const [other, owner] = accounts;
  const projects = '/community/projects';
  const profile = await verifyProfile(owner);
  const foreign = await verifyProfile(other, resetPassword);
  const png = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAIAAAD91JpzAAAAE0lEQVR4nGPQTfN7tS6TAYiBLAApKgXFCJ8ZRAAAAABJRU5ErkJggg==', 'base64');
  const fixture = path.resolve(evidence, 'synthetic-image.png');
  await writeFile(fixture, png);
  if (projectProgress) {
    await logOut(); // The preceding progress scenario ends with the other UID.
    await signInAt(owner, owner.password, projects);
  } else {
    await appRoute('/community/project/new');
    await route('/community/project/new');
    await field('Project title', 'Synthetic Media Project');
    await tap('Save private draft', 'button');
    await route(projects);
    await see('Synthetic Media Project');
  }
  const title = projectProgress ? 'Synthetic Tutorial Tray' : 'Synthetic Media Project';
  const project = (await ownedProjects(owner.uid, profile.idToken))
    .find(record => record.fields.title.stringValue === title);
  assert.ok(project);
  const id = project.name.split('/').at(-1);
  const details = projects + '/' + id;
  await appRoute(details);
  await route(details);
  await see('No progress notes yet.');
  await scrollDocumentation();

  await tap('Add cover image', 'button');
  await chooseLocalImage(fixture);
  await screenshot('b403-cover-selection.png');
  await tap('Save documentation', 'button');
  await see('Replace cover image');
  await see('Project cover');
  const [cover] = await projectChildren(id, 'project_cover', profile.idToken);
  assert.ok(cover);
  const originalCover = cover.fields.mediaId.stringValue;
  const bytes = await storageObject(owner.uid, id, originalCover, profile.idToken);
  assert.equal(bytes.status, 200);
  assert.deepEqual(Buffer.from(await bytes.arrayBuffer()), png);
  assert.equal((await storageObject(owner.uid, id, originalCover, foreign.idToken)).status, 403);

  await tap('Add progress note', 'button');
  await field('Progress note', 'Synthetic first progress note');
  await chooseLocalImage(fixture);
  await tap('Save documentation', 'button');
  await scrollDocumentation();
  await see('Synthetic first progress note');
  await see('Progress photo');
  const [first] = await projectChildren(id, 'progress_logs', profile.idToken);
  const notePath = first.name.split('/').at(-1);
  const photo = first.fields.mediaId.stringValue;
  assert.ok(photo);
  assert.equal((await storageObject(owner.uid, id, photo, profile.idToken)).status, 200);
  assert.equal((await fetch(documents + '/projects/' + id + '/progress_logs/' + notePath,
    { headers: { Authorization: 'Bearer ' + foreign.idToken } })).status, 403);
  console.log('PASS B4-03 real chooser, preview, owner cover and progress photo, foreign UID denied');

  await tap('Edit progress note', 'button');
  await field('Progress note', 'Synthetic edited progress note');
  await tap('Save documentation', 'button');
  await see('Synthetic edited progress note');
  const [edited] = await projectChildren(id, 'progress_logs', profile.idToken);
  assert.equal(edited.fields.revision.integerValue, '2');
  assert.equal(edited.fields.mediaId.stringValue, photo);

  // A fresh browser profile must restore both history and authenticated bytes.
  await signInAt(owner, owner.password, details, true);
  await see(title);
  await scrollDocumentation();
  await see('Project cover');
  await see('Synthetic edited progress note');
  await see('Progress photo');
  await scrollDocumentation();
  await screenshot('b403-history-after-restart.png');
  const current = await (await getProject(id, profile.idToken)).json();
  assert.equal(current.fields.documentationEnabled.booleanValue, true);
  assert.equal(current.fields.publicationId, undefined);
  if (projectProgress) assert.equal(current.fields.completedSteps.integerValue, '2');
  assert.equal((await getProject(id, profile.idToken, 'DELETE')).status, 403);
  if (projectProgress) {
    await send('Input.dispatchMouseEvent', {
      type: 'mouseWheel', x: 450, y: 890, deltaX: 0, deltaY: -900,
    });
    await delay(350);
    await tap('Complete project', 'button');
    await see('Completed · 2 of 2 required steps');
    await tap('Reopen project', 'button');
    await see('In progress · 2 of 2 required steps');
    await scrollDocumentation();
    await see('Synthetic edited progress note');
  }
  console.log('PASS B4-03 fresh-session notes and photos with checklist retained; managed deletion denied');

  await tap('Replace cover image', 'button');
  await chooseLocalImage(fixture);
  await tap('Save documentation', 'button');
  const replacement = await waitFor('replacement and retired cover cleanup', async () => {
    const [saved] = await projectChildren(id, 'project_cover', profile.idToken);
    const replacement = saved.fields.mediaId.stringValue;
    return replacement !== originalCover &&
      (await storageObject(owner.uid, id, originalCover, 'owner')).status === 404
      ? replacement : null;
  });
  await scrollDocumentation();
  await tap('Edit progress note', 'button');
  await tap('Detach photo', 'button');
  await tap('Save documentation', 'button');
  await waitFor('photo detached and bytes removed', async () => {
    const [saved] = await projectChildren(id, 'progress_logs', profile.idToken);
    return saved.fields.mediaId.stringValue === '' &&
      (await storageObject(owner.uid, id, photo, 'owner')).status === 404;
  });
  await see('Synthetic edited progress note');
  await openDocumentationRemoval('Remove progress note', 'Remove progress note?');
  await tap('Remove', 'button');
  await see('No progress notes yet.');
  assert.deepEqual(await projectChildren(id, 'progress_logs', profile.idToken), []);
  assert.equal((await storageObject(owner.uid, id, photo, 'owner')).status, 404);
  await openDocumentationRemoval('Remove cover image', 'Remove project cover?');
  await tap('Remove', 'button');
  await see('Add cover image');
  assert.deepEqual(await projectChildren(id, 'project_cover', profile.idToken), []);
  assert.equal((await storageObject(owner.uid, id, replacement, 'owner')).status, 404);
  await screenshot('b403-documentation-removed.png');
  console.log('PASS B4-03 replacement, detachment and removal cleaned the old image bytes');
}

async function cleanAuthFixtures() {
  for (const account of accounts) {
    for (const password of [account.password, resetPassword]) {
      const signIn = await authCall('signInWithPassword', {
        email: account.email, password, returnSecureToken: true,
      });
      if (signIn.status !== 200) continue;
      const { localId, idToken } = await signIn.json();
      if (privateCrud || projectProgress || documentation || versionedStructure) {
        for (const project of await ownedProjects(localId, idToken)) {
          const id = project.name.split('/').at(-1);
          assert.equal(project.fields.ownerUid.stringValue, localId);
          assert.match(id, /^[A-Za-z0-9]+~[A-Za-z0-9_-]+$/);
          if (documentation || versionedStructure) await cleanupProjectChildren(localId, id);
          const removed = await getProject(id, 'owner', 'DELETE');
          assert.ok([200, 404].includes(removed.status));
        }
        assert.deepEqual(await ownedProjects(localId, idToken), []);
      }
      const profile = await fetch(profileUrl(localId), {
        method: 'DELETE', headers: { Authorization: 'Bearer owner' },
        redirect: 'error', signal: AbortSignal.timeout(10000),
      });
      assert.ok([200, 404].includes(profile.status), 'Remove exact synthetic Auth profile');
      assert.equal((await authCall('delete', { idToken })).status, 200, 'Remove exact synthetic Auth identity');
      const removed = await fetch(profileUrl(localId), {
        headers: { Authorization: 'Bearer owner' }, signal: AbortSignal.timeout(10000),
      });
      assert.equal(removed.status, 404, 'Synthetic profile no longer exists');
      const removedAuth = await authCall('signInWithPassword', {
        email: account.email, password, returnSecureToken: true,
      });
      assert.equal(removedAuth.status, 400, 'Synthetic identity can no longer sign in');
      break;
    }
  }
  console.log('PASS B3-01 browser fixtures removed.');
}

async function startBrowser() {
  profile = await mkdtemp(path.join(tmpdir(), 'upcycle-chrome-'));
  launchChrome();
  const port = await waitFor('Chrome DevTools port', async () =>
    (await readFile(path.join(profile, 'DevToolsActivePort'), 'utf8')).split(/\r?\n/)[0]
  );
  const [tab] = await (await fetch('http://127.0.0.1:' + port + '/json/list')).json();
  ws = new WebSocket(tab.webSocketDebuggerUrl);
  await once(ws, 'open');
  ws.addEventListener('message', ({ data }) => {
    const message = JSON.parse(data);
    if (message.id) {
      const call = calls.get(message.id);
      calls.delete(message.id);
      if (message.error) call?.reject(new Error(JSON.stringify(message.error)));
      else call?.resolve(message.result);
    }
    if (message.method === 'Runtime.exceptionThrown') {
      const exception = message.params.exceptionDetails;
      if (privateCrud) console.error('Uncaught browser exception', exception.exception?.className,
        exception.stackTrace?.callFrames?.slice(0, 3).map(frame => [frame.functionName, frame.lineNumber]));
      errors.push(exception.text);
      if (journey && exception.exception?.objectId) {
        void send('Runtime.callFunctionOn', {
          objectId: exception.exception.objectId,
          functionDeclaration: 'function() {return [String(this),String(this.stack).slice(0,1700)]}',
          returnByValue: true,
        }).then(r => console.error('Journey failure', r.result.value)).catch(() => {});
      }
      if (journey) console.error('Runtime exception', exception.exception?.description?.slice(0, 1200),
        exception.stackTrace?.callFrames?.slice(0, 4).map(c => [c.functionName, c.lineNumber]));
    }
    if (message.method === 'Page.fileChooserOpened') fileChooserNode = message.params.backendNodeId;
    if (message.method !== 'Fetch.requestPaused') return;
    const { requestId, request } = message.params;
    const url = new URL(request.url);
    if (url.origin === authOrigin) observations.auth++;
    if (url.origin === functionsOrigin) {
      observations.functions++;
      if (journey && request.postData?.includes('"operation":"image"')) {
        const { slot, version } = JSON.parse(request.postData).data;
        mediaCalls.push(version + '/' + slot);
      }
    }
    if (url.origin === storageOrigin) {
      observations.storage++;
      if (url.searchParams.has('token')) blocked.add('private Storage download URL');
    }
    if (url.origin === firestoreOrigin) {
      observations.firestore++;
      if (pauseFirestore) {
        pausedFirestore.add(requestId);
        return;
      }
    }
    if (url.origin === authOrigin && request.method === 'POST') {
      if (url.pathname.endsWith(':signUp')) {
        signupRequests.add(requestId);
        if (delaySignup && !pendingSignup) {
          pendingSignup = requestId;
          return;
        }
      }
      if (failSignIn && url.pathname.endsWith(':signInWithPassword')) {
        void send('Fetch.failRequest', { requestId, errorReason: 'ConnectionRefused' }).catch(() => {});
        return;
      }
    }
    const sdk = request.url.startsWith('https://www.gstatic.com/firebasejs/13.3.0/');
    if (sdk) observations.staticSdk++;
    const allowed = [origin, authOrigin, firestoreOrigin, storageOrigin, functionsOrigin].includes(url.origin) ||
      sdk || ['data:', 'blob:'].includes(url.protocol);
    if (url.hostname === 'fonts.gstatic.com') {
      void send('Fetch.fulfillRequest', {
        requestId, responseCode: 200,
        responseHeaders: [
          { name: 'Content-Type', value: 'font/ttf' },
          { name: 'Access-Control-Allow-Origin', value: '*' },
        ],
        body: roboto.toString('base64'),
      }).catch(() => {});
      return;
    }
    if (!allowed) {
      if (privateCrud) console.error('Unexpected origin', url.origin,
        url.pathname === '/images/cleardot.gif' ? 'cleardot.gif' : 'other', 'after identity case', uiCases);
      blocked.add(url.origin);
    }
    void (allowed
      ? send('Fetch.continueRequest', { requestId })
      : send('Fetch.failRequest', { requestId, errorReason: 'BlockedByClient' })
    ).catch(() => {});
  });

  await send('Page.enable');
  await send('Runtime.enable');
  await send('Fetch.enable', { patterns: [{ urlPattern: '*' }] });
  const version = await send('Browser.getVersion');
  console.log(version.product);
  await send('Emulation.setDeviceMetricsOverride', {
    width: 840, height: 1120, deviceScaleFactor: 1, mobile: false,
  });
}

async function verifyCommunity() {
  const fixtures = await import('./publication_fixtures.mjs');
  const reader = await fixtures.person('Sam');
  await fixtures.gallery();
  const resize = async (width, height) => {
    await send('Emulation.setDeviceMetricsOverride', { width, height, deviceScaleFactor: 1, mobile: false });
    await delay(650);
  };
  await resize(1440, 960);
  await send('Page.navigate', { url: origin + '/#/community/home' });
  await route('/auth/login');
  await enableSemantics();
  await see('Welcome back');
  await enterSignIn(reader.email, reader.password);
  await tap('Login', 'button');
  await route('/community/home');
  await see('By Aina Noor');
  await see('By Mei Lim');
  await see('By Ravi Tan');
  await see('Project cover for Tin can succulent garden');
  await see('Project cover for Denim market tote');
  await see('Project cover for Cardboard desk organiser');
  await delay(800);
  await screenshot('desktop-home.png');
  await resize(390, 844);
  await screenshot('mobile-home.png');
  await tap('Explore', undefined, true);
  await route('/community/explore');
  await see('Search project titles');
  await see('Project cover for Tin can succulent garden');
  await delay(600);
  await screenshot('mobile-explore.png');
  await resize(1440, 960);
  await see('Project cover for Denim market tote');
  await delay(600);
  await screenshot('desktop-explore.png');
  await field('Search project titles', 'tIN ca');
  await see('Title A–Z');
  await see('By Aina Noor');
  await see('Project cover for Tin can succulent garden');
  await delay(400);
  assert.equal(await evaluate(elementScript('Denim market tote', 'return true;', null, true)), null);
  await screenshot('desktop-prefix.png');
  await field('Search project titles', 'absent');
  await see('No projects found');
  await tap('Clear filters', 'button');
  await see('Denim market tote');
  await tap('Garden', undefined, true);
  await see('By Aina Noor');
  await delay(600);
  assert.equal(await evaluate(elementScript('By Mei Lim', 'return true;', null, true)), null);
  await tap('By Aina Noor', undefined, true);
  await see('Final result for Tin can succulent garden');
  await see('Project cover for Tin can succulent garden');
  await see('Paintbrush');
  await see('Prepare the tins');
  await delay(600);
  await screenshot('desktop-detail.png');
  await resize(390, 844);
  await screenshot('mobile-detail.png');
  assert.ok(observations.functions > 0 && observations.firestore > 0 && observations.auth > 0);
  assert.equal(observations.storage, 0);
  assert.equal(blocked.size, 0);
  assert.equal(errors.length, 0);
  console.log('PASS B5-01 multi-creator Home, Explore, prefix, empty, reset, category, tutorial and photos');
  console.log('PASS loopback transport ' + JSON.stringify(observations));
}

try {
  await startBrowser();
  if (notifications) {
    const { verifyNotifications } = await import('./notification_journey.mjs');
    await verifyNotifications({send,origin,route,enableSemantics,see,enterSignIn,tap,delay,field,chooseLocalImage,
      appRoute,signInAt,screenshot,observations,blocked,errors,evaluate,elementScript});
  } else if (analytics) {
    const { verifyAnalytics } = await import('./analytics_journey.mjs');
    await verifyAnalytics({send,origin,route,enableSemantics,see,enterSignIn,tap,delay,
      appRoute,signInAt,screenshot,observations,blocked,errors,evaluate,elementScript});
  } else if (learning) {
    const {verifyLearning}=await import('./learning_journey.mjs');
    await verifyLearning({send,origin,route,enableSemantics,see,enterSignIn,tap,delay,chooseLocalImage,
      appRoute,signInAt,screenshot,observations,blocked,errors,evaluate,elementScript});
  } else if (assessment) {
    const { verifyAssessment } = await import('./assessment_journey.mjs');
    await verifyAssessment({send,origin,route,enableSemantics,see,enterSignIn,tap,delay,
      signInAt,screenshot,observations,blocked,errors,evaluate,elementScript});
  } else if (assignments) {
    const { verifyAssignments } = await import('./assignment_journey.mjs');
    await verifyAssignments({send,origin,route,enableSemantics,see,enterSignIn,tap,delay,
      appRoute,signInAt,screenshot,observations,blocked,errors,evaluate,elementScript});
  } else if (education) {
    const { verifyEducation } = await import('./education_journey.mjs');
    await verifyEducation({ send, origin, route, enableSemantics, see, enterSignIn, tap, delay, field,
      appRoute, signInAt, screenshot, observations, blocked, errors, evaluate, elementScript });
  } else if (social) {
    const { verifySocial } = await import('./social_journey.mjs');
    await verifySocial({ send, origin, route, enableSemantics, see, enterSignIn, tap, delay, field,
      appRoute, signInAt, screenshot, observations, blocked, errors, evaluate, elementScript });
  } else if (remakes) {
    const { verifyRemakes } = await import('./remakes_journey.mjs');
    await verifyRemakes({ send, origin, route, enableSemantics, see, enterSignIn, tap, delay, field,
      appRoute, signInAt, screenshot, observations, blocked, errors });
  } else if (journey) {
    const { verifyJourney } = await import('./publication_journey.mjs');
    await verifyJourney({ send, origin, route, enableSemantics, see, enterSignIn, tap, delay, field,
      ownedProjects, appRoute, chooseLocalImage, signInAt, screenshot, logOut, getProject, evidence,
      observations, blocked, errors, evaluate, elementScript, mediaCalls });
  } else if (community) {
    await verifyCommunity();
  } else {
  await verifyAppIdentity();
  assert.equal(uiCases, 8);
  if (privateCrud) await verifyPrivateCrud();
  if (projectProgress) await verifyProjectProgress();
  if (documentation) await verifyDocumentation();
  if (versionedStructure) await verifyVersionedStructure();
  if (workspace) await verifyWorkspace();

  await leaveFirestorePage();
  await send('Page.navigate', { url: origin + '/probe/' });
  const status = await waitFor('Firebase SDK probe result', () => evaluate('globalThis.upcycleDatabaseProbeResult'), 90000);
  console.log(status);
  assert.match(status, /^PASS /);
  assert.ok(observations.auth > 0, 'SDK made a loopback Auth request');
  assert.ok(observations.firestore > 0, 'SDK made a loopback Firestore request');
  if (documentation) assert.ok(observations.storage > 0, 'App made loopback Storage requests');
  if (versionedStructure) assert.ok(observations.functions > 0, 'App made loopback Functions requests');
  assert.equal(blocked.size, 0, 'Browser tried to contact an unexpected network origin');
  assert.equal(errors.length, 0, 'Browser raised an uncaught exception');
  console.log('PASS Local Auth and Firestore transport evidence: ' + JSON.stringify(observations));
  console.log('PASS No hosted Firebase service requests.');
  await screenshot('web-database-probe.png');
  }
} catch (error) {
  console.error(error.stack);
  console.error('Transport observations: ' + JSON.stringify(observations));
  console.error('Blocked origins: ' + [...blocked].join(', '));
  console.error('Browser errors: ' + [...new Set(errors)].join(', '));
  console.error(chromeOutput);
  if (!education && ws?.readyState === WebSocket.OPEN) await screenshot('web-diagnostic.png').catch(() => {});
  process.exitCode = 1;
} finally {
  try {
    if (!community) await cleanAuthFixtures();
  } catch (error) {
    console.error(error.message);
    process.exitCode = 1;
  }
  if (ws?.readyState === WebSocket.OPEN) {
    try {
      const paths = await evaluate('globalThis.upcycleDatabaseProbeFixtures ?? []');
      for (const fixturePath of paths) {
        assert.match(fixturePath, /^(users\/[A-Za-z0-9]+|projects\/[A-Za-z0-9]+~[A-Za-z0-9_-]+)$/);
        // Emulator-only teardown of the exact synthetic paths reported by the probe.
        const response = await fetch(firestoreOrigin +
          '/v1/projects/demo-upcycle/databases/(default)/documents/' + fixturePath, {
          method: 'DELETE', headers: { Authorization: 'Bearer owner' },
          redirect: 'error', signal: AbortSignal.timeout(10000),
        });
        assert.ok([200, 404].includes(response.status), 'Remove synthetic browser document');
      }
      if (paths.length) console.log('PASS Removed synthetic browser Firestore fixtures.');
    } catch (error) {
      console.error(error.message);
      process.exitCode = 1;
    }
  }
  await stopBrowser();
  server.close();
}
