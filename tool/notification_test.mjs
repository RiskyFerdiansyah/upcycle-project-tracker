import { test, after } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { base, call, close, db, fixture, ok, person, publish } from './publication_fixtures.mjs';
import { claims, command, fixture as account, grant, join, send } from './education_fixtures.mjs';
import { submitted, marks } from './assessment_fixtures.mjs';
after(close);

const get = async who => ok(await call(who.token,{operation:'notificationPreferences'}));
const save = fields => ({operation:'saveNotificationPreferences',requestId:randomUUID(),...fields});
const feed = async who => ok(await call(who.token,{operation:'inbox',after:null})).rows;
const query = role => ({role,after:null});
const notices = async (who,role) => (await send(who,'classNotices',query(role))).rows;
async function denied(who,path,methods=['GET','PATCH','DELETE']) {
  for (const method of methods) {
    const result = await fetch(base+'/'+path,{method,headers:{Authorization:'Bearer '+who.token,
      'Content-Type':'application/json'},body:method==='PATCH'?'{"fields":{}}':undefined});
    assert.equal(result.status,403,method+' '+path);
  }
}

test('preferences restore per UID, reject forged fields, stale saves, direct writes and account deletion',async()=>{
  const a=await person('Aina Noor'), b=await person('Sam Lee');
  const initial=await get(a);
  assert.deepEqual(initial,{revision:0,like:true,comment:true,follow:true,submission:true,review:true,showDetails:true});
  const change=save({...initial,like:false,review:false,showDetails:false});
  assert.equal((await call(null,change)).status,401);
  for(const extra of [{uid:b.uid},{like:1},{consent:true},{retentionDays:1},{push:true},{delete:true}])
    assert.equal((await call(a.token,{...change,...extra})).status,400);
  ok(await call(a.token,change)); ok(await call(a.token,change));
  assert.equal((await call(a.token,save(initial))).status,409);
  assert.deepEqual(await get(a),{...initial,revision:1,like:false,review:false,showDetails:false});
  assert.deepEqual(await get(b),initial);
  for(const who of [a,b]) await denied(who,'users/'+a.uid+'/settings/notifications');
  await denied(a,'users/'+a.uid,['DELETE']);
  await db.doc('users/'+a.uid).update({accountStatus:'suspended'});
  assert.equal((await call(a.token,{operation:'notificationPreferences'})).status,403);
  assert.equal((await call(a.token,save({...initial,revision:1}))).status,403);
});

test('recipient choices suppress only future Community notices and redact existing previews at source',async()=>{
  const a=await person('Aina Noor'), b=await person('Sam Lee');
  const {publicationId,version}=await publish(await fixture(a));
  const post=async(operation,fields)=>ok(await call(b.token,{operation,requestId:randomUUID(),publicationId,version,...fields}));
  await post('postComment',{body:'This is useful'});
  assert.equal((await feed(a))[0].name,'Sam Lee');
  ok(await call(a.token,save({...await get(a),like:false,comment:false,follow:false,showDetails:false})));
  await post('setLike',{revision:0,enabled:true});
  await post('followCreator',{revision:0});
  await post('postComment',{body:'I tried it too'});
  const rows=await feed(a);
  assert.equal(rows.length,1);
  assert.deepEqual(rows[0],{id:rows[0].id,read:false,kind:'comment',name:'Someone',title:'View project',publicationId,version});
  ok(await call(a.token,save({...await get(a),comment:true})));
  await post('postComment',{body:'Third idea'});
  assert.equal((await feed(a)).length,2);
  assert.deepEqual(await feed(b),[]);
});

test('one notice per confirmed submission and release, minimal payloads, scoped cursors and read state',async()=>{
  const {owner,student,teach,head,attempt,key,group}=await submitted();
  const peer=await account('Class peer'), other=await account('Other teacher',true);
  await join(peer,group);
  const digest=(await head.collection('versions').doc('1').get()).get('digest');
  await send(student,'submit',{...attempt,digest});
  await send(owner,'assess',{...teach,...marks});
  assert.equal((await command(owner,'assess',{...teach,...marks})).status,409);
  for(const [who,role,outsider,path] of [[owner,'educator',other,'teaching_notifications'],
      [student,'student',peer,'learning_notifications']]) {
    const rows=await notices(who,role);
    assert.equal(rows.length,1);
    const {id,createdAt}=rows[0];
    assert.ok(Number.isSafeInteger(createdAt));
    assert.deepEqual(rows,[{id,createdAt,read:false,classId:key.classId,assignmentId:key.assignmentId}]);
    assert.deepEqual(await notices(outsider,role),[]);
    const read={id,role};
    assert.equal((await command(outsider,'readClassNotice',read)).status,403);
    assert.equal((await command(outsider,'classNotices',{role,after:id})).status,409);
    assert.equal((await command(who,'classNotices',{...query(role),uid:outsider.uid})).status,400);
    await send(who,'readClassNotice',read); await send(who,'readClassNotice',read);
    assert.equal((await notices(who,role))[0].read,true);
    const target='users/'+who.uid+'/'+path+'/'+id;
    const stored=(await db.doc(target).get()).data();
    assert.deepEqual(Object.keys(stored).sort(),['assignmentId','classId','createdAt','readAt','schemaVersion','studentUid','version']);
    for(const actor of [who,outsider]) await denied(actor,target);
  }
  assert.equal((await command(null,'classNotices',query('student'))).status,401);
  assert.equal((await command(student,'classNotices',query('educator'))).status,403);
  await denied(student,head.path,['DELETE']);
  await denied(student,head.path+'/assessments/1',['DELETE']);
  assert.equal((await head.collection('assessments').doc('1').get()).get('feedback'),marks.feedback);
});

test('revoked claims, removed membership, inactive grants and archive invalidate targets',async()=>{
  const {owner,student,teach,classId}=await submitted();
  await send(owner,'requestRevision',{...teach,feedback:'Improve stability.'});
  const [row]=await notices(student,'student');
  const [staff]=await notices(owner,'educator');
  await claims(owner,false);
  assert.equal((await command(owner,'classNotices',query('educator'))).status,403);
  await claims(owner,true);
  await send(owner,'remove',{classId,memberId:teach.target});
  assert.deepEqual(await notices(student,'student'),[]);
  assert.equal((await command(student,'readClassNotice',{role:'student',id:row.id})).status,403);
  await grant(student).update({active:false});
  assert.equal((await command(student,'classNotices',query('student'))).status,403);
  await send(owner,'archive',{classId,revision:1});
  assert.deepEqual(await notices(owner,'educator'),[]);
  assert.equal((await command(owner,'readClassNotice',{role:'educator',id:staff.id})).status,403);
});

test('muting reviews preserves private feedback and does not grant publication consent',async()=>{
  const {owner,student,teach,read}=await submitted();
  ok(await call(student.token,save({...await get(student),review:false})));
  await send(owner,'assess',{...teach,...marks});
  assert.deepEqual(await notices(student,'student'),[]);
  const {review}=await send(student,'snapshot',read);
  assert.equal(review.assessment.feedback,marks.feedback);
  assert.equal(review.permission.consented,false);
  assert.equal(review.permission.approved,false);
});
