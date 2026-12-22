import assert from 'node:assert/strict';
import { db, close } from './publication_fixtures.mjs';
import { fixture, create, code, join, send as action, manage, grant } from './education_fixtures.mjs';

export async function verifyEducation({ send, origin, route, enableSemantics, see, enterSignIn, tap,
  delay, field, appRoute, signInAt, screenshot, observations, blocked, errors, evaluate, elementScript }) {
  assert.equal(process.env.B501_SUITE, 'b601chrome');
  const home = '/community/home', access = '/workspaces/education-access';
  const learn = '/education/student/home', teach = '/education/educator/home';
  const click = async label => { await tap(label, undefined, true); await delay(700); };
  const button = async label => { await tap(label, 'button'); await delay(700); };
  const go = async path => { await appRoute(path); await route(path); await delay(550); };
  // These forms have one empty field above the submit button. Flutter
  // may merge the help text with its field label. Never read back a
  // private field value. The server response verifies the input.
  const privateField = async (label, submit, text) => {
    await see(submit);
    await delay(400);
    const rect = 'const {x,y,width,height}=node.getBoundingClientRect();return {x:x+width/2,y:y+height/2};';
    const pos = await evaluate(elementScript(label, rect, null, true));
    const btn = await evaluate(elementScript(submit, rect, 'button'));
    const x = btn.x, y = pos && pos.y < btn.y && pos.y > btn.y - 145 ? pos.y : btn.y - 70;
    for (const type of ['mousePressed','mouseReleased']) {
      await send('Input.dispatchMouseEvent', {type,x,y,button:'left',clickCount:1});
    }
    await delay(250);
    await send('Input.insertText', {text});
    await delay(280);
    await button(submit);
  };
  const absent = async label => assert.equal(await evaluate(elementScript(label, 'return true;', null, true)), null);
  const resize = async (width, height) => {
    await send('Emulation.setDeviceMetricsOverride', {width, height, deviceScaleFactor:1, mobile:false});
    await delay(500);
  };
  // Flutter exposes selectable text as a read-only input in Chrome. Only
  // match the issued token in memory, never persist the accessibility tree.
  const displayedCredential = () => evaluate(`(() => {
    function find(root) {
      for (const el of root.querySelectorAll('*')) {
        const values = [el.value, el.getAttribute('aria-valuetext'), el.getAttribute('aria-label'),
          el.localName === 'flt-semantics' ? el.textContent : null];
        for (const value of values) {
          const token = typeof value === 'string' && value.match(/[CI]\\.[A-Za-z0-9]{20}\\.[A-Za-z0-9_-]{32}/);
          if (token) return token[0];
        }
        if (el.shadowRoot) {
          const inner = find(el.shadowRoot);
          if (inner) return inner;
        }
      }
      return null;
    }
    return find(document);
  })()`);
  const snap = async name => {
    await delay(650);
    assert.ok(!(await displayedCredential()), 'Dismiss the credential before capture');
    await screenshot(name + '.png');
  };
  const take = async prefix => {
    await see('Shown once');
    let token;
    for (let n = 0; !token && n < 12; n++) {
      await delay(120);
      token = await displayedCredential();
    }
    assert.ok(typeof token === 'string' && token.startsWith(prefix), 'One-time credential visible');
    await button('Dismiss credential');
    return token;
  };
  try {
    const teacher = await fixture('Aina Noor', true), student = await fixture('Sam Lee');
    const other = await fixture('Ravi Tan', true);
    const otherId = await create(other, 'Textile workshop');
    await join(teacher, await code(other, otherId));
    await resize(1100, 1000);
    await send('Page.navigate', { url: origin + '/#' + home });
    await route('/auth/login'); await enableSemantics(); await see('Welcome back');
    await enterSignIn(teacher.email, teacher.password); await button('Login'); await route(home);
    await go('/workspaces'); await see('Open Teaching'); await see('Open Learning');
    await delay(700); await click('Open Teaching');
    console.log('Workspace switch', await evaluate('location.hash'), (await db.doc('users/' + teacher.uid).get()).get('lastEducationContext'));
    await route(teach);
    await see('No classes yet'); await button('Create class');
    await field('Class name', 'Tin garden lab'); await field('Description', 'Turn an empty tin into a small herb planter.');
    await field('Institution', 'Upcycle Studio'); await field('Academic period', 'Spring 2027');
    await button('Save class'); await see('Edit class');
    const id = (await action(teacher, 'classes', { role:'educator', after:null })).rows[0].id;
    const room = '/education/educator/classes/' + id;
    await route(room); await see('Tin garden lab'); await snap('01-class');
    await click('Class codes'); await button('Generate code');
    const group = await take('C.');
    await see('0 of 30 uses'); await snap('02-code-status');
    await click('Invitations');
    await privateField('Learner reference', 'Create invitation', student.recipient);
    const individual = await take('I.');
    await see('Sam Lee'); await snap('03-invitation-status');
    console.log('PASS verified Teaching, create, code and learner-bound invitation issued and dismissed');
    await go(teach); await see('Tin garden lab'); await absent('Textile workshop'); await snap('04-teaching');
    await go('/workspaces'); await click('Open Learning'); await route(learn);
    await see('Textile workshop'); await absent('Tin garden lab'); await absent('Create class');
    await go('/education/educator/classes/' + otherId); await see('Class unavailable'); await absent('Textile workshop');
    console.log('PASS dual-role dashboards and wrong-role deep-link denial');
    await signInAt(student, student.password, access, true);
    await resize(390, 844);
    await privateField('Code or invitation', 'Join class', 'invalid'); await see('Invalid, expired');
    await privateField('Code or invitation', 'Join class', individual);
    await see('Enrollment confirmed'); await button('Open Learning'); await route(learn);
    await see('Tin garden lab'); await absent('Create class'); await snap('05-learning');
    await click('Tin garden lab'); await see('You are enrolled as a student');
    await absent('Class codes'); await absent('Sam Lee'); await snap('06-student');
    await appRoute(room); await route(home);
    await go(access); await privateField('Code or invitation', 'Join class', group);
    await see('You already belong'); assert.equal((await manage(teacher, id, 'code')).rows[0].uses, 0);
    console.log('PASS mobile invalid entry, invitation join, student detail, denied Teaching and duplicate without code use');
    await signInAt(teacher, teacher.password, room, true);
    await see('Sam Lee'); await snap('07-roster');
    await button('Remove student'); await button('Confirm remove student'); await see('0 enrolled');
    assert.equal((await grant(student).get()).get('learningCount'), 0);
    await button('Archive class'); await button('Confirm archive class'); await see('Archived class');
    await absent('Edit class'); await snap('08-archive');
    await signInAt(student, student.password, home, true);
    await appRoute(learn); await route(home); await absent('Tin garden lab');
    // Explicit class entry is now instrumented. Enrollment, invalid input,
    // denied routes, refreshes, removal and archival create no class events.
    const activity=await db.collection('activity_logs').where('classId','==',id).get();
    assert.deepEqual(activity.docs.map(d=>[d.get('eventType'),d.get('subjectUid')]),
      [['class_view',student.uid]]);
    console.log('PASS persisted roster, removal, read-only archive and revoked route after fresh sign-in');
    assert.equal(blocked.size, 0); assert.equal(errors.length, 0); assert.equal(observations.storage, 0);
    console.log('PASS loopback Chrome', JSON.stringify(observations));
  } catch (error) {
    console.log('Journey step', await evaluate('location.hash'));
    for (const label of ['Open Teaching', 'Open Learning', 'could not be saved', 'No classes yet',
      'Class unavailable', 'Invalid, expired', 'Check all fields', 'Checking Education access', 'Could not confirm',
      'Education workspace', 'This class or action', 'Class codes', 'Shown once', 'Create class', 'Join class',
      'Learner reference','Create invitation','16-character','Enter a code','Enrollment confirmed','Tin garden lab']) {
      if (await evaluate(elementScript(label, 'return true;', null, true))) console.log('Visible', label);
    }
    throw error;
  } finally { await close(); }
}
