'use strict';

const { getAuth } = require('firebase-admin/auth');
const events = require('./learning_events');
const quizzes = require('./quizzes');
const scope = ['classId', 'role'];
const item = [...scope, 'id'];
const change = [...item, 'revision'];
const create = [...scope, 'requestId'];
const sheet = ['title', 'description', 'content'];
const operations = {
  ...events.operations,
  ...quizzes.operations,
  learningList: [...scope, 'kind', 'after'],
  addResource: [...create, ...sheet], editResource: [...change, ...sheet],
  removeResource: change, readResource: change,
  downloadResource: [...change, 'requestId'],
  openAttendance: [...create, 'title'], closeAttendance: change,
  attendanceRoster: [...item, 'after'],
  markAttendance: [...change, 'memberId', 'mark', 'recordRevision'],
  addThread: [...create, 'title', 'body'], addReply: [...change, 'requestId', 'body'],
  threadDetail: [...item, 'after'], lockThread: change, hideThread: change,
  hideReply: [...change, 'replyId'],
};
const collections = { resources:'resources', attendance:'attendance_sessions', discussion:'discussions', quizzes:'quizzes' };
const clean = (s,n) => typeof s === 'string' && s.length && s.trim() === s &&
  [...s].length <= n && !/[\u0000-\u0009\u000b-\u001f\u007f\u202a-\u202e\u2066-\u2069]/u.test(s);
const positive = n => Number.isSafeInteger(n) && n > 0;
const id = s => typeof s === 'string' && /^[a-zA-Z0-9]{20}$/.test(s);

