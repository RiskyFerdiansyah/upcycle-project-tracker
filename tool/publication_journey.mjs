import assert from 'node:assert/strict';
import { fileURLToPath } from 'node:url';
import { createRequire } from 'node:module';
import path from 'node:path';
import { randomUUID } from 'node:crypto';
import { db, person, call, ok, close } from './publication_fixtures.mjs';

const require = createRequire(new URL('../functions/index.js', import.meta.url));
const sharp = require('sharp');

export async function verifyJourney({ send, origin, route, enableSemantics, see, enterSignIn, tap, delay, field,
  ownedProjects, appRoute, chooseLocalImage, signInAt, screenshot, logOut, getProject, evidence,
  observations, blocked, errors, evaluate, elementScript, mediaCalls }) {
  assert.equal(process.env.B501_SUITE, 'journey');
  const home = '/community/home', explore = '/community/explore';
  const title = 'Tin can succulent garden';
  const resize = async (width = 1050, height = 2150) => {
    await send('Emulation.setDeviceMetricsOverride', { width, height, deviceScaleFactor: 1, mobile: false });
    await delay(550);
  };
  const snap = async name => {
    await delay(500);
    await screenshot(name + '.png');
  };
  const login = async account => {
    await appRoute(home);
    await route('/auth/login');
    await enableSemantics();
    await see('Welcome back');
    await enterSignIn(account.email, account.password);
    await tap('Login', 'button');
    await route(home);
  };
  const go = async url => { await appRoute(url); await route(url); };
  const button = async label => { await tap(label, 'button'); await delay(430); };
  const text = async label => { await tap(label, undefined, true); await delay(440); };
  const bottom = async () => {
    await send('Input.dispatchMouseEvent', { type: 'mouseWheel', x: 430, y: 620, deltaX: 0, deltaY: 2900 });
    await delay(450);
  };
  try {
    const owner = await person('Aina Noor');
    const reader = await person('Sam Lee');
    await db.doc('publication_environment/local').create({ mode: 'isolated-synthetic-accounts' });
    await resize();
    await send('Page.navigate', { url: origin + '/#' + home });
    await route('/auth/login');
    await login(owner);
    await see('No published projects yet');
    await go('/community/project/new');
    await field('Project title', title);
    await field('Description (optional)', 'Turn empty tins into a small windowsill succulent garden.');
    await button('Save private draft');
    await route('/community/projects');
    await see(title);
    const [project] = await ownedProjects(owner.uid, owner.token);
    const projectId = project.name.split('/').at(-1);
    const details = '/community/projects/' + projectId;
    await go(details);
    await button('Edit project');
    await route(details + '/edit');
    await text('Materials');
    await button('Add material');
    await field('Material name', 'Clean tins');
    await field('Quantity', '3');
    await button('Save entry');
    await see('Clean tins');
    await text('Materials');
    await text('Tools');
    await button('Add tool');
    await field('Tool name', 'Paintbrush');
    await button('Save entry');
    await see('Paintbrush');
    await text('Tools');
    await text('Tutorial steps');
    await button('Add step');
    await field('Step title', 'Plant the succulents');
    await field('Instructions', 'Paint the tins, let them dry and add a potted succulent to each one.');
    await button('Save entry');
    await see('Plant the succulents');
    await button('Save changes');
    await route(details);
    await see('Not started · 0 of 1');
    await tap('Plant the succulents', 'checkbox', true);
    await see('In progress · 1 of 1');
    await button('Complete project');
    await see('Completed · 1 of 1');
    await see('Choose cover photo');
    assert.equal((await db.doc('publication_links/' + projectId).get()).exists, false);
    assert.equal((await db.doc('publication_fixtures/' + projectId).get()).exists, false);
    console.log('PASS ordinary UI draft, material, tool, required step and explicit completion without publication');
    for (const [i, label] of ['cover photo', 'final photo'].entries()) {
      const image = path.resolve(evidence, 'input-' + i + '.jpg');
      await sharp(fileURLToPath(new URL('./fixtures/workshop.png', import.meta.url)))
        .extract({ left: i * 768 + 6, top: 6, width: 756, height: 329 }).jpeg({ quality: 92 }).toFile(image);
      await chooseLocalImage(image, 'Choose ' + label, 'Use ' + label);
      if (!i) {
        await signInAt(owner, owner.password, details, true);
        await resize();
        await see('Use cover photo');
        console.log('PASS pending upload ticket restored after fresh Chrome process');
      }
      await button('Use ' + label);
      await see('Replace ' + label);
    }
    await resize(890, 975);
    await bottom();
    await snap('selection');
    const publish = async version => {
      await resize();
      await text('Category');
      await text('Garden');
      await text('Difficulty');
      await text('Easy');
      await button('Preview publication');
      await see('I have permission');
      await tap('I have permission', 'checkbox', true);
      await delay(450);
      await resize(1150, 1340);
      await bottom();
      if (version === 1) await snap('preview');
      await button('Publish preview');
      await see('Publish this synthetic project?');
      await button('Publish');
      await see('Published · Version ' + version);
      await resize(900, 990);
      await bottom();
      await snap(version === 1 ? 'published' : 'republished');
      const link = (await db.doc('publication_links/' + projectId).get()).data();
      assert.equal(link.version, version);
      return link.publicationId;
    };
    const publicationId = await publish(1);
    const discover = async (version, accountB) => {
      await resize(1280, 940);
      await go(home);
      await see('By Aina Noor');
      await see('Project cover for ' + title);
      if (accountB) await snap('reader-home');
      await go(explore);
      await see('Search project titles');
      await field('Search project titles', 'tin ca');
      await see('Title A–Z');
      await see('Project cover for ' + title);
      if (accountB) {
        await resize(390, 844);
        await snap('reader-explore');
        await resize(1280, 940);
      }
      await text('By Aina Noor');
      await see('Version ' + version);
      await see('Plant the succulents');
      await see('Paintbrush');
      await see('Project cover for ' + title);
      await see('Final result for ' + title);
      if (accountB) await snap('reader-tutorial');
    };
    await discover(1, false);
    await signInAt(owner, owner.password, details, true);
    await resize();
    await see('Published · Version 1');
    console.log('PASS owner preview, consent, publish, Home, Explore, search, detail and restart');
    await logOut();
    await login(reader);
    await discover(1, true);
    assert.equal((await getProject(projectId, reader.token)).status, 403);
    const mutation = { operation: 'archive', projectId, revision: 1, publicationRevision: 1, requestId: randomUUID() };
    assert.equal((await call(reader.token, mutation)).status, 403);
    console.log('PASS second ordinary account discovery and private read and archive denial');
    await logOut();
    await signInAt(owner, owner.password, details);
    await resize();
    await button('Archive publication');
    await see('Archive this synthetic project?');
    await button('Archive');
    await see('Archived · Version 1');
    await resize(900, 980);
    await bottom();
    await snap('archived');
    const revoked = async () => {
      for (const slot of [null, 'cover', 'result', 'thumbnail']) {
        const data = { publicationId, version: 1, ...(slot ? { operation: 'image', slot } : { operation: 'detail' }) };
        assert.equal((await call(reader.token, data)).status, 404);
      }
    };
    await revoked();
    await logOut();
    await login(reader);
    await see('No published projects yet');
    await go(explore);
    await see('No published projects yet');
    await logOut();
    await signInAt(owner, owner.password, details);
    await resize();
    await button('Reopen project');
    await see('In progress · 1 of 1');
    await button('Complete project');
    await see('Replace cover photo');
    assert.equal(await publish(2), publicationId);
    await revoked();
    await logOut();
    await login(reader);
    await discover(2, false);
    ok(await call(reader.token, { operation: 'detail', publicationId, version: 2 }));
    const root = (await db.doc('projects/' + projectId).get()).data();
    ok(await call(owner.token, { ...mutation, revision: root.revision, publicationRevision: 3,
      requestId: randomUUID() }));
    await see('Tutorial unavailable');
    assert.equal(await evaluate(elementScript('Plant the succulents', 'return true;', null, true)), null);
    console.log('PASS live reader loses open detail on remote owner archive');
    console.log('PASS archive revocation, reopen, re-complete, fresh preview, stable version 2 and reader isolation');
    assert.equal(observations.storage, 0);
    assert.equal(blocked.size, 0);
    console.log('Image calls', mediaCalls.join(','));
    assert.equal(errors.length, 0);
    console.log('PASS loopback transport', JSON.stringify(observations), 'image calls', mediaCalls.join(','));
  } finally {
    await close();
  }
}
