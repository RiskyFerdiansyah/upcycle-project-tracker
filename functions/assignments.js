'use strict';

const { FieldPath, Timestamp } = require('firebase-admin/firestore');
const submissions = require('./submissions');
const academic = require('./academic_publication');
const item = ['classId', 'assignmentId'];
const change = [...item, 'revision'];
const operations = {
  ...submissions.operations,
  assignments: ['classId', 'role', 'after'],
  assignment: [...item, 'role'],
  createAssignment: ['classId', 'requestId', 'brief'],
  editAssignment: [...change, 'brief'],
  publishAssignment: change, closeAssignment: change,
  projectState: ['projectId'],
  withdrawProjectConsent: ['projectId', 'version', 'decisionRevision'],
  candidates: [...item, 'role', 'cursor'],
  linkProject: [...change, 'role', 'projectId', 'projectRevision'],
};
const positive = n => Number.isSafeInteger(n) && n > 0;
const ownKey = (id, uid) => typeof id === 'string' && id.startsWith(uid + '~') &&
  /^[a-zA-Z0-9_-]{1,128}$/.test(id.slice(uid.length + 1));
const matches = (type, origin) => ['original', 'remake'].includes(origin) &&
  (type === 'open' || type === origin);
const clean = (s, limit) => typeof s === 'string' && s.trim() === s && s.length &&
  [...s].length <= limit && !/[\u0000-\u0009\u000b-\u001f\u007f\u202a-\u202e\u2066-\u2069]/u.test(s);
const lines = a => Array.isArray(a) && a.length > 0 && a.length <= 8 &&
  a.every(s => clean(s, 200) && !s.includes('\n')) && new Set(a).size === a.length;

function parseBrief({ data: { brief: b }, hasKeys, reject }) {
  if (!hasKeys(b, ['title', 'type', 'instructions', 'objectives', 'deadline', 'rubric', 'submissionRequirements']) ||
      !clean(b.title, 100) || b.title.includes('\n') || !clean(b.instructions, 2400) ||
      !['original', 'remake', 'open'].includes(b.type) || !lines(b.objectives) || !lines(b.rubric) ||
      !hasKeys(b.submissionRequirements, ['instructions']) || !clean(b.submissionRequirements.instructions, 800) ||
      !positive(b.deadline) || b.deadline <= Date.now() || b.deadline >= 253402300800000) {
    reject('invalid-argument', 'Check the assignment brief and deadline.');
  }
  return { title: b.title, type: b.type, instructions: b.instructions, objectives: b.objectives,
    deadline: Timestamp.fromMillis(b.deadline), rubric: b.rubric, submissionRequirements: b.submissionRequirements };
}

function projectSummary(doc) {
  const p = doc.data();
  return { id: doc.id, title: p.title, origin: p.origin, revision: p.revision, progress: p.progressStatus };
}

