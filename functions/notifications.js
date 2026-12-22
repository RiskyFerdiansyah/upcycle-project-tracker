'use strict';

const { getAuth } = require('firebase-admin/auth');
const { FieldValue, Timestamp } = require('firebase-admin/firestore');

// Local in-app delivery only. No device tokens, push transport or free-text payload.
const options = ['like', 'comment', 'follow', 'submission', 'review', 'showDetails'];
const settings = user => user.collection('settings').doc('notifications');
const valid = data => options.every(key => typeof data[key] === 'boolean') &&
  Number.isSafeInteger(data.revision) && data.revision >= 0;
const project = data => Object.fromEntries([...options, 'revision'].map(k => [k, data[k]]));

async function preferences(tx, user) {
  const doc = await tx.get(settings(user));
  if (!doc.exists) return { revision: 0, ...Object.fromEntries(options.map(k => [k, true])) };
  const row = doc.data();
  // Never silently re-enable muted notifications on corrupt data.
  return row.schemaVersion === 1 && valid(row) ? project(row) : null;
}

async function configure({ tx, user, data }, conflict) {
  const saved = await preferences(tx, user);
  if (!saved) conflict();
  if (data.operation === 'notificationPreferences') return saved;
  if (saved.revision !== data.revision) conflict();
  tx.set(settings(user), { ...project(data), revision: saved.revision + 1,
    schemaVersion: 1, updatedAt: FieldValue.serverTimestamp() });
  return {};
}

async function enabled(tx, user, kind) {
  if ((await tx.get(user)).get('accountStatus') !== 'active' ||
      !(await preferences(tx, user))?.[kind]) return false;
  const account = await getAuth().getUser(user.id).catch(error => {
    if (error.code === 'auth/user-not-found') return null;
    throw error;
  });
  return account && !account.disabled &&
    (kind !== 'submission' || account.customClaims?.educatorVerified === true);
}

const inbox = (user, role) => user.collection(role === 'educator'
  ? 'teaching_notifications' : 'learning_notifications');
const id = s => typeof s === 'string' && /^[A-Za-z0-9]{20}$/.test(s);

// Called after the source command validates its evidence and before its first
// write. The same transaction commits both records or neither.
async function deliver(ctx, studentUid, version) {
  const { tx, db, uid, room, a, data, authorizedMember, active, now } = ctx;
  const staff = data.operation === 'submit';
  const recipient = staff ? a.creatorUid : studentUid;
  const role = staff ? 'educator' : 'student';
  const kind = staff ? 'submission' : 'review';
  if (recipient === uid) return;
  const user = db.collection('users').doc(recipient);
  const [record, member, access] = await tx.getAll(room, room.collection('members').doc(recipient),
    db.collection('education_access').doc(recipient));
  if (record.get('ownerUid') !== a.creatorUid || record.get('status') !== 'active' ||
      !authorizedMember(member.data(), recipient, room.id, role) || !active(access.data()) ||
      (staff && !access.get('educator')) || !await enabled(tx, user, kind)) return;
  tx.create(inbox(user, role).doc(), { schemaVersion: 1, classId: room.id,
    assignmentId: data.assignmentId, studentUid, version, createdAt: now() });
}

// Private source bindings are never serialized to the client. Resolve the
// active membership and original submission/release again on every page and tap.
async function resolve(ctx, doc) {
  const { db, tx, data: { role }, uid, authorizedMember } = ctx;
  const n = doc.data();
  const staff = role === 'educator';
  if (n?.schemaVersion !== 1 || !id(n.classId) || !id(n.assignmentId) ||
      !(n.createdAt instanceof Timestamp) || !Number.isSafeInteger(n.version) || n.version < 1 ||
      typeof n.studentUid !== 'string' || !/^[\w-]{1,128}$/.test(n.studentUid) ||
      (n.studentUid === uid) === staff) return null;
  const room = db.collection('classes').doc(n.classId);
  const assignment = room.collection('assignments').doc(n.assignmentId);
  const head = assignment.collection('submissions').doc(n.studentUid);
  const source = head.collection(staff ? 'versions' : 'assessments').doc(String(n.version));
  const [c, member, a, evidence] = await tx.getAll(room, room.collection('members').doc(uid),
    assignment, source);
  const e = evidence.data();
  if (c.get('schemaVersion') !== 1 || c.get('status') !== 'active' ||
      (c.get('ownerUid') === uid) !== staff ||
      !authorizedMember(member.data(), uid, room.id, role) ||
      a.get('schemaVersion') !== 1 || a.get('classId') !== room.id ||
      a.get('creatorUid') !== c.get('ownerUid') || a.get('visible') !== true ||
      !['published', 'closed'].includes(a.get('status')) ||
      e?.schemaVersion !== 1 || e.classId !== room.id || e.assignmentId !== assignment.id ||
      e.studentUid !== n.studentUid || (staff ? e.version !== n.version || !e.submittedAt
        : e.submissionVersion !== n.version || e.educatorUid !== c.get('ownerUid') || !e.releasedAt)) return null;
  return { id: doc.id, read: !!n.readAt, classId: room.id, assignmentId: assignment.id,
    createdAt: n.createdAt.toMillis() };
}

async function activity(ctx) {
  const { tx, data, account, deny, conflict, now } = ctx;
  const feed = inbox(account, data.role);
  if (data.operation === 'readClassNotice') {
    const doc = await tx.get(feed.doc(data.id));
    const row = await resolve(ctx, doc);
    if (!row) deny();
    if (!row.read) tx.update(doc.ref, { readAt: now() });
    return {};
  }
  let query = feed.orderBy('createdAt', 'desc');
  if (data.after) {
    const cursor = await tx.get(feed.doc(data.after));
    if (!cursor.exists) conflict();
    query = query.startAfter(cursor);
  }
  const docs = (await tx.get(query.limit(13))).docs;
  const rows = await Promise.all(docs.slice(0, 12).map(doc => resolve(ctx, doc)));
  return { rows: rows.filter(Boolean), next: docs.length > 12 ? docs[11].id : null };
}

module.exports = { options, preferences, configure, enabled, deliver, activity };
