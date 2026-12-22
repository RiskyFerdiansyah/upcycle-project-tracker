import assert from 'node:assert/strict';
import { spawn } from 'node:child_process';
import { once } from 'node:events';
import { createServer } from 'node:http';
import { mkdir, mkdtemp, readFile, writeFile, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { setTimeout as delay } from 'node:timers/promises';
function launchChrome() {
  launchError = undefined;
  chrome = spawn(process.env.CHROME_EXECUTABLE ?? 'C:/Program Files/Google/Chrome/Application/chrome.exe', [
    '--headless=new', '--disable-gpu', '--disable-background-networking',
    '--disable-extensions', '--no-first-run', '--no-default-browser-check',
    '--remote-debugging-port=0', '--user-data-dir=' + profile, 'about:blank',
  ], { windowsHide: true });
  chrome.on('error', error => { launchError = error; });
  chrome.stderr.resume();
}

let ws;
let requestId = 0;
const calls = new Map();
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

async function waitFor(label, check, milliseconds = 10000) {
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
  if (profile && path.dirname(path.resolve(profile)) === path.resolve(tmpdir()) && /^upcycle-chrome-[\w-]+$/.test(path.basename(profile))) await rm(profile, { recursive: true, force: true, maxRetries: 3, retryDelay: 250 }).catch(() => {});
  ws = undefined;
  calls.clear();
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
    const event = message.method, p = message.params;
    if (event === 'Runtime.exceptionThrown') report(p.exceptionDetails.exception?.description || p.exceptionDetails.text);
    if (event === 'Runtime.consoleAPICalled' && ['error','warning'].includes(p.type)) {
      report(p.args.map(a => a.value ?? a.description).join(' '));
    }
    if (event === 'Log.entryAdded' && ['error','warning'].includes(p.entry.level)) report(p.entry.text);
    if (event === 'Network.requestWillBeSent') {
      const url = new URL(p.request.url);
      if (['data:', 'blob:'].includes(url.protocol)) return;
      if (url.origin !== origin || p.request.method !== 'GET') report('Unexpected request ' + url.origin + url.pathname);
      requests.add(url.pathname);
    }
    if (event === 'Network.responseReceived' && p.response.status >= 400) report(p.response.status + ' ' + p.response.url);
    if (event === 'Network.loadingFailed' && !p.canceled) report(p.errorText);
    if (event === 'Network.webSocketCreated') report('Unexpected WebSocket');
  });
  for (const domain of ['Page','Runtime','Log','Network']) await send(domain + '.enable');
  console.log((await send('Browser.getVersion')).product, origin, new Date().toISOString());
}

const online = process.argv.includes('--online');
const evidence = online ? 'docs/evidence/beta-01' : '.dart_tool/beta01/local';
await mkdir(evidence, { recursive: true });
const requests = new Set(), errors = [];
const assetLoaded = name => waitFor(name, () => evaluate(
  'performance.getEntriesByType("resource").some(e => e.name.endsWith(' + JSON.stringify(name) + ') && e.responseEnd > 0)'
));
let chrome, profile, launchError, server;
function report(message) {
  if (errors.includes(message)) return;
  console.error('Browser:', message.slice(0, 300));
  errors.push(message);
}

let origin = 'https://upcycle-beta-1.web.app';
if (!online) {
  const headers = JSON.parse(await readFile('firebase.beta.json')).hosting.headers[0].headers;
  const types = {'.html':'text/html', '.js':'text/javascript', '.wasm':'application/wasm', '.json':'application/json',
    '.ttf':'font/ttf', '.otf':'font/otf', '.png':'image/png', '.jpg':'image/jpeg'};
  const inventory = JSON.parse(await readFile('build/beta-checksums.json'));
  server = createServer(async (req, res) => {
    const file = new URL(req.url, 'http://127.0.0.1').pathname.slice(1) || 'index.html';
    if (!Object.hasOwn(inventory, file)) return res.writeHead(404).end();
    for (const {key,value} of headers) res.setHeader(key, value);
    res.setHeader('Content-Type', types[path.extname(file)] || 'application/octet-stream');
    res.end(await readFile(path.join('build/beta-web', file)));
  });
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  origin = 'http://127.0.0.1:' + server.address().port;
}

