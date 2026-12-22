import { before, after, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { base, person, db, call, ok, close, fixture, publish } from './publication_fixtures.mjs';

const command = (operation, fields) => ({ operation, requestId: randomUUID(), ...fields });
let a, b, c, source, target;
const send = async (who, data) => ok(await call(who.token, data));
const state = who => send(who,{operation:'socialState', ...target});
const list = (who, operation, after=null) => send(who,{operation,after,...(operation==='discussion'?target:{})});
const rest = (user, path, method='GET') => fetch(base+'/'+path,{
  method, headers:{ Authorization:'Bearer '+user.token,'Content-Type':'application/json' },
  body:method==='PATCH'?JSON.stringify({fields:{}}):undefined,
});
before(async () => {
  a = await person('Aina Noor'); b = await person('Sam Lee'); c = await person('Ravi Tan');
  source = await fixture(a);
  const {publicationId,version}=await publish(source);
  target={publicationId,version};
});
after(close);

test('only active members and exact published versions can interact', async () => {
  const data=command('setLike',{...target,revision:0,enabled:true});
  assert.equal((await call(null,data)).status,401);
  for(const extra of [{enabled:1},{uid:a.uid},{revision:-1},{ownerUid:c.uid}])
    assert.equal((await call(b.token,{...data,...extra})).status,400);
  assert.equal((await call(b.token,{...data,version:2})).status,404);
  await db.doc('users/'+b.uid).update({accountStatus:'suspended'});
  assert.equal((await call(b.token,data)).status,403);
  await db.doc('users/'+b.uid).update({accountStatus:'active'});
});

test('parallel likes, retries, stale reversals and distinct users keep exact totals',async()=>{
  const like=command('setLike',{...target,revision:0,enabled:true});
  await Promise.all([send(b,like),send(b,like),send(b,{...like,requestId:randomUUID()}),send(c,like)]);
  assert.equal((await state(a)).likes,2);
  assert.equal((await state(a)).liked,false);
  assert.equal((await call(b.token,{...like,enabled:false})).status,409);
  const remove=command('setLike',{...target,revision:1,enabled:false});
  await Promise.all([send(b,remove),send(b,remove)]);
  await send(b,like);
  assert.equal((await state(b)).likes,1);
  assert.equal((await state(b)).liked,false);
  assert.equal((await call(b.token,{...like,requestId:randomUUID()})).status,409);
});

test('creator follows are account-specific, idempotent, reversible and reject self-follow',async()=>{
  const follow=command('followCreator',{...target,revision:0});
  assert.equal((await call(a.token,follow)).status,400);
  await Promise.all([send(b,follow),send(b,follow),send(c,follow)]);
  const rows=(await list(b,'following')).rows;
  assert.equal(rows.length,1);
  assert.equal(rows[0].name,'Aina Noor');
  assert.equal((await state(a)).followers,2);
  assert.equal((await list(a,'following')).rows.length,0);
  const remove=command('unfollowCreator',{creatorId:rows[0].creatorId,revision:1});
  await send(b,remove); await send(b,remove);
  assert.equal((await state(b)).followers,1);
  assert.equal((await list(b,'following')).rows.length,0);
  assert.equal((await state(c)).following,true);
});

test('comments validate plain text, suppress duplicates, enforce author and revision',async()=>{
  for (const body of ['', ' ', 'z'.repeat(501), 'x@example.test', 'https://example.test', 'private/abc']) {
    assert.notEqual((await call(b.token,command('postComment',{...target,body}))).status,200);
  }
  const post=command('postComment',{...target,body:'A new idea for spring'});
  const [first,retry]=await Promise.all([send(b,post),send(b,post)]);
  assert.equal(first.id,retry.id);
  assert.equal((await call(b.token,{...post,requestId:randomUUID()})).status,409);
  const edit=command('editComment',{...target,commentId:first.id,revision:1,body:'Beautiful colours'});
  assert.equal((await call(a.token,edit)).status,403);
  await send(b,edit);
  assert.equal((await call(b.token,{...edit,requestId:randomUUID()})).status,409);
  const comments=await list(a,'discussion');
  assert.deepEqual(comments.rows,[{id:first.id,name:'Sam Lee',revision:2,mine:false,body:edit.body}]);
  const remove=command('deleteComment',{...target,commentId:first.id,revision:2});
  assert.equal((await call(c.token,remove)).status,403);
  await send(b,remove); await send(b,remove);
  assert.equal((await state(b)).comments,0);
  assert.equal((await list(b,'discussion')).rows.length,0);
});

test('notifications are recipient-only, deduplicated, retractable and markable as read',async()=>{
  const page=await list(a,'inbox');
  assert.equal(page.rows.length,5);
  const active=page.rows.filter(row=>row.kind);
  assert.deepEqual(active.map(x=>x.kind).sort(),['follow','like']);
  for (const secret of [a.uid,b.uid,c.uid,'PRIVATE','@','Beautiful colours']) assert.ok(!JSON.stringify(page).includes(secret));
  const read=command('markRead',{notificationId:active[0].id});
  assert.equal((await call(b.token,read)).status,404);
  await send(a,read);await send(a,read);
  assert.equal((await list(a,'inbox')).rows.filter(x=>x.read).length,1);
  assert.deepEqual((await list(b,'inbox')).rows,[]);
});

test('only a live aggregate can be read, personal and actor records stay server-only',async()=>{
  const ref='publications/'+target.publicationId+'/activity/1';
  assert.equal((await rest(b,ref)).status,200);
  for(const path of [ref+'/likes/'+c.uid,'users/'+c.uid+'/follows/'+(await list(c,'following')).rows[0].creatorId,
    'users/'+a.uid+'/notifications/'+(await list(a,'inbox')).rows[0].id,'community_commands/forged']) {
    for(const method of ['GET','PATCH','DELETE']) assert.equal((await rest(a,path,method)).status,403);
  }
  assert.equal((await rest(a,ref,'PATCH')).status,403);
});

test('discussion cursor pages have no overlap and changing versions revokes old data',async()=>{
  for(let n=0;n<13;n++) await send(c,command('postComment',{...target,body:'Idea '+n}));
  const first=await list(b,'discussion'), second=await list(b,'discussion',first.next);
  assert.equal(first.rows.length,12);
  assert.equal(second.rows.length,1);
  assert.equal(new Set([...first.rows,...second.rows].map(x=>x.id)).size,13);
  assert.equal((await state(b)).comments,13);
  await send(a,command('archive',{projectId:source.ref.id,revision:1,publicationRevision:1}));
  for(const op of [{operation:'socialState'},{operation:'discussion',after:null},command('postComment',{body:'Hi'})])
    assert.equal((await call(b.token,{...op,...target})).status,404);
  assert.equal((await rest(b,'publications/'+target.publicationId+'/activity/1')).status,403);
  assert.equal((await list(a,'inbox')).rows.some(row=>row.title),false);
  assert.equal((await list(c,'following')).rows[0].name,undefined);
  await source.ref.update({revision:3}); source.input.revision=3;
  const next=await publish(source);
  assert.equal(next.version,2);
  const fresh=await send(c,{...target,operation:'socialState',version:2});
  assert.equal(fresh.likes,0); assert.equal(fresh.comments,0); assert.equal(fresh.following,true);
  assert.equal((await call(c.token,{...target,operation:'socialState'})).status,404);
});
