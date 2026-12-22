import assert from 'node:assert/strict';
import { close,db } from './publication_fixtures.mjs';
import { create, fixture, join, manage, send as action, code } from './education_fixtures.mjs';
import { setup,project,item,learner } from './assignment_fixtures.mjs';

export async function verifyAssignments({send,origin,route,enableSemantics,see,enterSignIn,tap,delay,
  appRoute,signInAt,screenshot,observations,blocked,errors,evaluate,elementScript}) {
  assert.equal(process.env.B501_SUITE,'b602chrome');
  const resize=async(width,height)=>{
    await send('Emulation.setDeviceMetricsOverride',{width,height,deviceScaleFactor:1,mobile:false});
    await delay(500);
  };
  const absent=async label=>assert.equal(await evaluate(elementScript(label,'return true;',null,true)),null,label);
  const press=async(label,button=false)=>{
    await see(label);
    const pos=()=>evaluate(elementScript(label,'return node.getBoundingClientRect().y;',button?'button':null,!button));
    for(let i=0;i<6;i++){
      const y=await pos(),height=await evaluate('innerHeight');
      if(y>60&&y<height-65)break;
      await send('Input.dispatchMouseEvent',{type:'mouseWheel',x:190,y:360,deltaX:0,deltaY:y>height-65?320:-300});
      await delay(430);
    }
    await tap(label,button?'button':undefined,!button);
    await delay(600);
  };
  const button=label=>press(label,true);
  const snap=async name=>{await delay(650);await screenshot(name+'.png');};
  const type=async(label,text)=>{
    await press(label);
    await send('Input.insertText',{text});
    await delay(250);
  };
  let stage='setup';
  try{
    const {owner,student,classId}=await setup();
    const other=await fixture('Ravi',true);
    await join(student,await code(other,await create(other,'Other workshop')));
    const source=await project(student);
    const room='/education/educator/classes/'+classId;
    await resize(1100,1060);
    await send('Page.navigate',{url:origin+'/#'+room});
    await route('/auth/login');await enableSemantics();await see('Welcome back');
    await enterSignIn(owner.email,owner.password);await button('Login');await route(room);
    stage='create assignment';
    await button('Assignments');await see('No assignments yet');await button('Create assignment');
    await see('New assignment');
    await type('Title','Tin planter');
    await type('Instructions','Turn a tin into a planter.');
    await type('Objectives','Reuse a metal container');
    await type('Rubric criteria','Stable base');
    await type('Submission requirements','Describe the process.');
    await snap('01-brief');
    await button('Save draft');await see('Publish assignment');
    const {rows}=await action(owner,'assignments',{classId,role:'educator',after:null});
    assert.equal(rows.length,1);
    assert.equal(rows[0].status,'draft');
    const key=learner(classId,rows[0].id);
    const staffPath=room+'/assignments/'+key.assignmentId;
    const path=staffPath.replace('educator','student');
    await route(staffPath);
    stage='publish';
    await button('Publish assignment');await button('Confirm publish');
    await see('No submissions yet');await see('Close assignment');await snap('02-published');
    console.log('PASS educator created a private brief, published it and saw an empty submission list');
    stage='student link';
    await signInAt(student,student.password,path,true);await resize(390,844);
    await see('Herb pot');await absent('Close assignment');await absent('Edit draft');
    await snap('03-student');
    await press('Herb pot');await button('Confirm link');await see('Preview submission');
    stage='preview';
    await button('Preview submission');await see('Prepare tin');await see('Submit snapshot');
    await resize(430,1200);await snap('04-preview');
    await button('Submit snapshot');await button('Confirm submission');
    await see('View version 1');await absent('Preview submission');await snap('05-receipt');
    await button('Open private project');await see('Linked to an assignment');await absent('Publish project');
    console.log('PASS student linked a private project, confirmed preview and opened the protected project');
    stage='educator fresh session';
    await source.update({revision:2,title:'Changed after submission'});
    await signInAt(owner,owner.password,staffPath,true);await resize(1100,1120);
    await see('Sam Lee');await press('Sam Lee');await press('View version 1');
    await see('Saved version 1');await see('Herb pot');await absent('Changed after submission');
    await snap('06-history');
    console.log('PASS fresh educator session sees original evidence after working project change');
    stage='revoke';
    await signInAt(student,student.password,path,true);await see('Changed after submission');
    await press('View version 1');await see('Saved version 1');await see('Herb pot');
    const memberId=(await manage(owner,classId)).rows[0].id;
    await action(owner,'remove',{classId,memberId});
    await see('Record unavailable');await absent('Herb pot');await absent('Tin planter');await snap('07-removed');
    const head=item(key).collection('submissions').doc(student.uid);
    assert.equal((await head.collection('versions').get()).size,1);
    assert.equal((await db.collection('activity_logs').where('classId','==',classId).get()).size,1);
    assert.equal(blocked.size,0);assert.equal(errors.length,0);assert.equal(observations.storage,0);
    console.log('PASS live revocation cleared history while another class remained, one immutable version and one synthetic event');
    console.log('PASS loopback Chrome',JSON.stringify(observations));
  }catch(err){
    console.log('Journey stopped at',stage);
    if(await evaluate(elementScript('Teaching','return true;',null,true)) ||
       await evaluate(elementScript('Learning','return true;',null,true))) await snap('diagnostic');
    throw err;
  }finally{await close();}
}
