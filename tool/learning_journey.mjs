import assert from 'node:assert/strict';
import { close } from './publication_fixtures.mjs';
import { send as action,claims } from './education_fixtures.mjs';
import { writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { submitted } from './assessment_fixtures.mjs';

export async function verifyLearning({send,origin,route,enableSemantics,see,enterSignIn,tap,delay,
  appRoute,signInAt,screenshot,observations,blocked,errors,evaluate,elementScript,chooseLocalImage}){
  assert.equal(process.env.B501_SUITE,'b604chrome');
  const resize=async(width=1080,height=1240)=>{
    await send('Emulation.setDeviceMetricsOverride',{width,height,deviceScaleFactor:1,mobile:false});
    await delay(600);
  };
  const press=async(label,exact=false)=>{
    await see(label);await tap(label,exact?'button':undefined,!exact);await delay(720);
  };
  const button=label=>press(label,true);
  const go=async path=>{await appRoute(path);await route(path);await delay(600);};
  const type=async(label,text)=>{
    await press(label);await send('Input.insertText',{text});await delay(300);
  };
  const snap=async(name,label)=>{await see(label);await delay(480);await screenshot(name+'.png');};
  const exists=label=>evaluate(elementScript(label,'return true;',null,true));
  const absent=async label=>assert.equal(await exists(label),null,label);
  let stage='setup';
  try{
    const {owner,student,classId}=await submitted();
    const teaching='/education/educator/classes/'+classId+'/activities/';
    const learning=teaching.replace('educator','student');
    const staff=teaching+'resources',dashboard='/education/student/home';
    await resize();
    await send('Page.navigate',{url:origin+'/#'+staff});
    await route('/auth/login');await enableSemantics();await see('Welcome back');
    await enterSignIn(owner.email,owner.password);await button('Login');await route(staff);
    stage='share a resource';
    await button('New resource');await type('Title','Tin care');
    await type('Description','Clean the container before planting.');
    const lesson=join(process.env.TEMP,'lesson.txt');
    const contents='Wash with soap. Rinse thoroughly.';
    await writeFile(lesson,contents);
    await chooseLocalImage(lesson,'Upload text file','Publish resource');
    await delay(700);
    await button('Publish resource');await snap('01-resource','Edit resource');
    const educator={classId,role:'educator'};
    const first=(await action(owner,'learningList',{...educator,kind:'resources',after:null})).rows[0];
    assert.equal((await action(owner,'readResource',{...educator,id:first.id,revision:first.revision})).content,contents);
    console.log('PASS educator uploaded and published an exact UTF-8 class text file');
    stage='attendance';
    await go(teaching+'attendance');await button('New session');await type('Title','Garden workshop');
    await button('Start session');await button('View roster');await button('Mark present');
    await snap('02-attendance','Sam Lee · present');
    console.log('PASS educator marked attendance from the class roster');
    stage='quiz creation';
    await go(teaching+'quizzes');await button('New quiz');
    await type('Quiz title','Tin check');await type('Instructions','Choose one answer.');
    await type('Question 1','What comes first?');await type('Option 1','Wash');await type('Option 2','Plant');
    await press('Answer 1');await button('Save quiz draft');await press('Tin check');
    await button('Publish quiz');await button('Confirm');await snap('03-quiz','Close quiz');
    console.log('PASS educator created and published a scored quiz');
    stage='explicit class open';
    await signInAt(student,student.password,dashboard,true);await resize(390,1080);
    await press('Garden studio');await see('You are enrolled as a student.');await delay(1300);
    await press('Refresh class');await see('You are enrolled as a student.');
    stage='download';
    await button('Resources');await absent('New resource');await button('Download');
    await snap('04-download','Download complete');
    await go(learning+'attendance');await see('My attendance · present');await absent('View roster');
    console.log('PASS student received file, saw their own attendance and no educator controls');
    stage='discussion';
    await go(learning+'discussion');await button('New discussion');await type('Title','Watering');
    await type('Message','How often should I water the plant?');await button('Post discussion');
    await button('Open discussion');await type('Reply','The soil is still wet.');await button('Post reply');
    await snap('05-thread','The soil is still wet.');
    console.log('PASS student started one thread and replied');
    stage='quiz start';
    const quizzes=learning+'quizzes';
    await go(quizzes);await press('Tin check');await absent('Edit questions');
    await button('Start quiz');await press('Wash');await button('Save answers');
    await snap('06-saved','Saved attempt');
    stage='resumed quiz';
    await signInAt(student,student.password,quizzes,true);await resize(390,1080);
    await press('Tin check');await see('Saved attempt');await absent('Answer every question');
    await button('Submit quiz');await button('Confirm');await snap('07-score','Score · 1 / 1');
    console.log('PASS saved answers persisted across Chrome sessions, one confirmed result');
    stage='personal summary';
    await go(learning+'progress');await snap('08-progress','Quizzes completed · 1 of 1');
    const result=await action(student,'personalProgress',{classId,role:'student'});
    assert.deepEqual(result.counts,{class_view:1,attendance_recorded:1,resource_download:1,
      assignment_submitted:1,forum_created:1,quiz_attempted:1,quiz_completed:1});
    assert.equal(result.login,2);
    console.log('PASS two verified logins and all seven class counters at one, no duplicate from refresh or reply');
    stage='educator results';
    await signInAt(owner,owner.password,teaching+'quizzes',true);await resize(1080,950);
    await press('Tin check');await see('Sam Lee');await snap('09-review','Score · 1 / 1');
    console.log('PASS authorized educator read persisted result');
    stage='revoked educator';
    await claims(owner,false);
    await press('Refresh activities');
    await see('Record unavailable');await absent('Sam Lee');await absent('Score · 1 / 1');
    await snap('10-revoked','Record unavailable');
    console.log('PASS revoked educator lost the result on refresh');
    assert.equal(blocked.size,0);assert.equal(errors.length,0);
    console.log('PASS isolated Chrome',JSON.stringify(observations));
  }catch(error){
    console.log('Journey stopped at',stage);
    if(await exists('Garden studio')||await exists('My progress'))await screenshot('diagnostic.png');
    throw error;
  }finally{await close();}
}
