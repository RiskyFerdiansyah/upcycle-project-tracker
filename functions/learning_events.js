'use strict';

const { Timestamp }=require('firebase-admin/firestore');
const { createHash }=require('node:crypto');
const kinds=['login','class_view','attendance_recorded','resource_download',
  'assignment_submitted','forum_created','quiz_attempted','quiz_completed'];
const digest=s=>createHash('sha256').update(s).digest('hex');
const key=e=>digest(JSON.stringify([1,e.subjectUid,e.classId??null,e.eventType,e.sourceRef]));
const identity=s=>typeof s==='string' && /^[A-Za-z0-9_-]{1,128}$/.test(s);
function valid(e,docId) {
  if (!e || !kinds.includes(e.eventType)) return false;
  const fields=['schemaVersion','eventVersion','subjectUid','eventType','sourceRef',
    'occurredAt','receivedAt','createdAt','idempotencyKey'];
  if (e.eventType!=='login') fields.push('classId');
  return fields.length===Object.keys(e).length && fields.every(k=>Object.hasOwn(e,k)) &&
    e.schemaVersion===1 && e.eventVersion===1 && identity(e.subjectUid) &&
    (e.eventType==='login'||identity(e.classId)) && identity(e.sourceRef) &&
    e.idempotencyKey===docId && key(e)===docId &&
    [e.occurredAt,e.receivedAt,e.createdAt].every(t=>t instanceof Timestamp) &&
    e.occurredAt.toMillis()<=e.receivedAt.toMillis() && e.receivedAt.toMillis()<=e.createdAt.toMillis();
}

// Called only at a validated source transition in its owning transaction.
// The caller owns replay handling. A duplicate immutable key aborts that transition.
function occurrence(ctx,type,path,subjectUid=ctx.uid,time=Timestamp.now()) {
  const data={schemaVersion:1,eventVersion:1,eventType:type,subjectUid,
    ...(type!=='login' && {classId:ctx.data.classId}),sourceRef:digest(path),
    occurredAt:time,receivedAt:time,createdAt:time};
  data.idempotencyKey=key(data);
  if (!valid(data,data.idempotencyKey)) ctx.deny();
  return {ref:ctx.db.collection('activity_logs').doc(data.idempotencyKey),data};
}
function record(ctx,...args) {
  const {ref,data}=occurrence(ctx,...args);
  ctx.tx.create(ref,{...data,createdAt:ctx.now()});
}

const operations={
  recordLogin:[],
  personalProgress:['role','classId'],
  viewClass:['role','classId','revision','requestId'],
  confirmObservation:['role','classId','requestId','proof'],
};
const receiptRef=ctx=>ctx.db.collection('learning_observations').doc(digest(ctx.uid+':'+ctx.data.requestId));
async function issue(ctx,current,path,content) {
  const {tx,uid,data:d,conflict,deny}=ctx;
  if (d.role!=='student'||current.status!=='active') deny();
  const ref=receiptRef(ctx);
  const prior=(await tx.get(ref)).data();
  const type=content===undefined?'class_view':'resource_download';
  const binding={uid,classId:current.id,revision:d.revision??current.revision,type,path};
  const challenge=prior?.challenge??ctx.db.collection('learning_observations').doc().id;
  const proof=digest(challenge+'\n'+(content??current.id));
  if (prior) {
    if (Object.keys(binding).some(k=>prior[k]!==binding[k]) || prior.proof!==proof ||
        prior.expires.toMillis()<=Date.now()) conflict();
  } else {
    tx.create(ref,{...binding,proof,challenge,expires:Timestamp.fromMillis(Date.now()+300000)});
  }
  return {challenge,...(content!==undefined && {content})};
}

async function confirm(ctx,current,room) {
  const {tx,uid,data:d,deny,conflict}=ctx;
  const ref=receiptRef(ctx);
  const s=(await tx.get(ref)).data();
  if (d.role!=='student'||current.status!=='active'||s?.classId!==room.id||
      s.uid!==uid||s.proof!==d.proof) deny();
  if (s.confirmedAt) return {};
  if (s.expires.toMillis()<=Date.now()) conflict();
  if (s.type==='resource_download') {
    const file=await tx.get(ctx.db.doc(s.path));
    if (file.ref.parent.path!==room.collection('resources').path || file.get('classId')!==room.id ||
        file.get('status')!=='published'||file.get('revision')!==s.revision) conflict();
  } else if (s.type!=='class_view'||s.path!==room.path||s.revision!==current.revision) conflict();
  record(ctx,s.type,ref.path);
  tx.update(ref,{confirmedAt:ctx.now()});
  return {};
}

// Only a recent, confirmed password session on the protected emulator account.
// A refresh preserves auth_time. Never accept a client-supplied session key.
async function login(ctx) {
  const {token,user,tx,deny,conflict}=ctx;
  const time=token.auth_time;
  const last=Date.parse(user.metadata.lastSignInTime);
  const received=Timestamp.now();
  if (!Number.isSafeInteger(time)||token.firebase?.sign_in_provider!=='password'||
      !Number.isFinite(last)||Math.abs(last-time*1000)>1500||
      received.seconds<time||received.seconds-time>300) deny();
  const {ref,data}=occurrence(ctx,'login','login/'+ctx.uid+'/'+time,ctx.uid,received);
  const saved=await tx.get(ref);
  if (saved.exists) {
    if (!valid(saved.data(),ref.id)||saved.get('occurredAt').seconds!==time) conflict();
  } else {
    tx.create(ref,{...data,occurredAt:Timestamp.fromMillis(time*1000),createdAt:ctx.now()});
  }
  return {};
}

// Never sum a truncated or corrupt set. Login is account-wide and does not
// contribute to the class totals. Old enrollments have unknown coverage.
async function summary(ctx,room) {
  const {tx,db,uid,data,deny}=ctx;
  if (data.role!=='student') deny();
  const member=await tx.get(room.collection('members').doc(uid));
  const since=member.get('eventCoverageV1');
  const mine=db.collection('activity_logs').where('subjectUid','==',uid);
  const limit=200;
  const sessions=await tx.get(mine.where('eventType','==','login').limit(limit+1));
  const records=await tx.get(mine.where('classId','==',room.id).limit(limit+1));
  const loginCount=sessions.size && sessions.size<=limit &&
    sessions.docs.every(doc=>valid(doc.data(),doc.id))?sessions.size:null;
  const complete=since instanceof Timestamp && records.size<=limit && records.docs.every(doc=>
    valid(doc.data(),doc.id)&&doc.get('createdAt').toMillis()>=since.toMillis());
  const counts=Object.fromEntries(kinds.slice(1).map(kind=>[kind,complete?0:null]));
  if (complete) for (const doc of records.docs) counts[doc.get('eventType')]++;
  return {login:loginCount,counts,since:complete?since.toMillis():null};
}

module.exports={operations,record,issue,confirm,valid,login,summary};
