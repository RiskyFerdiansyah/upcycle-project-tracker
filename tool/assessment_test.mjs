import assert from 'node:assert/strict';
import { test,after } from 'node:test';
import { db, close, base, call, ok } from './publication_fixtures.mjs';
import { photos, publication, previewInput } from './assessment_fixtures.mjs';
import { command, send, fixture, create, join, claims } from './education_fixtures.mjs';
import { submitted, marks } from './assessment_fixtures.mjs';
after(close);
const status = async (expected,...args)=>assert.equal((await command(...args)).status,expected);
const direct = async (actor,path) => {
  for (const method of ['GET','PATCH','DELETE']) {
    const r=await fetch(base+'/'+path,{method,headers:{Authorization:'Bearer '+actor.token,
      'Content-Type':'application/json'},body:method==='PATCH'?'{"fields":{}}':undefined});
    assert.equal(r.status,403);
  }
};
test('only current class educator can release a validated rubric, only submitter can read own result', async()=>{
  const {owner,student,classId,group,head,read,teach,learn,view}=await submitted();
  const peer=await fixture('Class peer'), other=await fixture('Other teacher',true);
  await join(peer,group);
  const grade={...teach,...marks};
  await status(403,student,'assess',{...learn,...marks});
  await status(403,student,'assess',grade);
  await status(403,other,'assess',grade);
  await status(403,owner,'assess',{...grade,classId:await create(owner,'Another class')});
  await status(403,student,'requestRevision',{...learn,feedback:'Please revise.'});
  for(const bad of [{scores:[]},{scores:[null,null]},{scores:[{points:6,maximum:5},marks.scores[1]]},
      {scores:[{points:1.5,maximum:2},marks.scores[1]]},{feedback:' '},{feedback:'a'.repeat(2001)},
      {grade:100},{studentUid:student.uid}]) await status(400,owner,'assess',{...grade,...bad});
  await status(409,owner,'assess',{...grade,projectRevision:2});
  await status(409,owner,'assess',{...grade,revision:1});
  assert.equal((await send(student,'snapshot',read)).review.assessment,null);
  await send(owner,'assess',grade);
  const result=(await send(student,'snapshot',read)).review.assessment;
  assert.deepEqual(result.grade,{points:8,maximum:10});
  assert.equal(result.feedback,marks.feedback);
  assert.deepEqual(result.scores,marks.scores);
  assert.deepEqual((await send(owner,'snapshot',view)).review.assessment,result);
  await status(403,peer,'snapshot',read);
  await status(403,peer,'snapshot',{...read,target:teach.target});
  await status(403,other,'snapshot',view);
  await status(409,owner,'assess',grade);
  await status(409,owner,'requestRevision',{...teach,feedback:'Change this'});
  const audit=await db.collection('education_audit').where('classId','==',classId).get();
  const rows=audit.docs.filter(d=>d.get('action')==='assess');
  assert.equal(rows.length,1);
  assert.equal(rows[0].get('feedback'),undefined);
  await direct(owner,rows[0].ref.path);
  await direct(student,head.path+'/assessments/1');
});
test('contending grade and return have one immutable winner and preserve version bytes',async()=>{
  const {owner,head,teach}=await submitted();
  const ref=head.collection('versions').doc('1');
  const before=(await ref.get()).data();
  const parts=async()=> (await ref.collection('parts').get()).docs.map(d=>d.get('bytes'));
  const original=await parts();
  assert.ok(original.length);
  const outcomes=await Promise.all([command(owner,'assess',{...teach,...marks}),
    command(owner,'requestRevision',{...teach,feedback:'Improve stability.'})]);
  assert.deepEqual(outcomes.map(r=>r.status).sort(),[200,409]);
  assert.equal((await head.collection('assessments').get()).size,1);
  assert.deepEqual((await ref.get()).data(),before);
  assert.deepEqual(await parts(),original);
});
test('an orphan return flag or a mismatched release cannot authorize a second submission',async()=>{
  const {owner,student,head,p,attempt,teach}=await submitted();
  await p.update({revision:2,title:'Improved tin'});
  const next={...attempt,projectRevision:2,expectedVersion:1};
  await head.update({status:'revision_required'});
  await status(403,student,'previewSubmission',next);
  await head.update({status:'submitted'});
  await send(owner,'requestRevision',{...teach,feedback:'Improve stability.'});
  const {digest}=await send(student,'previewSubmission',next);
  await head.collection('assessments').doc('1').update({digest:'mismatch'});
  await status(403,student,'submit',{...next,digest});
  assert.equal((await head.collection('versions').get()).size,1);
});
test('return opens one revision, prior feedback survives, stale grading and closed revisions fail',async()=>{
  const {owner,student,p,attempt,read,teach,key}=await submitted();
  await send(owner,'requestRevision',{...teach,feedback:'Improve stability.'});
  const first=await send(student,'snapshot',read);
  assert.equal(first.review.assessment.grade,null);
  await p.update({revision:2,title:'Stable pot'});
  const next={...attempt,projectRevision:2,expectedVersion:1};
  const {digest}=await send(student,'previewSubmission',next);
  await send(student,'submit',{...next,digest});
  await status(409,owner,'assess',{...teach,...marks});
  const latest={...teach,version:2,projectRevision:2,revision:3};
  await send(owner,'closeAssignment',{classId:key.classId,assignmentId:key.assignmentId,revision:2});
  await status(409,owner,'requestRevision',{...latest,feedback:'Try again'});
  await send(owner,'assess',{...latest,...marks});
  const prior=await send(student,'snapshot',read);
  assert.deepEqual(prior.evidence,first.evidence);
  assert.deepEqual(prior.review.assessment,first.review.assessment);
  assert.equal((await send(student,'snapshot',{...read,version:2})).review.assessment.grade.points,8);
});
test('revoked teacher claim and removed membership prevent assessment, resubmission and result reads',async()=>{
  const {student,owner,classId,teach,read}=await submitted();
  await claims(owner,false);
  await status(403,owner,'assess',{...teach,...marks});
  await claims(owner,true);
  await send(owner,'remove',{classId,memberId:teach.target});
  await status(403,owner,'assess',{...teach,...marks});
  await status(403,owner,'requestRevision',{...teach,feedback:'Revise'});
  await status(403,student,'snapshot',read);
});
const allow=async g=>{
  await send(g.owner,'assess',{...g.teach,...marks});
  await send(g.owner,'approvePublication',{...g.teach,decisionRevision:0});
  await send(g.student,'consentPublication',{...g.learn,decisionRevision:1});
};
test('approval is independent of marks, original completion required, explicit consent scoped to learner and version', async()=>{
  for(const [origin,draft] of [['original',true],['remake',false]]){
    const g=await submitted(origin,draft);
    await send(g.owner,'assess',{...g.teach,...marks});
    await status(409,g.owner,'approvePublication',{...g.teach,decisionRevision:0});
  }
  const g=await submitted();
  const {owner,student,teach,learn,head,read,group}=g;
  const other=await fixture('Other owner',true), peer=await fixture('Peer');
  await join(peer,group);
  const approve={...teach,decisionRevision:0}, consent={...learn,decisionRevision:1};
  await status(409,owner,'approvePublication',approve);
  await send(owner,'assess',{...teach,...marks});
  await status(403,student,'approvePublication',{...learn,decisionRevision:0});
  await status(403,other,'approvePublication',approve);
  await status(409,student,'consentPublication',{...consent,decisionRevision:0});
  await status(409,owner,'approvePublication',{...approve,projectRevision:4});
  const pair=await Promise.all([command(owner,'approvePublication',approve),command(owner,'approvePublication',approve)]);
  assert.deepEqual(pair.map(r=>r.status).sort(),[200,409]);
  await status(403,owner,'consentPublication',{...teach,decisionRevision:1});
  await status(403,peer,'consentPublication',consent);
  await status(403,student,'consentPublication',{...consent,version:2});
  await status(409,student,'consentPublication',{...consent,projectRevision:2});
  await send(student,'consentPublication',consent);
  assert.equal((await send(student,'snapshot',read)).review.permission.consented,true);
  await status(403,student,'revokeApproval',{...learn,decisionRevision:2});
  await send(owner,'revokeApproval',{...teach,decisionRevision:2});
  await status(409,student,'consentPublication',consent);
  await direct(student,head.path+'/publication_approvals/1');
  await direct(owner,head.path+'/publication_approvals/1');
  const permission=(await send(student,'snapshot',read)).review.permission;
  assert.equal(permission.approved,false);
  assert.equal(permission.consented,false);
});
const isolated=async run=>{
  const marker=db.doc('publication_environment/local');
  await marker.create({mode:'isolated-synthetic-accounts'});
  try{await run();}finally{await marker.delete();}
};
test('ordinary two-photo publication binds consent generation, sanitized public projection and atomic withdrawal',()=>isolated(async()=>{
  const g=await submitted();
  const {owner,student,teach,learn,head,classId,key,p}=g;
  const reader=await fixture('Community member');
  const preview=previewInput(g);
  assert.equal((await call(student.token,preview)).status,403);
  await send(owner,'assess',{...teach,...marks});
  await send(owner,'approvePublication',{...teach,decisionRevision:0});
  assert.equal((await call(student.token,preview)).status,403);
  await send(student,'consentPublication',{...learn,decisionRevision:1});
  assert.equal((await db.doc('publication_fixtures/'+p.id).get()).exists,false);
  await photos(g);
  const old=await publication(g);
  await send(student,'withdrawConsent',{...learn,decisionRevision:2});
  assert.equal((await call(student.token,old)).status,403);
  await send(student,'consentPublication',{...learn,decisionRevision:3});
  assert.equal((await call(student.token,old)).status,409);
  const request=await publication(g);
  assert.notEqual(request.preview,old.preview);
  assert.equal((await call(student.token,{...request,consent:null})).status,403);
  const published=ok(await call(student.token,request));
  const publicRef=db.doc('publications/'+published.publicationId);
  const version=publicRef.collection('versions').doc('1');
  const detail={operation:'detail',publicationId:publicRef.id,version:1};
  const result=ok(await call(reader.token,detail));
  const visible=JSON.stringify([(await publicRef.get()).data(),(await version.get()).data(),
    (await version.collection('chunks').get()).docs.map(d=>d.data()),result]);
  assert.ok(visible.includes('Prepare tin'));
  for(const secret of [classId,key.assignmentId,student.uid,owner.uid,marks.feedback,'Stable base',
    'grade','rubric','studentConsent','classId','assignmentId','submissionVersion','PRIVATE BIO'])
    assert.ok(!visible.includes(secret),'private field in public snapshot');
  await status(409,student,'withdrawConsent',{...learn,decisionRevision:2});
  await send(student,'withdrawConsent',{...learn,decisionRevision:4});
  assert.equal((await call(reader.token,detail)).status,404);
  assert.equal((await call(student.token,request)).status,403);
  assert.equal((await publicRef.get()).get('status'),'archived');
  assert.equal((await version.get()).exists,true);
  assert.equal((await head.collection('assessments').doc('1').get()).get('grade.points'),8);
  const audit=await db.collection('education_audit').where('classId','==',classId).get();
  assert.equal(audit.docs.filter(d=>d.get('action')==='publish').length,1);
  assert.equal(audit.docs.filter(d=>d.get('action')==='withdrawConsent').length,2);
  assert.equal((await db.collection('activity_logs').where('classId','==',classId).get()).size,1);
}));
test('revocation and withdrawal racing on a live publication archive it exactly once',()=>isolated(async()=>{
  const g=await submitted();
  const {owner,student,teach,learn,head,p,classId}=g;
  await allow(g);
  await photos(g);
  const request=await publication(g);
  const published=ok(await call(student.token,request));
  const race=await Promise.all([
    command(owner,'revokeApproval',{...teach,decisionRevision:2}),
    command(student,'withdrawConsent',{...learn,decisionRevision:2}),
  ]);
  assert.deepEqual(race.map(r=>r.status).sort(),[200,409]);
  const [link,card,approval]=await db.getAll(db.doc('publication_links/'+p.id),
    db.doc('publications/'+published.publicationId),head.collection('publication_approvals').doc('1'));
  assert.equal(link.get('status'),'archived');
  assert.equal(card.get('status'),'archived');
  assert.equal(link.get('revision'),published.publicationRevision+1);
  assert.equal(card.get('revision'),link.get('revision'));
  assert.equal(approval.get('revision'),3);
  assert.equal(approval.get('studentConsentAt'),null);
  const audit=await db.collection('education_audit').where('classId','==',classId).get();
  assert.equal(audit.docs.filter(d=>['revokeApproval','withdrawConsent'].includes(d.get('action'))).length,1);
  assert.equal((await call(student.token,request)).status,403);
}));
test('stale project and byte drift reject publication, educator revocation fences even a prepared preview',()=>isolated(async()=>{
  const g=await submitted();
  await allow(g);
  await photos(g);
  const request=await publication(g);
  await g.p.update({title:'Tampered'});
  assert.equal((await call(g.student.token,request)).status,403);
  await g.p.update({title:'Herb pot',revision:2});
  assert.equal((await call(g.student.token,request)).status,403);
  await g.p.update({revision:1});
  await claims(g.owner,false);
  assert.equal((await call(g.student.token,request)).status,403);
  await claims(g.owner,true);
  await send(g.owner,'revokeApproval',{...g.teach,decisionRevision:2});
  assert.equal((await call(g.student.token,request)).status,403);
  assert.equal((await db.doc('publication_links/'+g.p.id).get()).exists,false);
}));
test('removal blocks publishing and class data while the owner can still withdraw via the private project',()=>isolated(async()=>{
  const g=await submitted();
  await allow(g);
  const state={projectId:g.p.id};
  await send(g.owner,'remove',{classId:g.classId,memberId:g.teach.target});
  await status(403,g.student,'snapshot',g.read);
  assert.equal((await call(g.student.token,previewInput(g))).status,403);
  const {permission}=await send(g.student,'projectState',state);
  const request={...state,version:permission.version,decisionRevision:permission.decisionRevision};
  await status(403,g.owner,'withdrawProjectConsent',request);
  await send(g.student,'withdrawProjectConsent',request);
  assert.equal((await send(g.student,'projectState',state)).permission,null);
  await status(409,g.student,'withdrawProjectConsent',request);
}));
test('version two requires its own approval and consent, cross-class requests and archived writes fail',()=>isolated(async()=>{
  const g=await submitted();
  const {owner,student,teach,learn,p,attempt,head}=g;
  await send(owner,'requestRevision',{...teach,feedback:'Improve stability.'});
  await p.update({revision:2,title:'Stable pot'});
  const next={...attempt,projectRevision:2,expectedVersion:1};
  const {digest}=await send(student,'previewSubmission',next);
  await send(student,'submit',{...next,digest});
  const staff={...teach,version:2,projectRevision:2}, studentVersion={...learn,version:2,projectRevision:2};
  await send(owner,'assess',{...staff,...marks});
  await status(409,owner,'approvePublication',{...teach,decisionRevision:0});
  await status(403,owner,'approvePublication',{...staff,classId:await create(owner,'Another class'),decisionRevision:0});
  await send(owner,'approvePublication',{...staff,decisionRevision:0});
  await status(409,student,'consentPublication',{...learn,decisionRevision:1});
  await send(student,'consentPublication',{...studentVersion,decisionRevision:1});
  const approvals=head.collection('publication_approvals');
  assert.equal((await approvals.doc('1').get()).exists,false);
  assert.equal((await approvals.doc('2').get()).get('digest'),digest);
  await send(owner,'archive',{classId:g.classId,revision:1});
  assert.equal((await call(student.token,{...previewInput(g),revision:2})).status,403);
  await send(student,'withdrawConsent',{...studentVersion,decisionRevision:2});
  await status(409,student,'consentPublication',{...studentVersion,decisionRevision:3});
}));