async function execute(ctx) {
  const { db, tx, data, uid, deny, conflict, readClass, reject, metadata, hash, now, page,
    signal, access, mutableProject, editableRemake } = ctx;
  const { operation: op, classId, assignmentId, role = 'educator' } = data;
  const unavailable = () => reject('failed-precondition', 'Assignment unavailable.', 'assignment-closed');
  const projects = db.collection('projects'), pins = db.collection('education_projects');
  const eligible = p => p?.ownerUid === uid && positive(p.revision) &&
    (mutableProject(p) || editableRemake(p));
  if (op === 'projectState' || op === 'withdrawProjectConsent') {
    if (!ownKey(data.projectId, uid)) deny();
    return academic.projectState(ctx, (await tx.get(pins.doc(data.projectId))).data());
  }
  const room = db.collection('classes').doc(classId);
  const current = await readClass(room, role);
  const student = role === 'student';
  const assignments = room.collection('assignments');
  const authorized = a => a?.schemaVersion === 1 && a.classId === room.id &&
    (student ? a.visible === true && ['published', 'closed'].includes(a.status)
      : a.creatorUid === uid && ['draft', 'published', 'closed'].includes(a.status));
  const summary = doc => {
    const a = doc.data();
    if (!authorized(a)) deny();
    return { id: doc.id, title: a.title, type: a.type, deadline: a.deadline.toMillis(),
      status: a.status, revision: a.revision };
  };
  if (op === 'assignments') {
    const query = student ? assignments.where('visible', '==', true) : assignments;
    const { docs, next } = await page(tx, query, data.after);
    return { rows: docs.map(summary), next, name: current.name, archived: current.status === 'archived' };
  }
  if (op === 'createAssignment') {
    if (current.status !== 'active') unavailable();
    const receipt = db.collection('education_commands').doc(hash(uid + ':' + data.requestId));
    const prior = (await tx.get(receipt)).data();
    const input = hash(JSON.stringify(data.brief));
    if (prior) {
      if (prior.action !== op || prior.classId !== classId || prior.input !== input) conflict();
      return { id: prior.id };
    }
    const ref = assignments.doc();
    tx.create(ref, { ...metadata(), ...parseBrief(ctx), classId, creatorUid: uid,
      status: 'draft', revision: 1, visible: false });
    tx.create(receipt, { ...metadata(), classId, action: op, input, id: ref.id });
    signal(access);
    return { id: ref.id };
  }
  const ref = assignments.doc(assignmentId);
  const doc = await tx.get(ref);
  const brief = summary(doc), a = doc.data();
  const published = a.status === 'published';
  const open = published && current.status === 'active' && brief.deadline > Date.now();
  const link = ref.collection('work').doc(uid);
  const head = ref.collection('submissions').doc(uid);
  const loadWork = async () => {
    const w = (await tx.get(link)).data();
    if (!w) return null;
    if (!ownKey(w.projectId, uid) || w.studentUid !== uid || w.classId !== classId ||
        w.assignmentId !== assignmentId) deny();
    const [source, pin] = await tx.getAll(projects.doc(w.projectId), pins.doc(w.projectId));
    const p = source.data();
    if (!eligible(p) || !matches(a.type, p.origin) || pin.get('studentUid') !== uid ||
        pin.get('assignmentId') !== assignmentId || pin.get('classId') !== classId) deny();
    return source;
  };
  if (op === 'assignment') {
    const result = { ...brief, instructions: a.instructions, objectives: a.objectives, rubric: a.rubric,
      requirements: a.submissionRequirements.instructions, open, archived: current.status === 'archived',
      className: current.name };
    if (student) {
      const source = await loadWork();
      const h = (await tx.get(head)).data();
      if (h && (!source || h.projectId !== source.id || h.studentUid !== uid ||
          h.classId !== classId || h.assignmentId !== assignmentId)) deny();
      result.work = source ? projectSummary(source) : null;
      result.latestVersion = h?.latestVersion ?? 0;
      result.submissionStatus = h?.status ?? null;
    }
    return result;
  }
  if (Object.hasOwn(submissions.operations, op)) {
    return submissions.execute({ ...ctx, room, current, ref, a, loadWork, head, open });
  }
  if ('revision' in data && data.revision !== a.revision) conflict();
  if (current.status !== 'active') unavailable();
  if (!student) {
    let changes;
    if (op === 'editAssignment' && a.status === 'draft') changes = parseBrief(ctx);
    else if (op === 'publishAssignment' && a.status === 'draft' && brief.deadline > Date.now()) {
      changes = { status: 'published', visible: true, publishedAt: now() };
    } else if (op === 'closeAssignment' && published) changes = { status: 'closed', closedAt: now() };
    else unavailable();
    tx.update(ref, { ...changes, revision: a.revision + 1, updatedAt: now() });
    signal(access);
    return {};
  }
  if (!open) unavailable();
  if (op === 'candidates') {
    let q = projects.where('ownerUid', '==', uid).orderBy(FieldPath.documentId());
    if (data.cursor !== null) {
      if (!ownKey(data.cursor, uid)) deny();
      q = q.startAfter(data.cursor);
    }
    const list = await tx.get(q.limit(13));
    const docs = list.docs.slice(0, 12);
    const rows = [];
    for (const d of docs) {
      if (!ownKey(d.id, uid) || !eligible(d.data()) || !matches(a.type, d.get('origin'))) continue;
      const guards = await tx.getAll(pins.doc(d.id), db.collection('publication_links').doc(d.id));
      if (!guards.some(g => g.exists)) rows.push(projectSummary(d));
    }
    return { rows, next: list.size > 12 ? docs.at(-1).id : null };
  }
  if (op !== 'linkProject' || !ownKey(data.projectId, uid)) deny();
  const pid = data.projectId;
  const [source, pin, prior, publicLink] = await tx.getAll(projects.doc(pid), pins.doc(pid), link,
    db.collection('publication_links').doc(pid));
  if (!eligible(source.data()) || !matches(a.type, source.get('origin')) || publicLink.exists) deny();
  if (source.get('revision') !== data.projectRevision) conflict();
  if (pin.exists || prior.exists) {
    if (prior.get('projectId') === pid && pin.get('classId') === classId &&
        pin.get('assignmentId') === assignmentId && pin.get('studentUid') === uid) return {};
    conflict();
  }
  const binding = { ...metadata(), classId, assignmentId, studentUid: uid, projectId: pid };
  tx.create(pin.ref, binding);
  tx.create(link, binding);
  signal(access);
  return {};
}
module.exports = { operations, execute };