const resize = async (width, height, mobile = false) => {
  await send('Emulation.setDeviceMetricsOverride', { width, height, deviceScaleFactor: 1, mobile });
  await delay(550);
};
const press = async label => { await tap(label, undefined, true); await delay(450); };
const button = async label => { await tap(label, 'button'); await delay(450); };
const absent = async label => assert.equal(await evaluate(elementScript(label, 'return true;', null, true)), null, label);
const snap = async name => { await delay(500); await screenshot(name + '.png'); };
const reload = async () => { await send('Page.reload'); await delay(1000); await enableSemantics(); };
try {
  await startBrowser();
  await resize(1440, 960);
  const started = performance.now();
  await send('Page.navigate', { url: origin + '/' });
  await enableSemantics();
  await see('Discover Creative Ideas');
  assert.equal(await evaluate('document.title'), 'Upcycle v0.1.0-beta.1');
  await assetLoaded('onboarding_1_discover_upcycling.png');
  if (!online) await assetLoaded('PlusJakartaSans.ttf');
  console.log('Start to accessible onboarding and illustration (ms)', Math.round(performance.now()-started));
  await snap('onboarding');
  await button('Next');
  await see('Create Your Own Project');
  await assetLoaded('onboarding_2_create_share.png');
  await button('Next');
  await see('Track Your Progress');
  await assetLoaded('onboarding_3_track_progress.png');
  const entered = performance.now();
  await tap('Explore Demo', 'button');
  await route('/community/home');
  await see('Hello, Sam!');
  for (const name of ['Aina Noor', 'Mei Lim', 'Ravi Tan']) await see('By ' + name);
  await see('Project cover for Tin can succulent garden');
  await see('Project cover for Denim market tote');
  await see('Project cover for Cardboard desk organiser');
  for (const id of ['garden', 'tote', 'organiser']) await assetLoaded(id + '-cover.jpg');
  console.log('Enter demo to three accessible cards and cover resources (ms)', Math.round(performance.now()-entered));
  await absent('Switch workspace');
  await snap('desktop-home');
  console.log('PASS onboarding, demo notice, profile greeting, Home and three covers');
  await resize(390, 844, true);
  await snap('mobile-home');
  await press('Explore');
  await route('/community/explore');
  await see('Search project titles');
  await see('Project cover for Tin can succulent garden');
  await snap('mobile-explore');
  if (!online) {
    const scrollToCard = async (label, deltaY) => {
      await send('Input.dispatchMouseEvent', {type:'mouseWheel', x:195, y:560, deltaX:0, deltaY});
      await waitFor(label + ' visible', () => evaluate(elementScript(label,
        'const r=node.getBoundingClientRect(); return r.top < 750 && r.bottom > 94;', null, true)));
    };
    const scroll = performance.now();
    await scrollToCard('By Ravi Tan', 1350);
    console.log('Mobile wheel to third card in viewport (ms)', Math.round(performance.now()-scroll));
    await scrollToCard('By Aina Noor', -1600);
    await delay(350);
  }
  const opened = performance.now();
  await tap('By Aina Noor', undefined, true);
  await see('Materials');
  console.log('Mobile tutorial from tap to materials semantics (ms)', Math.round(performance.now()-opened));
  await snap('mobile-tutorial');
  await send('Input.dispatchMouseEvent', {type:'mouseWheel',x:195,y:540,deltaX:0,deltaY:720});
  await see('Prepare the tins');
  await see('Final result for Tin can succulent garden');
  await assetLoaded('garden-result.jpg');
  await snap('mobile-steps');
  await button('Back');
  await route('/community/explore');
  await see('Search project titles');
  await resize(1440, 960);
  await reload();
  await see('Search project titles');
  await see('By Mei Lim');
  await delay(600);
  await field('Search project titles', 'tIN ca');
  await see('Title A–Z');
  await see('By Aina Noor');
  await absent('By Mei Lim');
  await field('Search project titles', 'absent');
  await see('No projects found');
  await button('Clear filters');
  await see('By Ravi Tan');
  await press('Garden');
  await see('By Aina Noor');
  await absent('By Mei Lim');
  await button('Reset');
  await press('Any level');
  await press('Medium');
  await see('By Mei Lim');
  await absent('By Aina Noor');
  await button('Reset');
  await press('Newest');
  await press('Title A–Z');
  await see('By Ravi Tan');
  assert.ok((await target('By Ravi Tan', null, true)).x < (await target('By Aina Noor', null, true)).x);
  const reopened = performance.now();
  await tap('By Aina Noor', undefined, true);
  await route('/community/publications/garden');
  await see('Final result for Tin can succulent garden');
  await see('Paintbrush');
  await see('Prepare the tins');
  console.log('Desktop tutorial from tap to step semantics (ms)', Math.round(performance.now()-reopened));
  await snap('desktop-tutorial');
  await reload();
  await see('Final result for Tin can succulent garden');
  await see('Add the plants');
  for (const [id, title] of [['tote', 'Denim market tote'], ['organiser', 'Cardboard desk organiser']]) {
    await appRoute('/community/publications/' + id);
    await route('/community/publications/' + id);
    await see('Final result for ' + title);
    await assetLoaded(id + '-result.jpg');
  }
  console.log('PASS mobile navigation, prefix, empty state, category, difficulty, sorting, tutorial and direct reload');
  await appRoute('/community/demo');
  await see('Glass Jar Lantern');
  await press('Glass Jar Lantern');
  await see('Step-by-step instructions');
  await absent('Recreate project');
  await resize(1160, 1240);
  await appRoute('/community/home');
  await see('Hello, Sam!');
  await button('Create project');
  await field('Project title', 'Desk tray');
  await button('Save private draft');
  await see('Desk tray');
  await reload();
  await see('Desk tray');
  await press('Desk tray');
  await button('Edit project');
  await field('Project title', 'Cardboard tray');
  await press('Materials');
  await button('Add material');
  await field('Material name','Cardboard');
  await field('Quantity','2');
  await button('Save entry');
  await press('Materials');
  await press('Tools');
  await button('Add tool');
  await field('Tool name','Ruler');
  await button('Save entry');
  await press('Tools');
  await press('Tutorial steps');
  await button('Add step');
  await field('Step title','Fold the sides');
  await field('Instructions','Fold the edges up to form a tray.');
  await button('Save entry');
  await button('Save changes');
  await see('Tutorial checklist');
  await see('Ruler');
  await see('Cardboard tray');
  await tap('Fold the sides','checkbox',true);
  await see('In progress · 1 of 1 required steps');
  await button('Complete project');
  await see('Completed · 1 of 1 required steps');
  await absent('Publish');
  await absent('Choose image');
  await absent('Delete draft');
  await reload();
  await see('Completed · 1 of 1 required steps');
  await button('Reopen project');
  await see('In progress · 1 of 1 required steps');
  await tap('Fold the sides','checkbox',true);
  await see('Delete draft');
  await button('Delete draft');
  await button('Delete draft');
  await see('No projects yet');
  console.log('PASS original catalog, local create, edit, material, tool, step, checklist, completion, reload, reopen and eligible deletion');
  await button('Create a draft');
  await field('Project title','Reset sample');
  await button('Save private draft');
  await see('Reset sample');
  await press('Profile');
  await see('Sam · Demo profile');
  await button('Reset Demo Data');
  await button('Reset projects');
  await button('View My Projects');
  await see('No projects yet');
  await reload();
  await see('No projects yet');
  for (const destination of ['/auth/login','/auth/register','/profile/account','/education','/community/project/tin-can-planter/recreate']) {
    await appRoute(destination);
    await route(destination);
    await see('Page not found');
    await absent('Password');
    await absent('Publish');
    await button('Community home');
    await see('Hello, Sam!');
  }
  console.log('PASS reset after refresh and disabled account, education and remake URLs');
  assert.equal(errors.length, 0);
  console.log('PASS no console warnings, errors, failed loads, cross-origin or non-GET requests. Distinct paths:', requests.size);
  console.log([...requests].sort().join(' '));
} catch (error) {
  console.error(error.message);
  if (ws?.readyState === WebSocket.OPEN) {
    const { data } = await send('Page.captureScreenshot', { format: 'png' });
    await writeFile('.dart_tool/beta01/diagnostic.png', Buffer.from(data, 'base64'));
    console.log(await evaluate('location.hash'));
  }
  process.exitCode = 1;
} finally {
  await stopBrowser();
  server?.close();
}