async function execute(ctx) {
  const { tx, db, data:d, uid, readClass, signal, audit, page, deny, conflict, now, hash,
    metadata, displayName, active, authorizedMember } = ctx;
  const { classId, role, operation:op } = d;
  const teacher = role === 'educator';
  if (op==='recordLogin') return events.login(ctx);
  const invalid = () => ctx.reject('invalid-argument','Invalid activity.');
  const room = db.collection('classes').doc(classId);
  const current = await readClass(room,role);
  const archived = current.status === 'archived';
  const writable = () => { if (archived) conflict(); };
  const staff = () => { if (!teacher) deny(); };
  const checked = doc => {
    const row = doc.data();
    if (row?.schemaVersion !== 1 || row.classId !== classId || !positive(row.revision)) deny();
    return row;
  };
  const load = async name => {
    const ref = room.collection(name).doc(d.id);
    const row = checked(await tx.get(ref));
    if (d.revision !== undefined && row.revision !== d.revision) conflict();
    return {ref,row};
  };
  const checkTitle = () => { if (!clean(d.title,120) || d.title.includes('\n')) invalid(); };
  const entry = () => ({...metadata(), classId, revision:1});
  // Serialize retries by account and request ID, including the whole intended change.
  const reserve = async collection => {
    const receipt = db.collection('education_commands').doc(hash(uid+':'+d.requestId));
    const key = hash(JSON.stringify(Object.keys(d).sort().map(k=>[k,d[k]])));
    const prior = (await tx.get(receipt)).data();
    if (prior) {
      if (prior.action !== op || prior.classId !== classId || prior.input !== key) conflict();
      return { prior: {id:prior.id} };
    }
    const ref = collection.doc();
    return { ref, commit: fields => {
      tx.create(ref,{...entry(),...fields});
      tx.create(receipt,{...metadata(),action:op,classId,input:key,id:ref.id});
      if (current.canDelete) tx.update(room,{hasLearning:true});
      audit(classId,{itemId:ref.id});
      return {id:ref.id};
    }};
  };
  const update = (ref, row, fields) => {
    tx.update(ref,{...fields,revision:row.revision+1,updatedAt:now()});
    audit(classId,{itemId:ref.id,revision:row.revision+1});
    return {};
  };
  if (op==='confirmObservation') return events.confirm(ctx,current,room);
  if (op==='viewClass') {
    if (d.revision!==current.revision) conflict();
    return events.issue(ctx,current,room.path);
  }
  if (op==='personalProgress') return events.summary(ctx,room);
  const by = row => ({mine:row.authorUid===uid, name:row.displayName});
  const mark = record => record.exists ? {mark:record.get('status'),
    recordRevision:record.get('revision')} : {mark:null,recordRevision:0};

  if (Object.hasOwn(quizzes.operations,op)) return quizzes.execute({...ctx,
    room,teacher,archived,staff,invalid,writable,checkTitle,positive,clean,checked,entry,reserve,load,update});
  if (op==='learningList') {
    if (typeof d.kind!=='string'||!Object.hasOwn(collections,d.kind)) invalid();
    const {docs,next}=await page(tx,room.collection(collections[d.kind]),d.after);
    const rows=[];
    for (const doc of docs) {
      const row=checked(doc);
      const base={id:doc.id,revision:row.revision,status:row.status,title:row.title};
      if (d.kind==='quizzes') {
        if (['published','closed'].includes(row.status)||(teacher&&row.status==='draft')) rows.push(base);
      } else if (d.kind==='resources') {
        if (row.status==='published') rows.push({...base,description:row.description,bytes:row.bytes});
      } else if (d.kind==='attendance') {
        if (!['open','closed'].includes(row.status)) deny();
        rows.push({...base,opened:row.opensAt.toMillis(),closed:row.closesAt?.toMillis()??null,
          ...(teacher?{}:mark(await tx.get(doc.ref.collection('records').doc(uid))))});
      } else if (row.status==='hidden') {
        rows.push({...base,title:'Discussion removed'});
      } else if (['open','locked'].includes(row.status)) {
        rows.push({...base,...by(row)});
      }
    }
    return {rows,next};
  }
  if (['addResource','editResource','removeResource','openAttendance','closeAttendance',
      'markAttendance','attendanceRoster','lockThread'].includes(op)) staff();
  if (!['threadDetail','attendanceRoster','readResource'].includes(op)) writable();
  if (op==='addResource' || op==='editResource') {
    checkTitle();
    if (!clean(d.description,600) || !clean(d.content,65536) ||
        Buffer.byteLength(d.content)>65536) invalid();
    const fields={title:d.title,description:d.description,bytes:Buffer.byteLength(d.content),
      format:'text/plain',status:'published'};
    // A bounded text payload allows metadata and content to change atomically.
    let ref,result;
    if (op==='addResource') {
      const r=await reserve(room.collection('resources'));
      if (r.prior) return r.prior;
      ref=r.ref;
      result=r.commit({...fields,creatorUid:uid});
    } else {
      const saved=await load('resources');
      if (saved.row.creatorUid!==uid || saved.row.status!=='published') deny();
      ref=saved.ref;
      result=update(ref,saved.row,fields);
    }
    tx.set(ref.collection('files').doc('lesson'),{content:d.content,digest:hash(d.content)});
    return result;
  }
  if (['removeResource','readResource','downloadResource'].includes(op)) {
    const {row,ref}=await load('resources');
    if (row.status!=='published') deny();
    if (op==='removeResource') return update(ref,row,{status:'removed'});
    const file=await tx.get(ref.collection('files').doc('lesson'));
    const content=file.get('content');
    if (!clean(content,65536) || Buffer.byteLength(content)!==row.bytes ||
        hash(content)!==file.get('digest')) deny();
    if (op==='readResource') return {content};
    if (teacher) deny();
    return events.issue(ctx,current,ref.path,content);
  }
  if (op==='openAttendance') {
    checkTitle();
    const r=await reserve(room.collection('attendance_sessions'));
    return r.prior??r.commit({title:d.title,status:'open',opensAt:now(),closesAt:null,creatorUid:uid});
  }
  if (['closeAttendance','attendanceRoster','markAttendance'].includes(op)) {
    const {ref,row}=await load('attendance_sessions');
    if (row.creatorUid!==uid) deny();
    const records=ref.collection('records');
    if (op==='attendanceRoster') {
      const {docs,next}=await page(tx,room.collection('members'),d.after,true);
      const rows=[];
      for (const doc of docs) {
        if (!authorizedMember(doc.data(),doc.id,classId,'student')) continue;
        rows.push({id:doc.get('memberId'),name:doc.get('displayName'),
          ...mark(await tx.get(records.doc(doc.id)))});
      }
      return {rows,next};
    }
    if (row.status!=='open') conflict();
    if (op==='closeAttendance') return update(ref,row,{status:'closed',closesAt:now()});
    if (!['present','absent','excused'].includes(d.mark) ||
        !Number.isSafeInteger(d.recordRevision) || d.recordRevision<0) invalid();
    const found=await tx.get(room.collection('members').where('memberId','==',d.memberId).limit(2));
    const student=found.docs[0];
    if (found.size!==1 || !authorizedMember(student.data(),student.id,classId,'student')) deny();
    const access=db.collection('education_access').doc(student.id);
    const [grant,profile,saved]=await tx.getAll(access,db.collection('users').doc(student.id),
      records.doc(student.id));
    if (!active(grant.data()) || profile.get('accountStatus')!=='active' ||
        (await getAuth().getUser(student.id).catch(deny)).disabled) deny();
    if ((saved.get('revision')??0)!==d.recordRevision || saved.get('status')===d.mark) conflict();
    if (!saved.exists) events.record(ctx,'attendance_recorded',saved.ref.path,student.id);
    tx.set(saved.ref,{...(!saved.exists && entry()),studentUid:student.id,
      revision:d.recordRevision+1,status:d.mark,recordedBy:uid,recordedAt:now(),updatedAt:now()},{merge:true});
    audit(classId,{itemId:ref.id,memberId:d.memberId,revision:d.recordRevision+1});
    signal(access);
    return {};
  }
  if (op==='addThread'||op==='addReply') {
    if (!clean(d.body,2400)) invalid();
    const message={authorUid:uid,displayName,body:d.body,status:'open'};
    if (op==='addThread') {
      checkTitle();
      const r=await reserve(room.collection('discussions'));
      if (r.prior) return r.prior;
      if (!teacher) events.record(ctx,'forum_created',r.ref.path);
      return r.commit({...message,title:d.title});
    }
  }
  if (['threadDetail','addReply','hideThread','lockThread','hideReply'].includes(op)) {
    const {ref,row}=await load('discussions');
    if (!['open','locked'].includes(row.status)) deny();
    const replies=ref.collection('replies');
    if (op==='threadDetail') {
      const {docs,next}=await page(tx,replies,d.after);
      return {title:row.title,body:row.body,status:row.status,revision:row.revision,...by(row),next,
        rows:docs.map(doc=>{
          const reply=checked(doc);
          return reply.status==='open'?{id:doc.id,body:reply.body,...by(reply)}:
            {id:doc.id,body:'Reply removed',mine:false,name:null};
        })};
    }
    if (op==='addReply') {
      if (row.status!=='open') conflict();
      const r=await reserve(replies);
      return r.prior??r.commit({body:d.body,authorUid:uid,displayName,status:'open'});
    }
    if (op==='lockThread') {
      if (row.status!=='open') conflict();
      return update(ref,row,{status:'locked'});
    }
    if (op==='hideReply') {
      if (!id(d.replyId)) invalid();
      const target=replies.doc(d.replyId);
      const reply=checked(await tx.get(target));
      if (reply.status!=='open'||(!teacher&&reply.authorUid!==uid)) deny();
      return update(target,reply,{status:'hidden'});
    }
    if (!teacher && row.authorUid!==uid) deny();
    return update(ref,row,{status:'hidden'});
  }
  deny();
}

module.exports = {operations,execute};
