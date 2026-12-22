import { send } from './education_fixtures.mjs';
import { setup, publish, teacher, project, item, linkData } from './assignment_fixtures.mjs';

export const marks = { feedback:'Excellent use of the tin. Reinforce the base.',
  scores:[{points:3,maximum:5},{points:5,maximum:5}] };

export async function submitted(origin='original', draft=false) {
  const g = await setup();
  const { student, owner, classId } = g;
  const key = await publish(owner, classId, origin);
  const p = await project(student, origin, draft);
  await send(student, 'linkProject',linkData(key,p));
  const attempt={...key,revision:2,projectRevision:1,expectedVersion:0};
  const { digest }=await send(student,'previewSubmission',attempt);
  await send(student,'submit',{...attempt,digest});
  const staff=teacher(classId,key.assignmentId);
  const target=(await send(owner,'submissions',{...staff,after:null})).rows[0].id;
  const read={...key,target:null,version:1}, view={...staff,target,version:1};
  const change={revision:2,projectRevision:1};
  const head=item(key).collection('submissions').doc(student.uid);
  return {...g,head,key,p,attempt,read,view,teach:{...view,...change},learn:{...read,...change}};
}
import { randomUUID } from 'node:crypto';
import { createRequire } from 'node:module';
import { call, ok } from './publication_fixtures.mjs';
const sharp = createRequire(new URL('../functions/index.js', import.meta.url))('sharp');
export const previewInput=g=>({operation:'preview',projectId:g.p.id,revision:1,
  categoryId:'Garden',difficulty:'Easy',cover:true,result:true});
export async function photos(g){
  const source={projectId:g.p.id,revision:1};
  for(const [i,slot] of ['cover','result'].entries()){
    const bytes=await sharp({create:{width:400,height:300,channels:3,
      background:i?'#67998b':'#345441'}}).jpeg().toBuffer();
    const {pending}=ok(await call(g.student.token,{...source,operation:'uploadPhoto',slot,
      selectionRevision:i*2,contentType:'image/jpeg',ticket:randomUUID(),bytes:bytes.toString('base64')}));
    ok(await call(g.student.token,{...source,operation:'selectPhoto',slot,
      selectionRevision:i*2+1,ticket:pending.ticket}));
  }
}
export async function publication(g){
  const input=previewInput(g);
  const {preview,publicationRevision}=ok(await call(g.student.token,input));
  return {...input,operation:'publish',requestId:randomUUID(),preview,publicationRevision,consent:preview};
}
