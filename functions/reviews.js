'use strict';

const { getAuth } = require('firebase-admin/auth');
const academic = require('./academic_publication');
const target = ['classId', 'assignmentId', 'role', 'target', 'version', 'projectRevision', 'revision'];
const permission = [...target, 'decisionRevision'];
const operations = {
  approvePublication: permission, revokeApproval: permission,
  consentPublication: permission, withdrawConsent: permission,
  assess: [...target, 'feedback', 'scores'],
  requestRevision: [...target, 'feedback'],
};
const positive = n => Number.isSafeInteger(n) && n > 0;
const matches = (record, binding) => record && Object.keys(binding).every(k => record[k] === binding[k]);

function bindingFor(a, head, version) {
  return { schemaVersion: 1, classId: head.classId, assignmentId: head.assignmentId,
    studentUid: head.studentUid, educatorUid: a.creatorUid, projectId: head.projectId,
    projectRevision: version.projectRevision, submissionVersion: version.version, digest: version.digest };
}

// A legacy status flag alone must never authorize another submission.
async function requireReturn({ tx, a, deny }, head, previous) {
  const id = String(previous.latestVersion);
  const [saved, assessment] = await tx.getAll(head.collection('versions').doc(id),
    head.collection('assessments').doc(id));
  const v = saved.data();
  if (!v?.digest || v.version !== previous.latestVersion ||
      v.projectRevision !== previous.projectRevision || !assessment.get('releasedAt') ||
      !matches(assessment.data(), { ...bindingFor(a, previous, v),
        status: 'revision_required' })) deny();
}

function release(ctx, ref, binding) {
  const { data, tx, now, selected, a, open, invalid, conflict } = ctx;
  const revision = data.operation === 'requestRevision';
  const feedback = data.feedback;
  if (typeof feedback !== 'string' || !feedback || feedback.trim() !== feedback ||
      [...feedback].length > 2000 ||
      /[\u0000-\u0009\u000b-\u001f\u007f\u202a-\u202e\u2066-\u2069]/u.test(feedback)) invalid();
  if (revision && (!open || a.deadline.toMillis() <= Date.now())) conflict();
  // Local OPEN-010 trial. The educator supplies both numbers. No pass
  // threshold, automated grade or implicit publication decision.
  const rubricScores = revision ? [] : data.scores;
  if (!revision && (!Array.isArray(rubricScores) || !rubricScores.length ||
      rubricScores.length !== a.rubric.length || rubricScores.some(s =>
        !ctx.hasKeys(s, ['points', 'maximum']) || !positive(s.maximum) || s.maximum > 100 ||
        !Number.isSafeInteger(s.points) || s.points < 0 || s.points > s.maximum))) invalid();
  const status = revision ? 'revision_required' : 'graded';
  tx.create(ref, { ...binding, status, feedback, rubricScores, releasedAt: now(),
    ...(!revision && { grade: {
      points: rubricScores.reduce((n, s) => n + s.points, 0),
      maximum: rubricScores.reduce((n, s) => n + s.maximum, 0),
    } }) });
  tx.update(selected.ref, { status, updatedAt: now() });
}

async function execute(ctx) {
  const { data, v, h, selected, a, current, tx, room, db, signal, audit, deny,
    conflict, active, authorizedMember } = ctx;
  const { operation: op, classId, assignmentId, role } = data;
  const student = role === 'student';
  const binding = bindingFor(a, h, v);
  const ref = selected.ref.collection('assessments').doc(String(v.version));
  const result = (await tx.get(ref)).data();
  if (result && (!matches(result, binding) ||
      !result.releasedAt || !['graded', 'revision_required'].includes(result.status))) deny();
  const latest = h.latestVersion === v.version && h.projectRevision === v.projectRevision;
  const live = latest && current.status === 'active';
  const approval = selected.ref.collection('publication_approvals').doc(String(v.version));
  const decision = (await tx.get(approval)).data();
  if (decision && (!matches(decision, binding) ||
      !positive(decision.revision))) deny();
  const canShare = live && result?.status === 'graded' && ctx.evidence.progress === 'completed' &&
    ctx.evidence.origin === 'original';
  if (op === 'snapshot') {
    return {
      permission: { eligible: canShare, approved: decision?.approved === true,
        consented: !!academic.consented(decision), revision: decision?.revision ?? 0 },
      canAssess: live && !student && h.status === 'submitted' && !result,
      assessment: result ? { status: result.status, feedback: result.feedback,
        scores: result.rubricScores, grade: result.grade ?? null,
        releasedAt: result.releasedAt.toMillis() } : null,
    };
  }
  if (student !== ['consentPublication', 'withdrawConsent'].includes(op)) deny();
  if (!positive(data.projectRevision)) ctx.invalid();
  if (!latest || data.projectRevision !== v.projectRevision || a.revision !== data.revision) conflict();
  const learner = db.collection('education_access').doc(selected.id);
  const staff = db.collection('education_access').doc(a.creatorUid);
  if (op !== 'assess' && op !== 'requestRevision') {
    const revision = decision?.revision ?? 0;
    if (data.decisionRevision !== revision) conflict();
    if (op === 'withdrawConsent' || op === 'revokeApproval') {
      if (!decision?.approved || (student && !academic.consented(decision))) conflict();
      await academic.revoke(ctx, approval, decision, !student);
    } else {
      if (!canShare || (student ? !decision?.approved || academic.consented(decision) : decision?.approved)) conflict();
      const [source, pin] = await tx.getAll(db.collection('projects').doc(v.projectId),
        db.collection('education_projects').doc(v.projectId));
      if (pin.get('classId') !== classId || pin.get('assignmentId') !== assignmentId ||
          pin.get('studentUid') !== selected.id) deny();
      await academic.eligible(ctx, source, pin.data(), false);
      tx.set(approval, { ...binding, revision: revision + 1, approved: true,
        approvedAt: student ? decision.approvedAt : ctx.now(),
        studentConsentAt: student ? ctx.now() : null, revokedAt: null, updatedAt: ctx.now() });
    }
    audit(classId, { ...binding, decisionRevision: revision + 1 });
  } else {
    if (!live || h.status !== 'submitted' || result) conflict();
    const [member, grant, profile] = await tx.getAll(room.collection('members').doc(selected.id),
      learner, db.collection('users').doc(selected.id));
    if (!authorizedMember(member.data(), selected.id, classId, 'student') ||
        member.get('memberId') !== h.memberId || !active(grant.data()) ||
        profile.get('accountStatus') !== 'active' || (await getAuth().getUser(selected.id).catch(deny)).disabled) deny();
    await require('./notifications').deliver(ctx, selected.id, v.version);
    release(ctx, ref, binding);
    audit(classId, binding);
  }
  signal(learner);
  signal(staff);
}

module.exports = { operations, execute, requireReturn };
