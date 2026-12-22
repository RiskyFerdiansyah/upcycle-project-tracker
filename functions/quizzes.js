'use strict';

const events=require('./learning_events');
const item=['classId','role','id'];
const change=[...item,'revision'];
const draft=['title','instructions','questions'];
const attempt=[...change,'attemptRevision','answers'];
const operations={
  createQuiz:['classId','role','requestId',...draft], editQuiz:[...change,...draft],
  publishQuiz:change,closeQuiz:change,quizDetail:[...item,'after'],
  startQuiz:change, saveQuiz:attempt, finishQuiz:attempt,
};

async function execute(ctx) {
  const {tx,uid,data:d,teacher,room,staff,deny,invalid,conflict,writable,
    page,hasKeys,checkTitle,clean,positive,checked,entry,load,update,reserve,now,audit}=ctx;
  const op=d.operation;
  if (op!=='quizDetail') writable();
  if (['createQuiz','editQuiz','publishQuiz','closeQuiz'].includes(op)) staff();
  if (op==='createQuiz'||op==='editQuiz') {
    checkTitle();
    const qs=d.questions;
    if (!clean(d.instructions,1000)||!Array.isArray(qs)||qs.length<1||qs.length>10||
        qs.some(q=>!hasKeys(q,['prompt','options','correct','points'])||!clean(q.prompt,400)||
          !Array.isArray(q.options)||q.options.length<2||q.options.length>4||
          q.options.some(o=>!clean(o,200))||new Set(q.options).size!==q.options.length||
          !Number.isSafeInteger(q.correct)||q.correct<0||q.correct>=q.options.length||
          !positive(q.points)||q.points>100)) invalid();
    const fields={title:d.title,instructions:d.instructions,count:qs.length,
      maximum:qs.reduce((n,q)=>n+q.points,0)};
    let ref, result, old=0;
    if (op==='createQuiz') {
      const r=await reserve(room.collection('quizzes'));
      if (r.prior) return r.prior;
      ref=r.ref;
      result=r.commit({...fields,creatorUid:uid,status:'draft'});
    } else {
      const saved=await load('quizzes');
      if (saved.row.creatorUid!==uid) deny();
      if (saved.row.status!=='draft') conflict();
      ref=saved.ref;
      old=saved.row.count;
      result=update(ref,saved.row,fields);
    }
    for (let i=0;i<Math.max(old,qs.length);i++) {
      const question=ref.collection('questions').doc(String(i));
      const answer=ref.collection('answer_keys').doc(String(i));
      if (i>=qs.length) {
        tx.delete(question);
        tx.delete(answer);
      } else {
        const {prompt,options,points,correct}=qs[i];
        tx.set(question,{prompt,options,points,order:i});
        tx.set(answer,{correct,points});
      }
    }
    return result;
  }
  const {ref,row}=await load('quizzes');
  const open=row.status==='published';
  if ((teacher && row.creatorUid!==uid)||(!teacher&&!open&&row.status!=='closed')||
      !positive(row.count)||row.count>10||!positive(row.maximum)) deny();
  if (op==='publishQuiz'||op==='closeQuiz') {
    if (op==='publishQuiz'?row.status!=='draft':!open) conflict();
    return update(ref,row,op==='publishQuiz'?{status:'published',opensAt:now()}:{status:'closed',closesAt:now()});
  }
  const attempts=ref.collection('attempts');
  const own=attempts.doc(uid);
  const saved=teacher?null:(await tx.get(own)).data();
  const member=teacher?null:(await tx.get(room.collection('members').doc(uid))).data();
  if (saved && (saved.classId!==room.id||saved.studentUid!==uid||saved.memberId!==member.memberId||
      saved.quizId!==ref.id||!positive(saved.revision))) deny();
  const questions=async keys=>{
    const ids=Array.from({length:row.count},(_,i)=>String(i));
    const docs=await tx.getAll(...ids.map(i=>ref.collection('questions').doc(i)));
    const answers=keys?await tx.getAll(...ids.map(i=>ref.collection('answer_keys').doc(i))):[];
    return docs.map((doc,i)=>{
      const q=doc.data();
      if (!q||q.order!==i||!positive(q.points)||!Array.isArray(q.options)) deny();
      if (keys && (answers[i].get('points')!==q.points||
          typeof q.options[answers[i].get('correct')]!=='string')) deny();
      return {prompt:q.prompt,options:q.options,points:q.points,...(keys&&{correct:answers[i].get('correct')})};
    });
  };
  const result=a=>({status:a.status,revision:a.revision,
    startedAt:a.startedAt.toMillis(),completedAt:a.completedAt?.toMillis()??null,
    score:a.score??null,answers:a.answers});
  if (op==='quizDetail') {
    const base={title:row.title,status:row.status,revision:row.revision,instructions:row.instructions,
      count:row.count,maximum:row.maximum};
    if (!teacher) {
      if (d.after!==null) deny();
      return {...base,attempt:saved?result(saved):null,
        questions:open&&!ctx.archived&&saved?.status==='started'?await questions(false):[]};
    }
    const {docs,next}=await page(tx,attempts,d.after,true);
    return {...base,questions:await questions(true),next,rows:docs.map(doc=>{
      const a=checked(doc);
      if (a.studentUid!==doc.id||a.quizId!==ref.id) deny();
      return {name:a.displayName,...result(a)};
    })};
  }
  if (teacher) deny();
  if (!open) conflict();
  if (op==='startQuiz') {
    if (saved) {
      if (saved.status!=='started') conflict();
      return {};
    }
    tx.create(own,{...entry(),quizId:ref.id,studentUid:uid,memberId:member.memberId,
      quizRevision:row.revision,displayName:member.displayName,status:'started',startedAt:now(),
      answers:Array(row.count).fill(null)});
    events.record(ctx,'quiz_attempted',own.path);
    return {};
  }
  if (!saved||saved.status!=='started'||saved.revision!==d.attemptRevision||
      saved.quizRevision!==row.revision) conflict();
  const finish=op==='finishQuiz';
  const qs=await questions(finish);
  const answers=d.answers;
  if (!Array.isArray(answers)||answers.length!==qs.length||
      answers.some((a,i)=>!(a===null&&!finish)&&
        (!Number.isSafeInteger(a)||a<0||a>=qs[i].options.length))) invalid();
  const changes={answers,revision:saved.revision+1,updatedAt:now()};
  if (finish) {
    const score=qs.reduce((n,q,i)=>n+(q.correct===answers[i]?q.points:0),0);
    Object.assign(changes,{score,status:'completed',completedAt:now()});
    events.record(ctx,'quiz_completed',own.path);
    audit(room.id,{itemId:ref.id,memberId:member.memberId});
  }
  tx.update(own,changes);
  return {};
}
module.exports={operations,execute};
