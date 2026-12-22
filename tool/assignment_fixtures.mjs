import { randomUUID } from 'node:crypto';
import { db } from './publication_fixtures.mjs';
import { fixture, create, code, join, send } from './education_fixtures.mjs';

export const brief = (type = 'original') => ({
  title: 'Tin planter', type, instructions: 'Reuse a clean tin to make a planter.',
  objectives: ['Divert a tin from waste'], deadline: Date.now() + 86400000,
  rubric: ['Stable base', 'Effective reuse'], submissionRequirements: { instructions: 'Describe each step.' },
});
export const teacher = (classId, assignmentId) => ({ classId, assignmentId, role: 'educator' });
export const learner = (classId, assignmentId) => ({ classId, assignmentId, role: 'student' });
export const setup = async () => {
  const owner = await fixture('Aina Noor', true), student = await fixture('Sam Lee');
  const classId = await create(owner, 'Garden studio');
  const group = await code(owner, classId);
  await join(student, group);
  return { owner, student, classId, group };
};
export async function publish(owner, classId, type) {
  const { id: assignmentId } = await send(owner, 'createAssignment',
    { classId, requestId: randomUUID(), brief: brief(type) });
  await send(owner, 'publishAssignment', { classId, assignmentId, revision: 1 });
  return learner(classId, assignmentId);
}
export async function project(who, origin = 'original', draft = false) {
  const id = who.uid + '~' + randomUUID();
  const remake = origin === 'remake';
  const p = db.collection('projects').doc(id);
  const step = { title: 'Prepare tin', instruction: 'Wash the empty tin.' };
  const versioned = { structureCount: 1, structureVersion: 2, structureHasChecks: !draft };
  const legacy = { materials: [{ name: 'Tin', quantity: 1, unit: 'can' }], tools: [],
    tutorial: { order: ['one'], required: ['one'], checked: draft ? [] : ['one'], steps: { one: step } } };
  const source = { publicationId: db.collection('publications').doc().id,
    creatorId: 'a'.repeat(64), creatorName: 'Source author', title: 'Reuse a tin', version: 1 };
  await p.create({ schemaVersion: 1, ownerUid: who.uid, origin, title: 'Herb pot', description: 'Make a planter.',
    createdAt: new Date(), updatedAt: new Date(), revision: 1, totalSteps: 1, completedSteps: draft ? 0 : 1,
    progressStatus: draft ? 'not_started' : 'completed', ...(remake ? { ...versioned, source, documentationEnabled: true } : legacy) });
  if (remake) await p.collection('project_content').doc('steps~one').create({
    ...step, kind: 'steps', position: 0, id: 'one', isRequired: true, isChecked: !draft });
  return p;
}
export const linkData = (key, p) => ({ ...key, revision: 2, projectId: p.id, projectRevision: 1 });
export const item = key => db.doc('classes/' + key.classId + '/assignments/' + key.assignmentId);
