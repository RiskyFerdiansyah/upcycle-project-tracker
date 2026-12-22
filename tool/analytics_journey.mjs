import assert from 'node:assert/strict';
import { createRequire } from 'node:module';
import { db, close } from './publication_fixtures.mjs';
import { fixture, join, claims, manage, send as action } from './education_fixtures.mjs';
import { setup } from './assignment_fixtures.mjs';
import { createEvaluator } from '../functions/engagement.js';
import { startService } from './engagement_local.mjs';

const require = createRequire(new URL('../functions/index.js', import.meta.url));
const { FieldValue } = require('firebase-admin/firestore');

export async function verifyAnalytics({send,origin,route,enableSemantics,see,enterSignIn,tap,delay,
  appRoute,signInAt,screenshot,observations,blocked,errors,evaluate,elementScript}) {
  assert.equal(process.env.B501_SUITE, 'b703chrome');
  const resize=async(width,height)=>{
    await send('Emulation.setDeviceMetricsOverride',{width,height,deviceScaleFactor:1,mobile:false});
    await delay(600);
  };
  const press=async label=>{await see(label);await tap(label,undefined,true);await delay(600);};
  const snap=async(name,label)=>{await see(label);await delay(500);await screenshot(name+'.png');};
  const absent=async label=>assert.equal(await evaluate(elementScript(label,'return true;',null,true)),null,label);
  const scroll=async deltaY=>{
    await send('Input.dispatchMouseEvent',{type:'mouseWheel',x:210,y:650,deltaX:0,deltaY});
    await delay(600);
  };
  let stage='fixtures';
  try {
    const {owner,student,classId,group}=await setup();
    const gap=await fixture('Tess Lin'), zero=await fixture('Zara Tan');
    const memberId=(await manage(owner,classId)).rows[0].id;
    await join(gap,group);
    await join(zero,group);
    const room=db.doc('classes/'+classId);
    await room.collection('members').doc(gap.uid).update({eventCoverageV1:FieldValue.delete()});
    await action(student,'addThread',{classId,role:'student',title:'Watering',body:'When should I water?',requestId:crypto.randomUUID()});
    const worker=await startService();
    try {
      const end=(await room.get()).readTime;
      await createEvaluator(worker)(owner.token,{classId,memberId,
        windowEnd:[end.seconds,Math.floor(end.nanoseconds/1000)*1000]});
    } finally {await worker.stop();}
    const home='/education/educator/home';
    const report='/education/educator/classes/'+classId+'/analytics';
    stage='educator sign-in';
    await resize(1080,1550);
    await send('Page.navigate',{url:origin+'/#'+home});
    await route('/auth/login');await enableSemantics();await see('Welcome back');
    await enterSignIn(owner.email,owner.password);await tap('Login','button');await route(home);
    stage='analytics tab';
    await see('Garden studio');await press('Analytics');await see('Choose an active class');
    await press('Garden studio');await route(report);
    stage='class coverage';
    await snap('01-class','2 of 3 learners with full coverage');
    await see('Discussion threads, 1');await see('No recorded activity');await see('0 of 7 signals covered');
    console.log('PASS Teaching tab shows 2 of 3 covered, one thread, one covered zero and one gap');
    stage='observed learner';
    await press('Sam Lee');await see('1 recorded event');
    await resize(390,1080);
    await snap('02-learner','Observed activity');
    await scroll(850);
    await snap('03-history','Saved checks');
    await see('Incompatible data');await see('Plan a check-in');await see('moodle.app2.ann-initial.v1');
    await absent('No saved checks yet.');await absent('Grade submission');
    console.log('PASS 390px learner breakdown, human review guidance and saved incompatible check');
    stage='gap';
    await resize(1080,1700);
    await press('Back to class analytics');await press('Tess Lin');
    await snap('04-missing','Insufficient data');
    await see('Enrollment coverage is missing');await see('No saved checks yet.');
    await absent('No recorded activity');
    console.log('PASS unknown coverage remains unavailable without a fabricated zero or classification');
    stage='class shortcut';
    const teachingClass='/education/educator/classes/'+classId;
    await appRoute(teachingClass);await route(teachingClass);await see('Class codes');
    await press('Class analytics');await route(report);await see('Sam Lee');
    await press('Tess Lin');await see('Insufficient data');
    console.log('PASS class analytics shortcut and existing class controls coexist');
    stage='revocation';
    await claims(owner,false);await press('Refresh analytics');
    await snap('05-revoked','Analytics unavailable');await absent('Tess Lin');await absent('Observed activity');
    console.log('PASS revoked claim clears private learner activity on refresh');
    stage='student';
    const learning='/education/student/home';
    await signInAt(student,student.password,learning,true);await resize(390,1000);
    await see('Garden studio');await absent('Analytics');
    await appRoute(report);await route('/community/home');await absent('Tess Lin');await absent('Model availability');
    await appRoute(learning);await route(learning);await press('Garden studio');await see('You are enrolled as a student.');
    await absent('Class analytics');await press('My progress');await snap('06-student','My progress');
    await absent('Model availability');await absent('Saved checks');await absent('Plan a check-in');
    console.log('PASS learner direct link redirected to Community and own progress remained descriptive');
    assert.equal((await db.collection('engagement_predictions').where('classId','==',classId).get()).size,1);
    assert.equal(blocked.size,0);assert.equal(errors.length,0);
    console.log('PASS isolated Chrome',JSON.stringify(observations));
  } catch(error) {
    console.log('Journey stopped at',stage);
    if(stage!=='fixtures'&&stage!=='educator sign-in')await screenshot('diagnostic.png');
    throw error;
  } finally {await close();}
}
