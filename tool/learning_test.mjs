import { test, after } from 'node:test';
import assert from 'node:assert/strict';
import { createHash, randomUUID } from 'node:crypto';
import { db, close, base } from './publication_fixtures.mjs';
import { command, send, create, fixture, join, claims, manage } from './education_fixtures.mjs';
import { setup } from './assignment_fixtures.mjs';
after(close);
const features = ['b701', 'b702', 'b703'].includes(process.env.B501_SUITE)
  ? (await import('./feature_probe.mjs')).probe : null;
const status=async (code,...args)=>assert.equal((await command(...args)).status,code,args[1]);
const scoped=async()=>{
  const g=await setup(),classId=g.classId;
  return {...g,staff:{classId,role:'educator'},kid:{classId,role:'student'},
    room:db.doc('classes/'+classId)};
};
const direct=async (who,path)=>{
  for (const method of ['GET','PATCH','DELETE']) {
    const r=await fetch(base+'/'+path,{method,headers:{Authorization:'Bearer '+who.token,
      'Content-Type':'application/json'},body:method==='PATCH'?'{"fields":{}}':undefined});
    assert.equal(r.status,403);
  }
};
const list=(who,scope,kind,after=null)=>send(who,'learningList',{...scope,kind,after});
const events=async g=>(await db.collection('activity_logs').where('classId','==',g.classId).get()).docs;
const sheet={title:'Tin guide',description:'A short lesson',content:'Reuse a clean tin. ♻'};
const file=async g=>(await send(g.owner,'addResource',{...g.staff,...sheet,requestId:randomUUID()})).id;
const proof=(challenge,content)=>createHash('sha256').update(challenge+'\n'+content).digest('hex');
async function receive(g,id) {
  const requestId=randomUUID();
  const {challenge,content}=await send(g.student,'downloadResource',{...g.kid,id,revision:1,requestId});
  assert.equal(content,sheet.content);
  return {...g.kid,requestId,proof:proof(challenge,content)};
}
test('resource publishing, owner edits, byte bounds and removal are isolated and revision checked',async()=>{
  const g=await scoped(),{owner,student,kid,staff,room}=g;
  const add={...staff,...sheet,requestId:randomUUID()};
  await status(403,student,'addResource',{...add,...kid});
  await status(400,owner,'addResource',{...add,content:'界'.repeat(23000)});
  const {id}=await send(owner,'addResource',add);
  assert.equal((await send(owner,'addResource',add)).id,id);
  const target={...kid,id,revision:1};
  assert.equal((await list(student,kid,'resources')).rows[0].bytes,Buffer.byteLength(sheet.content));
  assert.equal((await send(student,'readResource',target)).content,sheet.content);
  await status(403,owner,'readResource',{...target,role:'educator',classId:await create(owner,'Other')});
  await direct(student,room.path+'/resources/'+id+'/files/lesson');
  const ack=await receive(g,id);
  await send(owner,'editResource',{...target,...staff,...sheet,title:'Updated'});
  await status(409,student,'confirmObservation',ack);
  await status(409,owner,'removeResource',{...target,...staff});
  await send(owner,'removeResource',{...target,...staff,revision:2});
  assert.equal((await list(student,kid,'resources')).rows.length,0);
  await status(403,student,'readResource',{...target,revision:3});
  assert.equal((await events(g)).length,0);
});
test('preview, abandoned and invalid transfers count nothing, concurrent confirmations count once',async()=>{
  const g=await scoped(),id=await file(g),ack=await receive(g,id);
  await receive(g,id);
  await status(403,g.student,'confirmObservation',{...ack,proof:'wrong'});
  await status(403,g.student,'confirmObservation',{...ack,requestId:randomUUID()});
  assert.equal((await events(g)).length,0);
  await Promise.all([1,2].map(()=>send(g.student,'confirmObservation',ack)));
  const rows=await events(g);
  assert.equal(rows.length,1);
  assert.equal(rows[0].get('eventType'),'resource_download');
});
test('educator attendance uses own class roster, independent personal results, corrections and closure',async()=>{
  const g=await scoped(),{owner,student,staff,kid,classId,group,room}=g;
  const peer=await fixture('Other learner');
  const memberId=(await manage(owner,classId)).rows[0].id;
  await join(peer,group);
  const {id}=await send(owner,'openAttendance',{...staff,title:'Workshop',requestId:randomUUID()});
  const mark={...staff,id,revision:1,memberId,recordRevision:0,mark:'present'};
  await status(403,student,'markAttendance',{...mark,...kid});
  await status(403,student,'attendanceRoster',{...kid,id,after:null});
  await status(403,owner,'markAttendance',{...mark,classId:await create(owner,'Outside')});
  const race=await Promise.all([mark,{...mark,mark:'absent'}].map(m=>command(owner,'markAttendance',m)));
  assert.deepEqual(race.map(x=>x.status).sort(),[200,409]);
  await send(owner,'markAttendance',{...mark,recordRevision:1,mark:'excused'});
  await status(409,owner,'markAttendance',mark);
  assert.equal((await list(peer,kid,'attendance')).rows[0].mark,null);
  assert.equal((await list(student,kid,'attendance')).rows[0].mark,'excused');
  await direct(student,room.path+'/attendance_sessions/'+id+'/records/'+student.uid);
  await send(owner,'closeAttendance',{...staff,id,revision:1});
  await status(409,owner,'markAttendance',{...mark,revision:2,recordRevision:2});
  const rows=await events(g);
  assert.deepEqual(rows.map(d=>[d.get('eventType'),d.get('subjectUid')]),[['attendance_recorded',student.uid]]);
});
test('discussion creation, replies, owner withdrawal, staff moderation and archive preserve isolation',async()=>{
  const g=await scoped(),{owner,student,staff,kid,group,classId}=g;
  const peer=await fixture('Peer');
  await join(peer,group);
  const add={...kid,title:'Water',body:'How often?',requestId:randomUUID()};
  const {id}=await send(student,'addThread',add);
  assert.equal((await send(student,'addThread',add)).id,id);
  await status(409,student,'addThread',{...add,body:'Changed'});
  const thread={...kid,id,revision:1};
  const reply={...thread,body:'Weekly',requestId:randomUUID()};
  const {id:replyId}=await send(peer,'addReply',reply);
  await status(403,student,'hideReply',{...thread,replyId});
  await status(403,peer,'hideThread',thread);
  await send(peer,'hideReply',{...thread,replyId});
  const detail=await send(student,'threadDetail',{...kid,id,after:null});
  assert.equal(detail.rows[0].body,'Reply removed');
  await status(403,student,'lockThread',thread);
  await send(owner,'lockThread',{...thread,...staff});
  await status(409,peer,'addReply',{...reply,revision:2,requestId:randomUUID()});
  await send(owner,'hideThread',{...staff,id,revision:2});
  await status(403,peer,'threadDetail',{...kid,id,after:null});
  assert.equal((await list(student,kid,'discussion')).rows[0].title,'Discussion removed');
  await send(owner,'archive',{classId,revision:1});
  await status(409,student,'addThread',{...add,requestId:randomUUID()});
  assert.deepEqual((await events(g)).map(d=>d.get('eventType')),['forum_created']);
});
test('revocation denies staff writes, subsequent reads and pending download confirmations',async()=>{
  const g=await scoped(),id=await file(g),ack=await receive(g,id);
  await claims(g.owner,false);
  await status(403,g.owner,'removeResource',{...g.staff,id,revision:1});
  await claims(g.owner,true);
  const memberId=(await manage(g.owner,g.classId)).rows[0].id;
  await send(g.owner,'remove',{classId:g.classId,memberId});
  await status(403,g.student,'confirmObservation',ack);
  for(const kind of ['resources','attendance','discussion'])
    await status(403,g.student,'learningList',{...g.kid,kind,after:null});
  assert.equal((await events(g)).length,0);
});
const quiz={title:'Reuse check',instructions:'Choose one option per question.',questions:[
 {prompt:'First step?',options:['Wash','Plant'],correct:0,points:3},
 {prompt:'Water drains through?',options:['Paint','Holes'],correct:1,points:2}]};
