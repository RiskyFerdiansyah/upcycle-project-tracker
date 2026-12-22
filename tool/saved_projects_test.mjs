import { after, before, test } from 'node:test';
import assert from 'node:assert/strict';
import { randomBytes, randomUUID } from 'node:crypto';
import { base, db, call, close, fixture, ok, person, publish } from './publication_fixtures.mjs';

const id = () => randomBytes(18).toString('base64url');
let reader, other, author;
before(async () => {
  author = await person('Maker');
  reader = await person('Reader');
  other = await person('Second reader');
});
after(close);
function request(data, user = reader) { return call(user?.token, data); }
const send = async (data, user) => ok(await request(data, user));
const docs = (user = reader) => db.doc('users/' + user.uid);
const bookmarks = user => docs(user).collection('bookmarks');
const groups = user => docs(user).collection('collections');
const save = ({publicationId,version}) => ({operation:'save', publicationId, version, saveId:id()});
const group = name => ({operation:'createCollection', name, collectionId:id()});
const remove = ({publicationId,saveId},revision) => ({operation:'unsave', publicationId, saveId, revision});
const add = (bookmark, collectionId, revision) => ({...bookmark, operation:'addItem',collectionId,revision});
function rest(user, path, method='GET', body) {
  return fetch(base + '/' + path, {method, headers:{ ...(user && {Authorization:'Bearer ' + user.token}),
    'Content-Type':'application/json'}, body:body && JSON.stringify(body)});
}

test('save is idempotent across requests and accounts, stale unsave cannot remove a later save',async () => {
  const input = save(await publish(await fixture(author)));
  assert.equal((await request(input,null)).status,401);
  assert.equal((await request({...input,ownerUid:other.uid})).status,400);
  assert.equal((await request({...input,version:2})).status,404);
  assert.equal((await request({...input,publicationId:'z'.repeat(20)})).status,404);
  await Promise.all([send(input),send(input)]);
  await send({...input,saveId:id()});
  const ref = bookmarks().doc(input.publicationId);
  const first = (await ref.get()).data();
  assert.equal(first.saveId,input.saveId);
  assert.deepEqual(first.collectionIds,[]);
  assert.equal(first.title,undefined);
  const second = {...input,saveId:id()};
  await send(second,other);
  await send(remove(input,1));
  await send(remove(input,1));
  assert.ok(!(await ref.get()).exists);
  assert.ok((await bookmarks(other).doc(input.publicationId).get()).exists);
  await send(second);
  assert.equal((await request(remove(input,1))).status,409);
  assert.equal((await ref.get()).data().saveId,second.saveId);
});

test('collection names, revision guards, duplicate memberships and independent removal', async () => {
  const shelf = group('Weekend projects');
  await send(shelf);
  await send(shelf);
  assert.equal((await request(group(' weekend   PROJECTS '))).status,409);
  for (const name of ['', '   ', 'a'.repeat(61)]) assert.equal((await request(group(name))).status,400);
  const {collectionId} = shelf;
  const rename = {operation:'renameCollection',collectionId,revision:1,name:'Indoors'};
  await send(rename);
  assert.equal((await request(rename)).status,409);
  assert.equal((await request(rename,other)).status,409);
  const saved = save(await publish(await fixture(author,1)));
  const item = add(saved,collectionId,1);
  assert.equal((await request(item)).status,409);
  await send(saved);
  await Promise.all([send(item), send(item)]);
  const ref = groups().doc(collectionId);
  assert.equal((await ref.get()).data().count,1);
  assert.equal((await ref.collection('items').get()).size,1);
  await send({...remove(saved,2),operation:'removeItem',collectionId});
  assert.equal((await ref.get()).data().count,0);
  assert.ok((await bookmarks().doc(saved.publicationId).get()).exists);
  await send({...item,revision:3});
  assert.equal((await request({operation:'deleteCollection',collectionId,revision:1})).status,409);
  await send({operation:'deleteCollection',collectionId,revision:5});
  assert.ok(!(await ref.get()).exists);
  assert.equal((await ref.collection('items').get()).size,0);
  assert.deepEqual((await bookmarks().doc(saved.publicationId).get()).data().collectionIds,[]);
});

