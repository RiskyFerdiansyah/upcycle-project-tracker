import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { fileURLToPath } from 'node:url';
import { call, ok, close, fixture, publish } from './publication_fixtures.mjs';
import { submitted, marks } from './assessment_fixtures.mjs';
import { send as action, details } from './education_fixtures.mjs';

export async function verifyNotifications({send,origin,route,enableSemantics,see,enterSignIn,tap,delay,field,chooseLocalImage,
  appRoute,signInAt,screenshot,observations,blocked,errors,evaluate,elementScript}) {
  assert.ok(['b801chrome','b802chrome'].includes(process.env.B501_SUITE));
  const ui = process.env.B501_SUITE === 'b802chrome';
  const resize=async(width,height)=>{
    await send('Emulation.setDeviceMetricsOverride',{width,height,deviceScaleFactor:1,mobile:false});
    await delay(450);
  };
  const press=async label=>{await see(label);await tap(label,undefined,true);await delay(600);};
  const snap=async(name,label)=>{await see(label);await delay(550);await screenshot(name+'.png');};
  const absent=async label=>assert.equal(await evaluate(elementScript(label,'return true;',null,true)),null,label);
  const home='/education/educator/home',inbox='/community/notifications',settings='/profile/settings';
  let stage='fixtures';
  try {
    const {owner,student,teach,classId,key}=await submitted();
    if (ui) await action(owner,'create',{...details,name:'Denim workshop',coverPath:'tote',requestId:randomUUID()});
    await action(owner,'assess',{...teach,...marks});
    const {publicationId,version}=await publish(await fixture(student));
    ok(await call(owner.token,{operation:'setLike',publicationId,version,revision:0,enabled:true,requestId:randomUUID()}));
    stage='educator sign-in';
    await resize(1040,900);
    await send('Page.navigate',{url:origin+'/#'+home});
    await route('/auth/login');await enableSemantics();await see('Welcome back');
    await enterSignIn(owner.email,owner.password);await tap('Login','button');await route(home);
    await see('Garden studio');
    if (ui) {
      stage='teaching tabs';
      await snap('desktop-teaching','Denim workshop');
      // Web headings may live on a nested accessibility node. Inspect the
      // computed tree instead of limiting heading matches to flt-semantics.
      const selectTab = async (label, title, capture) => {
        await tap(label);
        await delay(700);
        await see('Denim workshop');
        const {nodes} = await send('Accessibility.getFullAXTree');
        const heading = nodes.some(n => n.name?.value?.includes(title));
        const selected = nodes.some(n => n.name?.value === label &&
          n.properties?.some(p => p.name === 'selected' && p.value?.value === true));
        console.log('Teaching tab',label,'heading',heading,'selected',selected);
        assert.ok(heading || selected, 'Expected heading or active tab for ' + label);
        await screenshot(capture + '.png');
      };
      await selectTab('Classes','My classes','desktop-classes');
      await selectTab('Home','Education workspace','desktop-teaching');
      console.log('PASS desktop Teaching paired class cards, Classes and Home');
    }
    stage='teaching';
    await press('Notifications');await route(inbox);
    await snap('01-teaching','New assignment submission');
    await absent('Sam Lee');await absent(marks.feedback);
    await press('New assignment submission');
    await route('/education/educator/classes/'+classId+'/assignments/'+key.assignmentId);
    await see('Tin planter');
    console.log('PASS teaching inbox opened authorized assignment without disclosing learner identity in the notice');
    stage='student';
    await signInAt(student,student.password,'/education/student/home',true);
    await resize(390,844);await see('Garden studio');
    if (ui) await snap('mobile-learning','Garden studio');
    await press('Notifications');await route(inbox);
    await snap('02-learning','Your submission was reviewed');
    await absent('New assignment submission');await absent(marks.feedback);await absent('8 / 10');
    await press('Mark as read'); await see('Your submission was reviewed');await absent('Mark as read');
    assert.equal((await action(student,'classNotices',{role:'student',after:null})).rows[0].read,true);
    console.log('PASS learner inbox omitted grade and feedback, persisted read state');
    stage='switch groups';
    await press('Community');await see('Aina Noor liked your project');
    await press('Notifications and privacy');await route(settings);
    stage='preferences';
    await resize(860,1450);
    await press('Project likes');await press('Show names and project titles');await press('Save changes');
    await see('Preferences saved');await delay(4500);
    const saved=ok(await call(student.token,{operation:'notificationPreferences'}));
    assert.equal(saved.like,false);assert.equal(saved.showDetails,false);
    await snap('03-settings','Review my projects');
    console.log('PASS saved two settings from shared Community inbox');
    stage='restart';
    await signInAt(student,student.password,settings,true);
    await resize(390,900);await see('Project likes');
    await snap('04-restored','Inbox privacy');
    await appRoute(inbox);await route(inbox);await snap('05-private','Someone liked your project');
    await absent('Aina Noor');await absent('Tin can succulent garden');
    await press('Learning');await see('Your submission was reviewed');await absent('Mark as read');
    console.log('PASS fresh browser restored preferences, masked existing Community preview and retained read status');
    stage='removed';
    await action(owner,'remove',{classId,memberId:teach.target});
    await snap('06-removed','Notifications unavailable');
    await absent('Your submission was reviewed');
    await press('Community');await see('Someone liked your project');
    console.log('PASS removal cleared learner target, Community remained available');
    stage='profile and competing settings';
    await resize(900,1450);
    await appRoute('/profile');await route('/profile');await press('Notifications and privacy');
    await route(settings);await see('Project comments');
    await press('Project comments');
    // A second authenticated writer wins while this screen still has a draft.
    ok(await call(student.token,{operation:'saveNotificationPreferences',requestId:randomUUID(),
      ...saved,follow:false}));
    await press('Save changes');await see('Your settings changed.');
    await press('Reload settings');await see('Project comments');await absent('Reload settings');
    await press('Project likes');await press('Save changes');await see('Preferences saved');
    const merged=ok(await call(student.token,{operation:'notificationPreferences'}));
    assert.equal(merged.revision,3);assert.equal(merged.comment,true);
    assert.equal(merged.follow,false);assert.equal(merged.like,true);assert.equal(merged.showDetails,false);
    await press('Review my projects');await route('/community/projects');await see('Herb pot');
    console.log('PASS Profile conflict recovery discarded stale draft, preserved concurrent changes and opened own projects');
    if (ui) {
      stage='private cover in compact editor';
      const title='Window garden';
      const projects='/community/projects';
      const fixture=fileURLToPath(new URL('../assets/images/demo/garden-cover.jpg', import.meta.url));
      await resize(390,844);
      await appRoute('/community/project/new');await route('/community/project/new');
      await field('Project title',title);
      await chooseLocalImage(fixture);
      await snap('mobile-preview','Selected image preview');
      await press('Save private draft');await route(projects);
      await see(title);await see('Private project cover');
      await press(title);await see('Project cover');
      await absent('Delete draft');
      await press('Edit project');await see('Replace image');
      await field('Description (optional)','Three painted tins');
      await press('Save changes');await see('Edit project');
      await see('Three painted tins');await see('Project cover');
      stage='fresh session private cover';
      const before=observations.storage;
      await signInAt(student,student.password,projects,true);
      await resize(390,844);
      await see(title);await see('Private project cover');
      await press(title);await see('Three painted tins');
      await snap('mobile-restored','Project cover');
      assert.ok(observations.storage>before, 'Fresh session must retrieve media from local Storage');
      await absent('Delete draft');
      console.log('PASS compact private picker, preview, save, list, edit and fresh authenticated Storage read');
    }
    assert.equal(blocked.size,0);assert.equal(errors.length,0);
    console.log('PASS isolated Chrome',JSON.stringify(observations));
  } catch(error) {
    console.log('Journey stopped at',stage);
    if(stage!=='fixtures' && stage!=='educator sign-in') await screenshot('diagnostic.png');
    throw error;
  } finally {await close();}
}
