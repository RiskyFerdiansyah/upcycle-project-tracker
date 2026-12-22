import { after, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { db, close, base, call } from './publication_fixtures.mjs';
import { fixture, create, command, send, join, manage, grant } from './education_fixtures.mjs';
import { brief, learner, teacher, setup, project, publish, linkData, item } from './assignment_fixtures.mjs';
after(close);
const status = async (expected, ...args) => assert.equal((await command(...args)).status, expected);
const rest = (who, path, method = 'GET') => fetch(base + '/' + path, {
  method, headers: {Authorization:'Bearer ' + who.token,'Content-Type':'application/json'},
  body: method === 'PATCH' ? JSON.stringify({fields:{}}) : undefined,
}).then(r => r.status);

test('educator-only validated brief, private draft, idempotent create and one concurrent edit', async () => {
  const { owner, student, classId } = await setup();
  const data = { classId, requestId: randomUUID(), brief: brief() };
  await status(403, student, 'createAssignment', data);
  for (const bad of [{type:'quiz'}, {title:' '}, {instructions:''}, {deadline: Date.now()-10},
    {objectives:[]}, {rubric:['x','x']}, {rubric:[{grade:1}]}, {rubric:Array(9).fill('a')},
    {submissionRequirements:{instructions:'', grade:true}}, {creatorUid:student.uid}]) {
    await status(400, owner, 'createAssignment', { ...data, brief:{ ...data.brief, ...bad } });
  }
  const {id} = await send(owner,'createAssignment',data);
  assert.equal((await send(owner,'createAssignment',data)).id,id);
  await status(403,student,'assignment',learner(classId,id));
  assert.equal((await send(student,'assignments',{classId, role:'student', after:null})).rows.length,0);
  const edit = {classId,assignmentId:id,revision:1,brief:brief('open')};
  const results = await Promise.all([command(owner,'editAssignment',edit),command(owner,'editAssignment',edit)]);
  assert.deepEqual(results.map(r=>r.status).sort(),[200,409]);
  await status(409,owner,'publishAssignment',{classId,assignmentId:id,revision:1});
  await send(owner,'publishAssignment',{classId,assignmentId:id,revision:2});
  await status(400,owner,'editAssignment',{...edit,revision:3});
  assert.equal((await send(student,'assignment',learner(classId,id))).type,'open');
});

test('all variants enforce project origin, owner, class, revision, exclusivity and publication barriers', async () => {
  const {owner,student,classId,group}=await setup();
  const peer=await fixture('Peer',true);
  await join(peer,group);
  const other=await create(peer);
  for(const type of ['original','remake','open']) {
    const key=await publish(owner,classId,type);
    const p=await project(student,type==='original'?'original':'remake',true);
    const link=linkData(key,p);
    await status(403,peer,'linkProject',link);
    await status(403,peer,'assignment',teacher(classId,key.assignmentId));
    await status(403,peer,'assignment',teacher(other,key.assignmentId));
    await status(403,student,'closeAssignment',{classId,assignmentId:key.assignmentId,revision:2});
    if(type!=='open') await status(403,student,'linkProject',linkData(key,
      await project(student,type==='original'?'remake':'original')));
    await status(409,student,'linkProject',{...link,projectRevision:2});
    assert.ok((await send(student,'candidates',{...key,cursor:null})).rows.some(x=>x.id===p.id));
    await send(student,'linkProject',link);
    await send(student,'linkProject',link);
    assert.equal((await send(student,'assignment',key)).work.id,p.id);
    assert.equal((await send(peer,'assignment',key)).work,null);
    assert.equal((await send(owner,'assignment',teacher(classId,key.assignmentId))).work,undefined);
    assert.equal(await rest(student,p.path,'DELETE'),403);
    assert.equal(await rest(student,'education_projects/'+p.id,'DELETE'),403);
    await db.doc('publication_fixtures/'+p.id).set({syntheticOwner:student.uid});
    assert.equal((await call(student.token,{operation:'status',projectId:p.id,revision:1})).status,403);
    const extra=await publish(owner,classId,'open');
    await status(409,student,'linkProject',linkData(extra,p));
    await send(owner,'closeAssignment',{classId,assignmentId:key.assignmentId,revision:2});
    await status(409,peer,'linkProject',linkData(key,await project(peer,'original')));
    assert.equal((await send(student,'assignment',key)).open,false);
  }
});

test('paging, deadline, published project exclusion, removal and archived class freeze', async () => {
  const {owner,student,classId}=await setup();
  const key=await publish(owner,classId,'open');
  const p=await project(student);
  await db.doc('publication_links/'+p.id).create({uid:student.uid,status:'archived'});
  await status(403,student,'linkProject',linkData(key,p));
  for(let i=0;i<12;i++) await publish(owner,classId,'original');
  const first=await send(student,'assignments',{role:'student',classId,after:null});
  const second=await send(student,'assignments',{role:'student',classId,after:first.next});
  assert.equal(first.rows.length,12);
  assert.equal(second.rows.length,1);
  assert.equal(new Set([...first.rows,...second.rows].map(r=>r.id)).size,13);
  await item(key).update({deadline:new Date(1)});
  await status(400,student,'linkProject',linkData(key,await project(student)));
  const memberId=(await manage(owner,classId)).rows[0].id;
  await send(owner,'remove',{classId,memberId});
  await status(403,student,'assignments',{role:'student',classId,after:null});
  await status(403,student,'assignment',key);
  await send(owner,'archive',{classId,revision:1});
  await status(400,owner,'createAssignment',{classId,requestId:randomUUID(),brief:brief()});
  assert.equal((await send(owner,'assignment',teacher(classId,key.assignmentId))).archived,true);
});

import { createHash } from 'node:crypto';
const hash = s => createHash('sha256').update(s).digest('hex');
const init = async (type='original') => {
  const group = await setup();
  const key = await publish(group.owner,group.classId,type);
  const p = await project(group.student,type);
  await send(group.student,'linkProject',linkData(key,p));
  const head = item(key).collection('submissions').doc(group.student.uid);
  return {...group,key,p,head,attempt:{...key,revision:2,projectRevision:1,expectedVersion:0}};
};
const prepare = async (who,attempt) => {
  const {digest}=await send(who,'previewSubmission',attempt);
  return {...attempt,digest};
};

test('preview binds exact revisions, parallel confirmation converges, immutable history and synthetic event keys', async()=>{
  const {owner,student,key,p,head,attempt,classId}=await init('remake');
  await status(409,student,'previewSubmission',{...attempt,projectRevision:3});
  await status(409,student,'previewSubmission',{...attempt,revision:1});
  const preview=await send(student,'previewSubmission',attempt);
  assert.equal(preview.evidence.source.creatorName,'Source author');
  assert.equal(preview.evidence.steps.length,1);
  assert.equal(preview.evidence.ownerUid,undefined);
  const submit={...attempt,digest:preview.digest};
  await status(409,student,'submit',{...submit,digest:'0'.repeat(64)});
  await status(400,student,'submit',{...submit,grade:100});
  const versions=head.collection('versions');
  assert.equal((await versions.get()).size,0);
  const saved=await Promise.all([send(student,'submit',submit),send(student,'submit',submit)]);
  assert.deepEqual(saved[0],saved[1]);
  assert.equal((await versions.get()).size,1);
  assert.equal((await head.get()).get('status'),'submitted');
  await p.update({title:'Revised pot',revision:2});
  const next={...attempt,expectedVersion:1,projectRevision:2};
  await status(400,student,'previewSubmission',next);
  await status(403,student,'submissions',{...key,after:null});
  const target=(await send(owner,'submissions',{...teacher(classId,key.assignmentId),after:null})).rows[0].id;
  await send(owner,'requestRevision',{...teacher(classId,key.assignmentId),target,version:1,
    projectRevision:1,revision:2,feedback:'Please improve the base.'});
  await status(400,student,'previewSubmission',{...next,projectRevision:1});
  await send(student,'submit',await prepare(student,next));
  const asOwner=teacher(classId,key.assignmentId);
  const queue=await send(owner,'submissions',{...asOwner,after:null});
  assert.equal(queue.rows.length,1);
  assert.equal(queue.rows[0].latestVersion,2);
  for(const [who,query,target] of [[owner,asOwner,queue.rows[0].id],[student,key,null]]) {
    const list=await send(who,'history',{...query,target,before:null});
    assert.deepEqual(list.rows.map(r=>r.version),[2,1]);
    const read=async version=>(await send(who,'snapshot',{...query,target,version})).evidence;
    assert.deepEqual(await read(1),preview.evidence);
    assert.equal((await read(2)).title,'Revised pot');
  }
  const events=await db.collection('activity_logs').where('classId','==',classId).get();
  assert.equal(events.size,2);
  for(const d of events.docs){
    const e=d.data();
    assert.deepEqual(Object.keys(e).sort(),['classId','createdAt','eventType','eventVersion','idempotencyKey','occurredAt','receivedAt','schemaVersion','sourceRef','subjectUid']);
    assert.deepEqual([e.eventVersion,e.schemaVersion,e.subjectUid,e.eventType],[1,1,student.uid,'assignment_submitted']);
    assert.ok(['1','2'].some(v=>hash(versions.doc(v).path)===e.sourceRef));
    assert.equal(d.id,hash(JSON.stringify([1,student.uid,classId,e.eventType,e.sourceRef])));
    assert.equal(d.id,e.idempotencyKey);
    assert.ok(e.occurredAt.toMillis()<=e.receivedAt.toMillis() && e.receivedAt.toMillis()<=e.createdAt.toMillis());
  }
  assert.equal((await head.collection('assessments').get()).size,1);
});

test('private submissions reject peers, foreign staff, removed students, revoked owners and direct writes',async()=>{
  const {owner,student,key,head,attempt,classId,group}=await init();
  const peer=await fixture('Peer',true);
  await join(peer,group);
  const staff=teacher(classId,key.assignmentId);
  const payload=await prepare(student,attempt);
  await send(student,'submit',payload);
  const target=(await send(owner,'submissions',{...staff,after:null})).rows[0].id;
  await status(403,peer,'snapshot',{...key,target,version:1});
  await status(403,peer,'snapshot',{...key,target:null,version:1});
  await status(403,peer,'history',{...staff,target,before:null});
  await status(403,peer,'submissions',{...teacher(await create(peer),key.assignmentId),after:null});
  for(const path of [item(key).path,item(key).path+'/work/'+student.uid,head.path,head.path+'/versions/1',
    head.path+'/versions/1/parts/0',head.path+'/assessments/1','activity_logs/fake']){
    for(const method of ['GET','PATCH','DELETE'])assert.equal(await rest(student,path,method),403);
    assert.equal(await rest(owner,path,'PATCH'),403);
  }
  await send(owner,'remove',{classId,memberId:target});
  await status(403,student,'history',{...key,target:null,before:null});
  await status(403,student,'submit',payload);
  await grant(owner).update({educator:false});
  await status(403,owner,'snapshot',{...staff,target,version:1});
});

test('changed project, expired deadline and closed assignment cannot commit a stale preview',async()=>{
  const {student,owner,key,p,head,attempt,classId}=await init();
  const payload=await prepare(student,attempt);
  await p.update({revision:2,title:'Changed'});
  await status(409,student,'submit',payload);
  const fresh=await prepare(student,{...attempt,projectRevision:2});
  await item(key).update({deadline:new Date(1)});
  await status(400,student,'submit',fresh);
  await send(owner,'closeAssignment',{classId,assignmentId:key.assignmentId,revision:2});
  await status(409,student,'submit',fresh);
  assert.equal((await head.get()).exists,false);
  assert.equal((await db.collection('activity_logs').where('classId','==',classId).get()).size,0);
});

test('archived evidence is readable to its owner, corruption is rejected and it cannot be revised',async()=>{
  const {student,owner,key,head,attempt,classId}=await init();
  await send(student,'submit',await prepare(student,attempt));
  await send(owner,'archive',{classId,revision:1});
  const read={...key,target:null,version:1};
  assert.equal((await send(student,'snapshot',read)).evidence.title,'Herb pot');
  await status(400,student,'previewSubmission',{...attempt,expectedVersion:1});
  await head.collection('versions').doc('1').collection('parts').doc('0').update({bytes:Buffer.from('bad')});
  await status(400,student,'snapshot',read);
});

test('versioned drafts stay managed and concurrent links cannot reserve one project twice',async()=>{
  const {owner,student,classId}=await setup();
  const a=await publish(owner,classId,'original'), b=await publish(owner,classId,'open');
  const id=student.uid+'~'+randomUUID();
  const data={projectId:id,operation:'create',draft:{title:'Draft',description:'',
    content:{materials:[],tools:[],steps:[]}}};
  assert.equal((await call(student.token,data,'privateProjectStructure')).status,200);
  const p=db.doc('projects/'+id);
  const results=await Promise.all([a,b].map(key=>command(student,'linkProject',linkData(key,p))));
  assert.deepEqual(results.map(r=>r.status).sort(),[200,409]);
  assert.equal((await call(student.token,{projectId:id,operation:'delete',revision:1},'privateProjectStructure')).status,403);
  assert.equal((await p.get()).exists,true);
  assert.equal((await send(student,'projectState',{projectId:id})).linked,true);
  await status(403,owner,'projectState',{projectId:id});
});

test('240-row multibyte project round trips across immutable parts without private logs or photos',async()=>{
  const {student,key,p,head,attempt}=await init('remake');
  const batch=db.batch();
  const long='🌱'.repeat(1200);
  for(let i=1;i<240;i++)batch.create(p.collection('project_content').doc('steps~row'+i),{
    id:'row'+i,kind:'steps',position:i,title:'Step '+i,instruction:long,isChecked:true,isRequired:true
  });
  batch.update(p,{structureCount:240,totalSteps:240,completedSteps:240,revision:2});
  batch.create(p.collection('progress_logs').doc('private'),{note:'PRIVATE_NOTE',mediaId:'privateid'});
  await batch.commit();
  const data=await prepare(student,{...attempt,projectRevision:2});
  await send(student,'submit',data);
  const v=await head.collection('versions').doc('1').get();
  assert.ok(v.get('snapshot.parts')>1 && v.get('snapshot.parts')<=12);
  const {evidence}=await send(student,'snapshot',{...key,target:null,version:1});
  assert.equal(evidence.steps.length,240);
  assert.ok(evidence.steps[239].instruction===long);
  assert.ok(!JSON.stringify(evidence).includes('PRIVATE_NOTE'));
  console.log('Capacity evidence: '+evidence.steps.length+' rows, '+v.get('snapshot.parts')+' parts, '+Buffer.byteLength(JSON.stringify(evidence))+' bytes');
});