test('archived references have no cached projection, reject additions and allow unsaving across collections',async () => {
  const f = await fixture(author);
  const saved = save(await publish(f));
  const shelves = [group('Wood'), group('Kitchen')];
  await send(saved);
  for (const [index, shelf] of shelves.entries()) {
    await send(shelf);
    await send(add(saved,shelf.collectionId,index+1));
  }
  await send({operation:'archive',projectId:f.ref.id,publicationRevision:1,revision:1,requestId:randomUUID()},author);
  assert.equal((await request(saved)).status,404);
  assert.equal((await request(add(saved,shelves[0].collectionId,3))).status,404);
  const bookmark = bookmarks().doc(saved.publicationId);
  assert.doesNotMatch(JSON.stringify((await bookmark.get()).data()), /creator|title|media|thumbnail|description/);
  await send(remove(saved,3));
  for (const shelf of shelves) {
    const ref = groups().doc(shelf.collectionId);
    assert.equal((await ref.get()).data().count,0);
    assert.equal((await ref.collection('items').get()).size,0);
  }
});

test('Rules guard every nested path, require active owner and enforce bounded lists',async () => {
  const saved = save(await publish(await fixture(author)));
  const shelf = group('Hidden from others');
  await send(saved);
  await send(shelf);
  await send(add(saved,shelf.collectionId,1));
  const ref = groups().doc(shelf.collectionId);
  for (const doc of [ref,ref.collection('items').doc(saved.publicationId),bookmarks().doc(saved.publicationId)]) {
    assert.equal((await rest(reader,doc.path)).status,200);
    for (const user of [other,null]) assert.equal((await rest(user,doc.path)).status,403);
    assert.equal((await rest(reader,doc.path,'PATCH',{fields:{count:{integerValue:99}}})).status,403);
    assert.equal((await rest(reader,doc.path,'DELETE')).status,403);
    const list = (user,limit) => rest(user,doc.parent.parent.path + ':runQuery','POST',
      {structuredQuery:{from:[{collectionId:doc.parent.id}],limit}});
    const max = doc.parent.id === 'collections' ? 30 : 12;
    assert.equal((await list(reader,max)).status,200);
    assert.equal((await list(other,max)).status,403);
    assert.equal((await list(reader,max+1)).status,403);
    assert.equal((await list(reader,undefined)).status,403);
  }
  await docs().update({accountStatus:'inactive'});
  assert.equal((await rest(reader,ref.path)).status,403);
  assert.equal((await request(saved)).status,403);
  await docs().update({accountStatus:'active'});
});

test('deleting a full 200-item collection retains all bookmarks without dangling membership',async () => {
  const shelf = group('Large collection');
  await send(shelf);
  const ref = groups().doc(shelf.collectionId);
  const seed = db.batch();
  const ids = [];
  for (let i=0;i<200;i++) {
    const publicationId = db.collection('publications').doc().id;
    const data = {publicationId,schemaVersion:1,createdAt:new Date(),updatedAt:new Date()};
    ids.push(publicationId);
    seed.create(bookmarks().doc(publicationId),{...data,saveId:id(),collectionIds:[ref.id],revision:1});
    seed.create(ref.collection('items').doc(publicationId),data);
  }
  seed.update(ref,{count:200});
  await seed.commit();
  const saved = save(await publish(await fixture(author)));
  await send(saved);
  assert.equal((await request(add(saved,ref.id,1))).error.details,'item-limit');
  await send({operation:'deleteCollection',collectionId:ref.id,revision:1});
  const after = await db.getAll(...ids.map(key=>bookmarks().doc(key)));
  assert.equal(after.length,200);
  assert.ok(after.every(doc=>doc.exists && !doc.data().collectionIds.length));
  assert.equal((await ref.collection('items').limit(1).get()).size,0);
});
