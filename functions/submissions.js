'use strict';

const { Timestamp } = require('firebase-admin/firestore');
const reviews = require('./reviews');
const events = require('./learning_events');
const item = ['classId', 'assignmentId', 'role'];
const attempt = [...item, 'revision', 'projectRevision', 'expectedVersion'];
const operations = {
  ...reviews.operations,
  previewSubmission: attempt, submit: [...attempt, 'digest'],
  submissions: [...item, 'after'], history: [...item, 'target', 'before'],
  snapshot: [...item, 'target', 'version'],
};
const partBytes = 192 * 1024;
const maxParts = 12;
const positive = v => Number.isSafeInteger(v) && v > 0;
const receipt = v => ({ version: v.version, projectRevision: v.projectRevision,
  submittedAt: v.submittedAt.toMillis() });

// The assignment brief is frozen on publication. Only project fields shown in
// preview cross the boundary. Never include owner fields, private logs or media.
async function projectEvidence(ctx, source) {
  const p = source.data();
  const { content } = await ctx.loadContent(ctx.tx, source.ref, p);
  return {
    title: p.title, description: p.description, origin: p.origin, progress: p.progressStatus,
    ...(p.origin === 'remake' ? { source: { publicationId: p.source.publicationId,
      version: p.source.version, title: p.source.title, creatorId: p.source.creatorId,
      creatorName: p.source.creatorName } } : {}),
    materials: content.materials.map(({name,quantity,unit}) => ({name,quantity,unit})),
    tools: content.tools.map(({name}) => name),
    steps: content.steps.map(({title,instruction,isRequired,isChecked}) =>
      ({title,instruction,isRequired,isChecked})),
  };
}

