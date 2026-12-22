import assert from 'node:assert/strict';
import { db, close } from './publication_fixtures.mjs';
import { send as action } from './education_fixtures.mjs';
import { submitted, photos } from './assessment_fixtures.mjs';

export async function verifyAssessment({send,origin,route,enableSemantics,see,enterSignIn,tap,delay,
  signInAt,screenshot,observations,blocked,errors,evaluate,elementScript}) {
  assert.equal(process.env.B501_SUITE,'b603chrome');
  const resize=async(width=1080,height=1900)=>{
    await send('Emulation.setDeviceMetricsOverride',{width,height,deviceScaleFactor:1,mobile:false});
    await delay(550);
  };
  const exists=label=>evaluate(elementScript(label,'return true;',null,true));
  const absent=async label=>assert.equal(await exists(label),null,label);
  const press=async(label,button=false)=>{
    await see(label);
    await tap(label,button?'button':undefined,!button);
    await delay(650);
  };
  const button=label=>press(label,true);
  const type=async(label,text)=>{
    await press(label);
    await send('Input.insertText',{text});
    await delay(270);
  };
  // Keep the open review in a stable viewport during the decision. An
  // access refresh may close expanded history while resizing for a shot.
  const snap=async(name,expected)=>{
    await delay(450);
    await see(expected);
    await screenshot(name+'.png');
  };
  const view=async(staff=false)=>{
    if(staff){await see('Sam Lee');if(!await exists('History for Sam Lee'))await press('Sam Lee');}
    await see('View version 1');
    if(!await exists('Saved version 1'))await press('View version 1');
    await see('Grades and feedback');
  };
  let stage='setup';
  try{
    const g=await submitted();
    const {owner,student,key,classId,read,p}=g;
    const link=db.doc('publication_links/'+p.id);
    await db.doc('publication_environment/local').create({mode:'isolated-synthetic-accounts'});
    const path='/education/educator/classes/'+classId+'/assignments/'+key.assignmentId;
    const learning=path.replace('educator','student');
    await resize();
    await send('Page.navigate',{url:origin+'/#'+path});
    await route('/auth/login');await enableSemantics();await see('Welcome back');
    await enterSignIn(owner.email,owner.password);await button('Login');await route(path);
    stage='grading';
    await view(true);
    await see('Request revision');
    await type('Points 1','3');await type('Maximum 1','5');
    await type('Points 2','5');await type('Maximum 2','5');
    await type('Feedback','Good reuse. Reinforce the base.');
    await button('Review grade');await button('Release result');
    await see('graded');await delay(2400);await view(true);await see('Grade · 8 / 10');
    await snap('01-grade','Approve sharing');
    console.log('PASS educator released two manual scores and feedback for version 1');
    stage='approval';
    await button('Approve sharing');await button('Confirm decision');
    await delay(3000);await view(true);await see('Revoke approval');
    await snap('02-approval','Revoke approval');
    assert.equal((await action(student,'snapshot',read)).review.permission.consented,false);
    assert.equal((await link.get()).exists,false);
    console.log('PASS educator approval did not consent or publish');
    stage='student';
    await signInAt(student,student.password,learning,true);await resize(390,1500);
    await view();await see('Grade · 8 / 10');await see('Reinforce the base');
    await absent('Review grade');await absent('Approve sharing');
    await snap('03-result','Allow sharing');
    await button('Allow sharing');await button('Confirm decision');
    await delay(3000);await view();await see('Consent recorded');
    await snap('04-consent','Withdraw consent');
    assert.equal((await link.get()).exists,false);
    console.log('PASS student saw own released feedback in a fresh session and opted in at version 1');
    stage='preview';
    await photos(g);
    await resize(990,2800);await button('Open private project');await see('Replace cover photo');
    await press('Category');await press('Garden');await press('Difficulty');await press('Easy');
    await button('Preview publication');await see('I have permission');
    await tap('I have permission','checkbox',true);await delay(450);
    await absent('Reinforce the base');await absent('Grade · 8');
    await snap('05-preview','Publish preview');
    stage='publish';
    await button('Publish preview');await see('Publish this synthetic project?');await button('Publish');
    await see('Published · Version 1');await resize(990,1080);
    await snap('06-published','Published · Version 1');
    assert.equal((await link.get()).get('status'),'published');
    console.log('PASS student confirmed the two-photo Community preview and published with no project grant');
    stage='withdraw';
    await signInAt(student,student.password,learning,true);await resize();
    await view();await button('Withdraw consent');await button('Confirm decision');
    await delay(3000);await view();await see('Allow sharing');await see('Grade · 8 / 10');
    const state=(await link.get()).data();
    assert.equal(state.status,'archived');
    assert.equal((await db.doc('publications/'+state.publicationId).get()).get('status'),'archived');
    assert.equal((await db.doc('publication_fixtures/'+p.id).get()).exists,false);
    const events=await db.collection('activity_logs').where('classId','==',classId).get();
    assert.deepEqual(events.docs.map(d=>d.get('eventType')),['assignment_submitted']);
    await snap('07-withdrawn','Allow sharing');
    assert.equal(blocked.size,0);assert.equal(errors.length,0);
    console.log('PASS fresh-session withdrawal archived both public head and private link, retained grade and one event');
    console.log('PASS isolated Chrome',JSON.stringify(observations));
  }catch(err){
    console.log('Journey stopped at',stage);
    if(await exists('Teaching')||await exists('Learning')||await exists('Private project'))
      await screenshot('diagnostic.png');
    throw err;
  }finally{await close();}
}