async function published(g){
 const {id}=await send(g.owner,'createQuiz',{...g.staff,...quiz,requestId:randomUUID()});
 await send(g.owner,'publishQuiz',{...g.staff,id,revision:1});
 return {...g.kid,id,revision:2};
}
test('quiz drafts and answer keys stay private, invalid keys, foreign edits and stale publication fail',async()=>{
 const g=await scoped(),{owner,staff,kid,student,room}=g;
 const add={...staff,...quiz,requestId:randomUUID()};
 await status(403,student,'createQuiz',{...add,...kid});
 for(const changes of [{correct:2},{points:0},{points:1.5},{options:['A','A']},{prompt:''}])
   await status(400,owner,'createQuiz',{...add,questions:[{...quiz.questions[0],...changes}]});
 const {id}=await send(owner,'createQuiz',add);
 const read={...kid,id,after:null};
 assert.equal((await list(student,kid,'quizzes')).rows.length,0);
 await status(403,student,'quizDetail',read);
 await direct(student,room.path+'/quizzes/'+id+'/answer_keys/0');
 const edit={...staff,id,revision:1};
 await status(403,owner,'editQuiz',{...edit,...quiz,classId:await create(owner,'Foreign')});
 await send(owner,'editQuiz',{...edit,...quiz,questions:[quiz.questions[0]]});
 assert.equal((await room.collection('quizzes').doc(id).collection('answer_keys').get()).size,1);
 await status(409,owner,'publishQuiz',edit);
 await send(owner,'publishQuiz',{...edit,revision:2});
 assert.deepEqual((await send(student,'quizDetail',read)).questions,[]);
 await status(409,owner,'editQuiz',{...edit,...quiz,revision:3});
});
test('one resumable attempt, server scoring, concurrent finish and private results persist',async()=>{
 const g=await scoped(),q=await published(g),{student,owner,staff,room,group}=g;
 const peer=await fixture('Other participant');await join(peer,group);
 const read={...g.kid,id:q.id,after:null};
 const attempt={...q,attemptRevision:1,answers:[0,null]};
 await status(409,student,'finishQuiz',attempt);
 await status(403,owner,'startQuiz',{...q,...staff});
 await Promise.all([1,2].map(()=>send(student,'startQuiz',q)));
 await status(400,student,'finishQuiz',attempt);
 await status(400,student,'finishQuiz',{...attempt,answers:[1,5]});
 await status(400,student,'finishQuiz',{...attempt,answers:[1,1],score:5});
 await send(student,'saveQuiz',attempt);
 await status(409,student,'saveQuiz',attempt);
 const resume=await send(student,'quizDetail',read);
 assert.deepEqual(resume.attempt.answers,[0,null]);
 assert.equal(resume.questions.length,2);
 assert.ok(!JSON.stringify(resume).includes('correct'));
 const finish={...q,attemptRevision:2,answers:[0,0]};
 const race=await Promise.all([1,2].map(()=>command(student,'finishQuiz',finish)));
 assert.deepEqual(race.map(r=>r.status).sort(),[200,409]);
 await status(409,student,'startQuiz',q);
 const result=await send(student,'quizDetail',read);
 assert.equal(result.attempt.score,3);assert.equal(result.maximum,5);
 assert.equal(result.questions.length,0);assert.ok(result.attempt.completedAt);
 assert.equal((await send(peer,'quizDetail',read)).attempt,null);
 const review=await send(owner,'quizDetail',{...read,...staff});
 assert.equal(review.rows.length,1);assert.equal(review.rows[0].score,3);
 assert.equal(review.questions[1].correct,1);
 await direct(peer,room.path+'/quizzes/'+q.id+'/attempts/'+student.uid);
 assert.deepEqual((await events(g)).map(d=>d.get('eventType')).sort(),['quiz_attempted','quiz_completed']);
});
test('revocation, closure and archive fence unfinished attempts without inventing completion',async()=>{
 const g=await scoped(),q=await published(g);
 const peer=await fixture('Peer');
 const memberId=(await manage(g.owner,g.classId)).rows[0].id;
 await join(peer,g.group);
 for(const person of [peer,g.student])await send(person,'startQuiz',q);
 const finish={...q,attemptRevision:1,answers:[0,1]};
 await send(g.owner,'remove',{classId:g.classId,memberId});
 await status(403,g.student,'finishQuiz',finish);
 await status(403,g.student,'quizDetail',{...g.kid,id:q.id,after:null});
 await send(g.owner,'closeQuiz',{...q,...g.staff});
 await status(409,peer,'finishQuiz',{...finish,revision:3});
 const history=await send(peer,'quizDetail',{...g.kid,id:q.id,after:null});
 assert.equal(history.attempt.score,null);assert.equal(history.questions.length,0);
 await send(g.owner,'archive',{classId:g.classId,revision:1});
 await status(409,peer,'startQuiz',q);
 assert.ok((await events(g)).every(d=>d.get('eventType')==='quiz_attempted'));
});
const view=async g=>{
 const requestId=randomUUID();
 const info={...g.kid,revision:1,requestId};
 const {challenge}=await send(g.student,'viewClass',info);
 return {...g.kid,requestId,proof:proof(challenge,g.classId)};
};
test('eight v1 dimensions bind to authorized occurrences, persisted reads and retries are idempotent',async()=>{
 const {submitted}=await import('./assessment_fixtures.mjs');
 const g=await submitted(),{student,owner,classId}=g;
 g.staff={classId,role:'educator'};g.kid={classId,role:'student'};
 const {kid,staff}=g;
 const empty=await send(student,'personalProgress',kid);
 assert.equal(empty.login,null);assert.equal(empty.counts.class_view,0);
 assert.equal(empty.counts.assignment_submitted,1);
 await send(student,'recordLogin',{});
 await send(student,'recordLogin',{});
 await send(student,'detail',kid);
 await view(g);
 const ack=await view(g);
 const resource=await receive(g,await file(g));
 for(const confirmation of [ack,resource,ack,resource])await send(student,'confirmObservation',confirmation);
 const {id}=await send(owner,'openAttendance',{...staff,title:'Workshop',requestId:randomUUID()});
 await send(owner,'markAttendance',{...staff,id,revision:1,memberId:g.teach.target,recordRevision:0,mark:'present'});
 await send(student,'addThread',{...kid,title:'Ideas',body:'Reuse bottles',requestId:randomUUID()});
 const q=await published(g);
 await send(student,'startQuiz',q);
 await send(student,'finishQuiz',{...q,attemptRevision:1,answers:[0,1]});
 const result=await send(student,'personalProgress',kid);
 assert.equal(result.login,1);
 assert.deepEqual(result.counts,{class_view:1,assignment_submitted:1,resource_download:1,
   attendance_recorded:1,forum_created:1,quiz_attempted:1,quiz_completed:1});
 assert.deepEqual(await send(student,'personalProgress',kid),result);
 if (features) {
   const report=await features(student.token,classId);
   assert.deepEqual(report.room.counts,result.counts);
   assert.equal(report.room.candidate_status,'incompatible_data');
   assert.equal(report.account.candidate_status,'incompatible_data');
   assert.deepEqual(report.account.counts,{login:1});
   assert.equal(report.account.coverage.login,'observed_only');
   assert.ok(Object.values(report.room.coverage).every(value=>value==='covered'));
   console.log('P7-01 verified eight persisted dimensions with independent account coverage');
 }
 const logs=await db.collection('activity_logs').where('subjectUid','==',student.uid).get();
 assert.equal(logs.size,8);
 const {valid}=await import('../functions/learning_events.js');
 for(const doc of logs.docs){
   const e=doc.data();
   assert.ok(valid(e,doc.id));assert.equal(e.classId,e.eventType==='login'?undefined:classId);
   assert.match(e.sourceRef,/^[a-f0-9]{64}$/);
   assert.equal(doc.id,createHash('sha256').update(JSON.stringify([1,student.uid,e.classId??null,e.eventType,e.sourceRef])).digest('hex'));
   for(const bad of [{body:'unexpected'},{eventVersion:2},{schemaVersion:0},{sourceRef:null},
      {occurredAt:e.createdAt.toMillis()},{subjectUid:owner.uid},{eventType:'reply'},{classId:'other'}])
     assert.equal(valid({...e,...bad},doc.id),false);
   assert.equal(valid(e,'another'),false);
 }
 await direct(student,logs.docs[0].ref.path);
 await direct(owner,logs.docs[0].ref.path);
});
test('no raw ingestion or foreign summaries, missing coverage, malformed and overflow are unavailable',async()=>{
 const g=await scoped(),{student,owner,kid,staff,group,room}=g;
 const other=await fixture('Learner two');await join(other,group);
 await status(403,owner,'personalProgress',staff);
 await status(400,student,'personalProgress',{...kid,subjectUid:other.uid});
 await status(400,student,'recordLogin',{classId:g.classId});
 await status(400,student,'ingestEvent',{...kid,eventType:'login'});
 await status(400,student,'viewClass',{...kid,requestId:randomUUID(),revision:1,receivedAt:123});
 const foreign=await create(owner,'Cross class');
 await status(403,student,'personalProgress',{...kid,classId:foreign});
 if (features) {
   await assert.rejects(features(student.token,foreign),/denied/);
   await assert.rejects(features(owner.token,g.classId),/denied/);
   assert.equal((await features(other.token,g.classId)).account.counts.login,null);
 }
 const ack=await view(g);
 await status(403,other,'confirmObservation',ack);
 await send(student,'confirmObservation',ack);
 assert.equal((await send(other,'personalProgress',kid)).counts.class_view,0);
 const ref=(await events(g))[0].ref;
 const saved=(await ref.get()).data();
 await ref.update({unexpected:true});
 assert.equal((await send(student,'personalProgress',kid)).counts.class_view,null);
 if (features) assert.equal((await features(student.token,g.classId)).room.coverage.class_view,'invalid_source');
 await ref.set(saved);
 const batch=db.batch();
 for(let i=0;i<200;i++){
   const sourceRef=createHash('sha256').update('limit-test-'+i).digest('hex');
   const idempotencyKey=createHash('sha256').update(JSON.stringify([1,student.uid,g.classId,'class_view',sourceRef])).digest('hex');
   batch.create(db.doc('activity_logs/'+idempotencyKey),{...saved,sourceRef,idempotencyKey});
 }
 await batch.commit();
 assert.equal((await send(student,'personalProgress',kid)).counts.class_view,null);
 await room.collection('members').doc(other.uid).update({eventCoverageV1:null});
 assert.equal((await send(other,'personalProgress',kid)).counts.quiz_attempted,null);
 if (features) {
   const over=(await features(student.token,g.classId)).room;
   assert.equal(over.coverage.class_view,'overflow');
   assert.equal(over.candidate_status,'insufficient_data');
   assert.equal((await features(other.token,g.classId)).room.coverage.quiz_attempted,'uncovered_window');
 }
 const memberId=(await manage(owner,g.classId)).rows.find(r=>r.name==='Learner two').id;
 await send(owner,'remove',{classId:g.classId,memberId});
 await status(403,other,'personalProgress',kid);
 if (features) {
   await assert.rejects(features(other.token,g.classId),/denied/);
   await db.doc('education_access/'+student.uid).update({active:false});
   await assert.rejects(features(student.token,g.classId),/denied/);
   console.log('P7-01 denied foreign class, educator, removed member and inactive grant, verified missing, malformed and overflow');
 }
});
test('expired observations, stale class revisions and archived classes cannot generate views',async()=>{
 const g=await scoped();
 const ack=await view(g);
 const id=createHash('sha256').update(g.student.uid+':'+ack.requestId).digest('hex');
 await db.doc('learning_observations/'+id).update({expires:new Date(0)});
 await status(409,g.student,'confirmObservation',ack);
 await status(409,g.student,'viewClass',{...g.kid,revision:2,requestId:randomUUID()});
 const pending=await view(g);
 await send(g.owner,'archive',{classId:g.classId,revision:1});
 await status(403,g.student,'confirmObservation',pending);
 assert.equal((await events(g)).length,0);
});
test('bounded pages, separate class counters and archive preserve authorized history only',async()=>{
 const g=await scoped(),{student,kid,staff,owner}=g;
 await status(401,null,'learningList',{...kid,kind:'resources',after:null});
 await status(400,student,'learningList',{...kid,kind:'answer_keys',after:null});
 for(let i=0;i<13;i++)await file(g);
 const page1=await list(student,kid,'resources'),page2=await list(student,kid,'resources',page1.next);
 assert.equal(page1.rows.length,12);assert.equal(page2.rows.length,1);assert.equal(page2.next,null);
 assert.equal(new Set([...page1.rows,...page2.rows].map(r=>r.id)).size,13);
 const {code}=await import('./education_fixtures.mjs');
 const second=await create(owner,'Second studio');
 await join(student,await code(owner,second));
 const ack=await receive(g,page1.rows[0].id);
 await status(403,student,'confirmObservation',{...ack,classId:second});
 await send(student,'confirmObservation',ack);
 const other={...kid,classId:second};
 assert.equal((await send(student,'personalProgress',other)).counts.resource_download,0);
 await status(403,student,'readResource',{...other,id:page1.rows[0].id,revision:1});
 await send(owner,'archive',{classId:staff.classId,revision:1});
 assert.equal((await send(student,'personalProgress',kid)).counts.resource_download,1);
 await status(409,student,'downloadResource',{...kid,id:page1.rows[0].id,revision:1,requestId:randomUUID()});
 await status(409,owner,'openAttendance',{...staff,title:'Closed',requestId:randomUUID()});
});
