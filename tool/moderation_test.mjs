import { before, after, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { base, person, db, call, ok, close, fixture, publish } from './publication_fixtures.mjs';

let maker, reader, author, reviewer, other, source, target;
const command=(operation,fields)=>({operation,requestId:randomUUID(),...fields});
const send=async(who,data)=>ok(await call(who.token,data));
const grant=(who,active=true)=>db.doc('community_reviewers/'+who.uid).set({scope:'synthetic-community',active});
const queue={operation:'reviewQueue',after:null};
const history={operation:'reviewHistory',after:null};
const report=(commentId=null,revision=0)=>command('reportContent',{...target,commentId,revision,reason:'unsafe'});
const decide=(reportId,outcome='remove')=>command('decideReport',{reportId,outcome,note:'Synthetic policy review'});
const post=body=>send(author,command('postComment',{...target,body}));
const read=(who,path,method='GET')=>fetch(base+'/'+path,{method,headers:{Authorization:'Bearer '+who.token,'Content-Type':'application/json'},
  body:method==='PATCH'?JSON.stringify({fields:{active:{booleanValue:true}}}):undefined});
before(async()=>{
  maker=await person('Creator');reader=await person('Reader');author=await person('Writer');
  reviewer=await person('Reviewer');other=await person('Other reviewer');
  await grant(reviewer);await grant(other);
  source=await fixture(maker);
  const {publicationId,version}=await publish(source);
  target={publicationId,version};
});
after(close);

test('ordinary and educator profiles cannot self-grant, queue, decide or read audit',async()=>{
  await db.doc('users/'+reader.uid).update({educator:true,role:'moderator'});
  assert.equal((await send(reader,{operation:'reviewerAccess'})).allowed,false);
  assert.equal((await send(reviewer,{operation:'reviewerAccess'})).allowed,true);
  for(const data of [queue, history, decide('b'.repeat(64))]) {
    assert.equal((await call(reader.token,data)).status,403);
    assert.equal((await call(null,data)).status,401);
  }
  assert.equal((await read(reader,'community_reviewers/'+reader.uid,'PATCH')).status,403);
  assert.equal((await read(reviewer,'community_reviewers/'+reviewer.uid)).status,403);
  assert.equal((await call(maker.token,report())).status,403);
  assert.equal((await call(reader.token,{...report(),reason:'unknown'})).status,400);
  assert.equal((await call(reader.token,{...report(),status:'closed'})).status,400);
});

test('duplicate reports converge, authors and reporters cannot review their own case',async()=>{
  const {id}=await post('A test comment');
  await Promise.all([send(reader,report(id,1)),send(reader,report(id,1))]);
  const result=await send(reviewer,queue);
  assert.equal(result.rows.length,1);
  assert.equal(result.rows[0].body,'A test comment');
  for(const uid of [author.uid,reader.uid,maker.uid])assert.ok(!JSON.stringify(result).includes(uid));
  const decision=decide(result.rows[0].id);
  for(const user of [reader,author]){
    await grant(user);
    assert.equal((await send(user,queue)).rows[0].eligible,false);
    assert.equal((await call(user.token,decision)).status,403);
    await grant(user,false);
  }
  const ref=db.doc('reports/'+decision.reportId);
  assert.equal((await read(reviewer,ref.path)).status,403);
  assert.equal((await read(reader,ref.path,'PATCH')).status,403);
  const resultPair=await Promise.all([call(reviewer.token,decision),call(other.token,decide(decision.reportId))]);
  assert.deepEqual(resultPair.map(x=>x.status).sort(),[200,409]);
  const winner=resultPair[0].status===200?reviewer:other;
  if(winner===reviewer)await send(reviewer,decision);
  assert.equal((await send(reader,{...target,operation:'socialState'})).comments,0);
  assert.deepEqual((await send(maker,{...target,operation:'discussion',after:null})).rows,[]);
  assert.equal((await call(author.token,command('editComment',{...target,commentId:id,revision:1,body:'Again'}))).status,409);
  const events=await db.collection('community_audit').where('reportId','==',decision.reportId).limit(3).get();
  assert.equal(events.size,2);
  assert.equal(events.docs.find(x=>x.get('action')==='remove').get('actorUid'),winner.uid);
  assert.equal((await read(winner,events.docs[0].ref.path,'DELETE')).status,403);
});

test('changed content is excluded from review, old decisions cannot remove new text',async()=>{
  const {id}=await post('Earlier comment');
  await send(reader,report(id,1));
  const [item]=(await send(reviewer,queue)).rows;
  await send(author,command('editComment',{...target,commentId:id,revision:1,body:'Revised'}));
  assert.equal((await send(reviewer,queue)).rows[0].body,undefined);
  assert.equal((await call(reviewer.token,decide(item.id))).status,409);
  await send(reviewer,decide(item.id,'dismiss'));
  assert.equal((await send(reviewer,history)).rows.find(x=>x.id===item.id).outcome,'stale');
  assert.equal((await send(reader,{...target,operation:'socialState'})).comments,1);
});

test('revocation fences decisions and replays, dismissal leaves the work published',async()=>{
  await send(author,report());
  const [item]=(await send(reviewer,queue)).rows;
  const decision=decide(item.id,'dismiss');
  await grant(reviewer,false);
  assert.equal((await call(reviewer.token,decision)).status,403);
  await grant(reviewer);
  await send(reviewer,decision);await send(reviewer,decision);
  assert.equal((await send(reviewer,history)).rows.find(x=>x.id===item.id).outcome,'dismiss');
  await grant(reviewer,false);
  assert.equal((await call(reviewer.token,decision)).status,403);
  await grant(reviewer);
  assert.equal((await read(reader,'publications/'+target.publicationId)).status,200);
});

test('publication takedown closes discovery, media, recreate and bypass while retaining history',async()=>{
  const original=(await source.ref.get()).data();
  await send(reader,report());
  const [item]=(await send(reviewer,queue)).rows;
  const decision=decide(item.id);
  assert.equal((await call(reviewer.token,{...decision,note:''})).status,400);
  await send(reviewer,decision);
  const path='publications/'+target.publicationId;
  assert.equal((await read(reader,path)).status,403);
  assert.equal((await read(reader,path+'/activity/1')).status,403);
  for (const fields of [{operation:'socialState'},{operation:'recreate'},{operation:'detail'},
    {operation:'image',slot:'thumbnail'},{operation:'image',slot:'cover'},{operation:'image',slot:'result'},
    command('postComment',{body:'Again'})])
    assert.equal((await call(author.token,{...target,...fields})).status,404);
  assert.equal((await call(maker.token,source.input)).status,409);
  assert.equal((await db.doc('publication_links/'+source.ref.id).get()).get('status'),'removed');
  assert.ok((await db.doc(path+'/versions/1').get()).exists);
  assert.deepEqual((await source.ref.get()).data(),original);
  assert.deepEqual((await send(reviewer,queue)).rows,[]);
  assert.equal((await send(reviewer,history)).rows.length,4);
  assert.equal((await call(reader.token,report())).status,404);
});
