'use strict';

const { getAuth } = require('firebase-admin/auth');
const positive = n => Number.isSafeInteger(n) && n > 0;
const same = (doc, fields) => doc && Object.keys(fields).every(k => doc[k] === fields[k]);

// Called with a server-owned pin, never a class or learner supplied by a publisher.
async function records(ctx, pin) {
  const { tx, db, deny } = ctx;
  const { classId, assignmentId, studentUid, projectId } = pin;
  const room = db.collection('classes').doc(classId);
  const assignment = room.collection('assignments').doc(assignmentId);
  const head = assignment.collection('submissions').doc(studentUid);
  const fields = { schemaVersion: 1, classId, assignmentId, studentUid, projectId };
  const [h, work] = await tx.getAll(head, assignment.collection('work').doc(studentUid));
  if (!same(pin, fields) || !same(work.data(), fields)) deny();
  if (!h.exists) return null;
  if (!same(h.data(), fields) || !positive(h.get('latestVersion'))) deny();
  const version = h.get('latestVersion');
  const id = String(version);
  const [snapshot, approval] = await tx.getAll(head.collection('versions').doc(id),
    head.collection('publication_approvals').doc(id));
  const v = snapshot.data();
  if (!same(v, { ...fields, version, projectRevision: h.get('projectRevision') }) ||
      !positive(v.projectRevision) || !v.digest) deny();
  const binding = { ...fields, submissionVersion: version, projectRevision: v.projectRevision,
    digest: v.digest };
  const decision = approval.data();
  if (decision && (!same(decision, binding) || !positive(decision.revision))) deny();
  return { head, memberId: h.get('memberId'), status: h.get('status'), v, binding,
    room, assignment, approval: approval.ref, decision };
}

const consented = d => d?.approved === true && d.approvedAt && d.studentConsentAt && !d.revokedAt;

// Reused on approval, opt-in, publication preview and both publish transactions.
// Reconstruct the evidence from the working project and check it against the
// immutable bytes. A matching revision number alone is insufficient.
async function eligible(ctx, source, pin, requireConsent) {
  const { db, tx, deny, hash, active, authorizedMember, projectEvidence } = ctx;
  const { classId, studentUid, projectId } = pin;
  if (source.id !== projectId || source.get('ownerUid') !== studentUid ||
      source.get('origin') !== 'original' || source.get('progressStatus') !== 'completed') deny();
  const record = await records(ctx, pin);
  if (!record || record.status !== 'graded') deny();
  const { room, assignment, head, memberId, v, binding, decision } = record;
  if (source.get('revision') !== v.projectRevision || (requireConsent && !consented(decision))) deny();
  const [c, a, assessment] = await tx.getAll(room, assignment,
    head.collection('assessments').doc(String(v.version)));
  const educatorUid = c.get('ownerUid');
  if (!educatorUid || educatorUid === studentUid || c.get('schemaVersion') !== 1 ||
      c.get('status') !== 'active' || a.get('schemaVersion') !== 1 || a.get('visible') !== true ||
      a.get('classId') !== classId || a.get('creatorUid') !== educatorUid ||
      !['published', 'closed'].includes(a.get('status')) ||
      !same(assessment.data(), { ...binding, educatorUid, status: 'graded' }) ||
      !assessment.get('releasedAt') || (decision && decision.educatorUid !== educatorUid)) deny();
  for (const [id, role] of [[studentUid, 'student'], [educatorUid, 'educator']]) {
    const [member, grant, profile] = await tx.getAll(room.collection('members').doc(id),
      db.collection('education_access').doc(id), db.collection('users').doc(id));
    if (!authorizedMember(member.data(), id, classId, role) || !active(grant.data()) ||
        profile.get('accountStatus') !== 'active') deny();
    const account = await getAuth().getUser(id).catch(deny);
    if (account.disabled || (role === 'student' ? member.get('memberId') !== memberId :
      grant.get('educator') !== true || account.customClaims?.educatorVerified !== true)) deny();
  }
  const evidence = await projectEvidence(ctx, source);
  if (hash(JSON.stringify(evidence)) !== v.snapshot.hash ||
      hash(JSON.stringify([head.collection('versions').doc(String(v.version)).path,
        projectId, v.projectRevision, v.assignmentRevision, v.snapshot.hash])) !== v.digest) deny();
  return { ...binding, educatorUid, decisionRevision: decision?.revision ?? 0 };
}

async function revoke(ctx, ref, decision, educator) {
  const { tx, db, now, deny } = ctx;
  const link = await tx.get(db.collection('publication_links').doc(decision.projectId));
  if (link.exists && link.get('uid') !== decision.studentUid) deny();
  if (link.get('status') === 'published') {
    const head = await tx.get(db.collection('publications').doc(link.get('publicationId')));
    const { revision, version, sourceRevision } = link.data();
    if (sourceRevision !== decision.projectRevision ||
        !same(head.data(), { revision, version, status: 'published' })) deny();
    const archived = { status: 'archived', revision: revision + 1, updatedAt: now() };
    tx.update(link.ref, archived);
    tx.set(head.ref, { ...archived, version });
  }
  tx.update(ref, { revision: decision.revision + 1, approved: !educator,
    studentConsentAt: null, revokedAt: now(), updatedAt: now() });
}

// Narrow owner-only privacy control remains available after leaving a class.
// No roster, feedback or other academic record is returned through this path.
async function projectState(ctx, pin) {
  const { uid, data, audit, db, deny, conflict, signal, access } = ctx;
  const withdraw = data.operation === 'withdrawProjectConsent';
  if (!pin && !withdraw) return { linked: false };
  if (!pin || pin.studentUid !== uid || pin.projectId !== data.projectId) deny();
  const record = await records(ctx, pin);
  const d = record?.decision;
  if (withdraw) {
    if (!consented(d) || d.revision !== data.decisionRevision || d.submissionVersion !== data.version) conflict();
    await revoke(ctx, record.approval, d, false);
    audit(pin.classId, { ...record.binding, decisionRevision: d.revision + 1 });
    signal(access);
    signal(db.collection('education_access').doc(d.educatorUid));
    return {};
  }
  return { linked: true, permission: consented(d) ? { version: d.submissionVersion,
    projectRevision: d.projectRevision, decisionRevision: d.revision } : null };
}

module.exports = { eligible, revoke, projectState, consented };