async function execute(ctx) {
  const { tx, data, uid, room, ref, a, current, head, open, loadWork, hash, signal,
    access, now, metadata, conflict, deny, reject, page, authorizedMember } = ctx;
  const { operation: op, role, classId, assignmentId, target } = data;
  const student = role === 'student';
  const invalid = () => reject('invalid-argument', 'Invalid submission command.');
  const unavailable = () => reject('failed-precondition', 'Submission unavailable.', 'submission-unavailable');
  const heads = ref.collection('submissions');
  const validHead = d => {
    const h = d.data();
    if (!h || h.schemaVersion !== 1 || h.classId !== classId || h.assignmentId !== assignmentId ||
        h.studentUid !== d.id || !positive(h.latestVersion) || !/^[a-zA-Z0-9]{20}$/.test(h.memberId)) deny();
    return h;
  };
  if (a.status === 'draft') deny();
  if (op === 'submissions') {
    if (student) deny();
    const { docs, next } = await page(tx, heads, data.after, true);
    return { next, rows: docs.map(doc => {
      const h = validHead(doc);
      return { name: h.displayName, id: h.memberId, latestVersion: h.latestVersion, status: h.status };
    }) };
  }
  if (op === 'history' || op === 'snapshot' || Object.hasOwn(reviews.operations, op)) {
    let selected;
    if (student) {
      if (target !== null) deny();
      selected = await tx.get(head);
    } else {
      if (typeof target !== 'string' || !/^[a-zA-Z0-9]{20}$/.test(target)) invalid();
      const found = await tx.get(heads.where('memberId', '==', target).limit(2));
      if (found.size !== 1) deny();
      selected = found.docs[0];
    }
    const h = validHead(selected);
    const versions = selected.ref.collection('versions');
    const checked = doc => {
      const v = doc.data();
      if (!v || v.schemaVersion !== 1 || v.studentUid !== selected.id || v.assignmentId !== assignmentId ||
          v.classId !== classId || v.projectId !== h.projectId || !positive(v.version) ||
          String(v.version) !== doc.id || v.version > h.latestVersion) deny();
      return v;
    };
    if (op === 'history') {
      let query = versions.orderBy('version', 'desc');
      if (data.before !== null) {
        if (!positive(data.before)) invalid();
        query = query.startAfter(data.before);
      }
      const list = await tx.get(query.limit(13));
      const rows = list.docs.slice(0, 12).map(d => receipt(checked(d)));
      return { rows, next: list.size > 12 ? rows.at(-1).version : null };
    }
    if (!positive(data.version)) invalid();
    const vref = versions.doc(String(data.version));
    const v = checked(await tx.get(vref));
    if (!positive(v.snapshot.parts) || v.snapshot.parts > maxParts) unavailable();
    const docs = await tx.getAll(...Array.from({length:v.snapshot.parts}, (_,i) =>
      vref.collection('parts').doc(String(i))));
    if (docs.some(d => !Buffer.isBuffer(d.get('bytes')))) unavailable();
    const bytes = Buffer.concat(docs.map(d => d.get('bytes')));
    if (hash(bytes) !== v.snapshot.hash || hash(JSON.stringify([vref.path, v.projectId,
        v.projectRevision, v.assignmentRevision, v.snapshot.hash])) !== v.digest) unavailable();
    const evidence = JSON.parse(bytes.toString('utf8'));
    const review = await reviews.execute({ ...ctx, selected, h, v, evidence, invalid, projectEvidence });
    return op === 'snapshot' ? { ...receipt(v), evidence, review } : {};
  }

  if (!student) deny();
  const { expectedVersion, projectRevision, digest } = data;
  if (!Number.isSafeInteger(expectedVersion) || expectedVersion < 0 || !positive(projectRevision) ||
      (op === 'submit' && (typeof digest !== 'string' || !/^[0-9a-f]{64}$/.test(digest)))) invalid();
  const stored = await tx.get(head);
  const previous = stored.exists ? validHead(stored) : null;
  const version = expectedVersion + 1;
  const versionRef = head.collection('versions').doc(String(version));
  // A lost response can be reconciled without recreating evidence or an event.
  if (op === 'submit' && previous?.latestVersion === version) {
    const saved = (await tx.get(versionRef)).data();
    if (saved?.digest === digest && saved.projectRevision === projectRevision &&
        saved.assignmentRevision === data.revision && saved.studentUid === uid &&
        saved.classId === classId && saved.assignmentId === assignmentId) return receipt(saved);
    conflict();
  }
  if (a.revision !== data.revision || (previous?.latestVersion ?? 0) !== expectedVersion) conflict();
  if (!open || current.status !== 'active') unavailable();
  const source = await loadWork();
  if (!source || (previous && (previous.projectId !== source.id ||
      previous.status !== 'revision_required' || projectRevision <= previous.projectRevision))) unavailable();
  if (source.get('revision') !== projectRevision) conflict();
  const member = (await tx.get(room.collection('members').doc(uid))).data();
  if (!authorizedMember(member, uid, classId, 'student') ||
      (previous && previous.memberId !== member.memberId)) deny();
  if (previous) await reviews.requireReturn(ctx, head, previous);
  const evidence = await projectEvidence(ctx, source);
  const bytes = Buffer.from(JSON.stringify(evidence));
  const parts = Math.ceil(bytes.length / partBytes);
  if (parts > maxParts) unavailable();
  const snapshot = { parts, hash: hash(bytes) };
  const fingerprint = hash(JSON.stringify([versionRef.path, source.id, projectRevision, a.revision, snapshot.hash]));
  if (op === 'previewSubmission') return { digest: fingerprint, evidence, version, projectRevision };
  if (digest !== fingerprint) conflict();
  await require('./notifications').deliver(ctx, uid, version);
  const submittedAt = Timestamp.now();
  if (a.deadline.toMillis() <= submittedAt.toMillis()) unavailable();
  const binding = { studentUid: uid, assignmentId, classId, projectId: source.id, projectRevision };
  const v = { ...binding, version, assignmentRevision: a.revision, submittedAt,
    schemaVersion: 1, createdAt: now(), snapshot, digest };
  tx.create(versionRef, v);
  for (let i = 0; i < parts; i++) {
    tx.create(versionRef.collection('parts').doc(String(i)), {
      bytes: bytes.subarray(i * partBytes, (i + 1) * partBytes),
    });
  }
  const change = { ...binding, status: 'submitted', latestVersion: version,
    memberId: member.memberId, displayName: member.displayName, updatedAt: now() };
  if (previous) tx.update(head, change);
  else tx.create(head, { ...metadata(), ...change });
  events.record(ctx,'assignment_submitted',versionRef.path,uid,submittedAt);
  signal(access);
  signal(ctx.db.collection('education_access').doc(a.creatorUid));
  return receipt(v);
}

module.exports = { operations, execute, projectEvidence };
