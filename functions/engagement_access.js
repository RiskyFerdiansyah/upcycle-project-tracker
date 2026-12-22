'use strict';

// Trusted server library. It is deliberately absent from the deployed Functions exports.
const { createHash } = require('node:crypto');
const { getApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore, Timestamp } = require('firebase-admin/firestore');
const { active, authorizedMember } = require('./education');
const { project, stamp } = require('./feature_snapshot');
const { featureSchemaVersion, localOnly, modelVersion } = require('./engagement_service');

const digest = values => createHash('sha256').update(JSON.stringify(values)).digest('hex');
const id = value => typeof value === 'string' && /^[A-Za-z0-9]{20}$/.test(value);
const deny = () => { throw Object.assign(new Error('Engagement access denied'), { code: 'permission-denied' }); };
const invalid = () => { throw Object.assign(new Error('Invalid engagement request'), { code: 'invalid-argument' }); };
const before = (a, b) => a.seconds < b.seconds ||
  (a.seconds === b.seconds && a.nanoseconds < b.nanoseconds);

function instant(pair) {
  if (!Array.isArray(pair) || pair.length !== 2 || !Number.isSafeInteger(pair[0]) ||
      pair[0] < 0 || pair[0] > 253402300799 || !Number.isInteger(pair[1]) ||
      pair[1] < 0 || pair[1] >= 1e9 || pair[1] % 1000 !== 0) invalid();
  return new Timestamp(...pair); // Firestore stores microseconds.
}

function selector(value, key) {
  if (!value || Object.getPrototypeOf(value) !== Object.prototype ||
      Object.keys(value).length !== 3 ||
      !['classId', 'memberId', key].every(k => Object.hasOwn(value, k)) ||
      !id(value.classId) || !id(value.memberId)) invalid();
  return { classId: value.classId, memberId: value.memberId };
}

async function authorizedClass(token, classId, work) {
  localOnly();
  if (!id(classId)) invalid();
  const app = getApp();
  if (app.options.projectId !== 'demo-upcycle' || typeof token !== 'string' || !token) deny();
  const auth = getAuth(app), db = getFirestore(app);
  return db.runTransaction(async tx => {
    // Recheck even on transaction retries, cached results and each page.
    localOnly();
    const actor = await auth.verifyIdToken(token, true).catch(deny);
    if (actor.educatorVerified !== true) deny();
    const educator = await auth.getUser(actor.uid).catch(deny);
    if (educator.disabled || educator.customClaims?.educatorVerified !== true) deny();
    const room = db.doc('classes/' + classId);
    const members = room.collection('members');
    const account = uid => [db.doc('users/' + uid), db.doc('education_access/' + uid)];
    const [profile, grant, course, staff] = await tx.getAll(...account(actor.uid),
      room, members.doc(actor.uid));
    if (profile.get('accountStatus') !== 'active' || !active(grant.data()) ||
        grant.get('educator') !== true || course.get('schemaVersion') !== 1 ||
        course.get('status') !== 'active' || course.get('ownerUid') !== actor.uid ||
        !authorizedMember(staff.data(), actor.uid, classId, 'educator')) deny();
    async function learnerScope(doc, readTime) {
      const member = doc.data(), subjectUid = doc.id;
      if (subjectUid === actor.uid || !/^[A-Za-z0-9_-]{1,128}$/.test(subjectUid) ||
          !id(member.memberId) || !authorizedMember(member, subjectUid, classId, 'student') ||
          !stamp(member.joinedAt)) deny();
      const [learner, access] = await tx.getAll(...account(subjectUid));
      if (learner.get('accountStatus') !== 'active' || !active(access.data()) ||
          (await auth.getUser(subjectUid).catch(deny)).disabled) deny();
      return { db, tx, classId, subjectUid, memberId: member.memberId, member, readTime,
        className: course.get('name') };
    }
    return work({ tx, members, course, learnerScope });
  });
}

async function authorized(token, { classId, memberId }, work) {
  if (!id(memberId)) invalid();
  return authorizedClass(token, classId, async ({ tx, members, learnerScope }) => {
    const matches = await tx.get(members.where('memberId', '==', memberId).limit(2));
    if (matches.size !== 1) deny();
    return work(await learnerScope(matches.docs[0], matches.readTime));
  });
}

function jobFor(scope, end) {
  const { classId, subjectUid, memberId, member, readTime } = scope;
  if (!before(member.joinedAt, end) || before(readTime, end)) invalid();
  const windowStart = stamp(member.joinedAt), windowEnd = stamp(end);
  const requestId = digest([1, classId, memberId, subjectUid, windowStart,
    windowEnd, featureSchemaVersion, modelVersion]);
  return { classId, memberId, windowStart, windowEnd, requestId };
}

async function snapshot(scope, job) {
  const { db, tx, member, subjectUid, classId } = scope;
  const query = await tx.get(db.collection('activity_logs').where('subjectUid', '==', subjectUid)
    .where('classId', '==', classId).limit(201));
  const marker = stamp(member.eventCoverageV1);
  const featureRef = digest([job.requestId, marker, query.docs.map(doc => [doc.id, stamp(doc.updateTime)])]);
  return { featureRef, input: { subject: subjectUid, class_id: classId, rows: project(query),
    coverage_from: marker, start: job.windowStart, end: job.windowEnd, snapshot: stamp(query.readTime) } };
}

module.exports = { selector, instant, authorizedClass, authorized, jobFor, snapshot, before, invalid, deny };
