'use strict';

const { createHash, randomBytes, timingSafeEqual } = require('node:crypto');
const { getApps, initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore, FieldPath, FieldValue, Timestamp } = require('firebase-admin/firestore');
const { onCall } = require('firebase-functions/v2/https');
const { localFunction } = require('./publication_environment');
const assignments = require('./assignments');
const learning = require('./learning');

const fields = ['name', 'description', 'institution', 'academicPeriod', 'coverPath'];
const change = ['classId', 'revision'];
const operations = {
  classNotices: ['role', 'after'],
  readClassNotice: ['role', 'id'],
  classAnalytics: ['classId'],
  learnerAnalytics: ['classId', 'memberId', 'cursor'],
  ...assignments.operations,
  ...learning.operations,
  create: ['requestId', ...fields], edit: [...change, ...fields],
  archive: change, delete: change,
  issueCode: ['classId', 'requestId', 'days', 'maxUses'],
  invite: ['classId', 'requestId', 'recipient'],
  revoke: ['classId', 'kind', 'id'], remove: ['classId', 'memberId'],
  redeem: ['token'], classes: ['role', 'after'], detail: ['classId', 'role'],
  manage: ['classId', 'kind', 'after'],
};
const sources = { code: 'class_join_codes', invitation: 'class_invites' };
const isId = x => typeof x === 'string' && /^[A-Za-z0-9]{20}$/.test(x);
const hash = s => createHash('sha256').update(s).digest('hex');
const now = () => FieldValue.serverTimestamp();
const metadata = () => ({ schemaVersion: 1, createdAt: now(), updatedAt: now() });
const active = grant => grant?.schemaVersion === 1 && grant.scope === 'synthetic-education' &&
  grant.active === true && typeof grant.educator === 'boolean' &&
  Number.isSafeInteger(grant.learningCount) && grant.learningCount >= 0 &&
  Number.isSafeInteger(grant.sequence) && grant.sequence >= 0 &&
  typeof grant.recipient === 'string' && /^[a-f0-9]{16}$/.test(grant.recipient);
const authorizedMember = (m, uid, classId, role) => m?.schemaVersion === 1 &&
  m.status === 'active' && m.uid === uid && m.classId === classId && m.role === role;
const roles = ['student', 'educator'];
const pageSize = 12;

function validate(data, hasKeys, reject) {
  const op = data?.operation;
  const invalid = () => reject('invalid-argument', 'Check the class details.');
  if (typeof op !== 'string' || !Object.hasOwn(operations, op) ||
      !hasKeys(data, ['operation', ...operations[op]])) invalid();
  for (const k of ['classId', 'assignmentId', 'id', 'memberId', 'after']) {
    if (Object.hasOwn(data, k) && !(k === 'after' && data[k] === null) && !isId(data[k])) invalid();
  }
  if ('role' in data && !roles.includes(data.role)) invalid();
  if ('kind' in data && op !== 'learningList' && !(op === 'manage' && data.kind === 'roster') &&
      !Object.keys(sources).includes(data.kind)) invalid();
  if ('revision' in data && (!Number.isSafeInteger(data.revision) || data.revision < 1)) invalid();
  if ('requestId' in data && (typeof data.requestId !== 'string' ||
      !/^[a-zA-Z0-9_-]{22,64}$/.test(data.requestId))) invalid();
  if (op === 'create' || op === 'edit') {
    for (const [k, max] of Object.entries({ name: 80, description: 600, institution: 100, academicPeriod: 60 })) {
      const v = data[k];
      if (typeof v !== 'string' || !v.trim() || v !== v.trim() || [...v].length > max ||
          /[\u0000-\u001f\u007f\u202a-\u202e\u2066-\u2069]/u.test(v)) invalid();
    }
    if (!['garden', 'tote', 'organiser'].includes(data.coverPath)) invalid();
  }
  if (op === 'issueCode' && (!Number.isSafeInteger(data.days) || data.days < 1 || data.days > 90 ||
      !Number.isSafeInteger(data.maxUses) || data.maxUses < 2 || data.maxUses > 200)) invalid();
  if (op === 'invite' && (typeof data.recipient !== 'string' || !/^[a-f0-9]{16}$/.test(data.recipient))) invalid();
}

async function page(tx, query, after, roster = false) {
  query = query.orderBy(roster ? 'memberId' : FieldPath.documentId());
  if (after) query = query.startAfter(after);
  const result = await tx.get(query.limit(pageSize + 1));
  const docs = result.docs.slice(0, pageSize);
  return { docs, next: result.size > pageSize ? (roster ? docs.at(-1).get('memberId') : docs.at(-1).id) : null };
}

function createCallable(shared) {
  const { hasKeys, reject, PROJECT } = shared;
  const deny = () => reject('permission-denied', 'Class access unavailable.');
  const conflict = () => reject('aborted', 'Refresh the class and try again.');
  const invalid = () => reject('failed-precondition', 'Enrollment unavailable.', 'invalid-enrollment');

  // The local Firestore emulator can close a contending transaction with
  // gRPC 3 instead of ABORTED. Retry that specific closure once from a new
  // snapshot, including all authority and duplicate checks.
  async function transact(db, work) {
    for (let attempt = 0; ; attempt++) {
      try {
        return await db.runTransaction(work);
      } catch (error) {
        if (error.code === 10) conflict();
        if (error.code !== 3 || error.details !== 'Transaction is invalid or closed.') throw error;
        if (attempt) conflict();
      }
    }
  }

  return onCall({ region: 'us-central1' }, async request => {
    if (!localFunction()) reject('unavailable', 'Requires the isolated local suite.');
    const uid = request.auth?.uid;
    if (!uid || request.auth.token.aud !== PROJECT) reject('unauthenticated', 'Sign in first.');
    const data = request.data;
    validate(data, hasKeys, reject);
    const { operation: op, kind, role } = data;
    const teaching = !['redeem','projectState','withdrawProjectConsent','recordLogin'].includes(op) && role !== 'student';
    const app = getApps()[0] ?? initializeApp({ projectId: PROJECT });
    const db = getFirestore(app);
    if (op === 'classAnalytics' || op === 'learnerAnalytics') {
      const bearer = /^Bearer (\S+)$/i.exec(request.rawRequest.headers.authorization ?? '');
      if (!bearer) deny();
      try {
        // Load after education has initialized its shared authorization predicates.
        return await require('./analytics').query(bearer[1], data);
      } catch (error) {
        if (error.code === 'permission-denied') deny();
        if (error.code === 'invalid-argument') reject('invalid-argument', 'Check the analytics request.');
        reject('unavailable', 'Analytics unavailable.');
      }
    }
    const user = await getAuth(app).getUser(uid).catch(deny);
    if (user.disabled || (teaching && (request.auth.token.educatorVerified !== true ||
        user.customClaims?.educatorVerified !== true))) deny();

    const access = db.doc('education_access/' + uid);
    const account = db.doc('users/' + uid);
    async function authorize(tx) {
      const [profile, signal] = await tx.getAll(account, access);
      const grant = signal.data();
      if (profile.get('accountStatus') !== 'active' || !active(grant) ||
          (teaching && grant.educator !== true)) deny();
      return { grant, displayName: profile.get('displayName') };
    }
    // Invalid, expired and duplicate attempts consume quota even on rollback.
    if (['redeem', 'issueCode', 'invite'].includes(op)) {
      const quota = db.doc('education_limits/' + uid + (op === 'redeem' ? '-join' : '-issue'));
      await transact(db, async tx => {
        await authorize(tx);
        const previous = (await tx.get(quota)).data();
        const reset = !previous || previous.until.toMillis() <= Date.now();
        if (!reset && previous.count >= 10) reject('resource-exhausted', 'Try later.', 'join-limit');
        tx.set(quota, { ...metadata(), createdAt: previous?.createdAt ?? now(),
          until: reset ? Timestamp.fromMillis(Date.now() + 60000) : previous.until,
          count: reset ? 1 : previous.count + 1 });
      });
    }

    return transact(db, async tx => {
      const { displayName } = await authorize(tx);
      if (op === 'classNotices' || op === 'readClassNotice') {
        return require('./notifications').activity({
          tx, db, uid, account, data, deny, conflict, authorizedMember, now,
        });
      }
      const signal = (ref, count = 0) => tx.update(ref, { sequence: FieldValue.increment(1),
        learningCount: FieldValue.increment(count), updatedAt: now() });
      const audit = (classId, details = {}) => tx.create(db.collection('education_audit').doc(),
        { schemaVersion: 1, actorUid: uid, action: op, classId, createdAt: now(), ...details });
      const classes = db.collection('classes');
      const content = () => Object.fromEntries(fields.map(k => [k, data[k]]));
      const membership = (room, role) => ({
        ...metadata(), uid, classId: room.id, role, status: 'active', joinedAt: now(),
        ...(role==='student' && {eventCoverageV1:now()}),
        memberId: classes.doc().id, displayName,
      });
      async function readClass(room, required) {
        const [record, member] = await tx.getAll(room, room.collection('members').doc(uid));
        const m = member.data(), c = record.data();
        if (c?.schemaVersion !== 1 || !['active', 'archived'].includes(c.status) ||
            !authorizedMember(m, uid, room.id, required) ||
            (c.ownerUid === uid) !== (required === 'educator')) deny();
        return { id: room.id, role: required, status: c.status, revision: c.revision,
          ...Object.fromEntries(fields.map(k => [k, c[k]])),
          ...(required === 'educator' ? { studentCount: c.studentCount,
            canDelete: c.hasIssued === false && !c.hasLearning } : {}) };
      }

      if (op === 'classes') {
        const { docs, next } = await page(tx, access.collection(role), data.after);
        const rows = await Promise.all(docs.map(d => readClass(classes.doc(d.id), role)));
        return { rows, next };
      }
      if (op === 'redeem') {
        const token = data.token;
        if (typeof token !== 'string' || !/^[CI]\.[A-Za-z0-9]{20}\.[A-Za-z0-9_-]{32}$/.test(token)) invalid();
        const mode = token.startsWith('C.') ? 'code' : 'invitation';
        const ref = db.collection(sources[mode]).doc(token.split('.')[1]);
        const key = (await tx.get(ref)).data();
        if (key?.schemaVersion !== 1 || key.status !== 'active' || !isId(key.classId) ||
            typeof key.tokenHash !== 'string' || !/^[a-f0-9]{64}$/.test(key.tokenHash) ||
            !timingSafeEqual(Buffer.from(key.tokenHash), Buffer.from(hash(token))) ||
            !(key.expiresAt instanceof Timestamp) || key.expiresAt.toMillis() <= Date.now() ||
            !Number.isSafeInteger(key.uses) || key.uses < 0 || !Number.isSafeInteger(key.maxUses) ||
            key.uses >= key.maxUses || key.maxUses > 200 ||
            (mode === 'invitation' ? key.intendedRecipientRef !== uid || key.maxUses !== 1 : key.maxUses < 2)) invalid();
        const room = classes.doc(key.classId);
        const member = room.collection('members').doc(uid);
        const [doc, existing] = await tx.getAll(room, member);
        const c = doc.data();
        if (c?.schemaVersion !== 1 || c.status !== 'active' || c.ownerUid === uid ||
            typeof c.ownerUid !== 'string' || !/^[A-Za-z0-9_-]{1,128}$/.test(c.ownerUid)) invalid();
        // A credential must not outlive the issuing educator's authority.
        // Only read Auth here. Retrying the transaction has no external effects.
        const ownerAccess = db.collection('education_access').doc(c.ownerUid);
        const [owner, permission, staff] = await tx.getAll(db.collection('users').doc(c.ownerUid),
          ownerAccess, room.collection('members').doc(c.ownerUid));
        if (owner.get('accountStatus') !== 'active' || !active(permission.data()) ||
            permission.get('educator') !== true ||
            !authorizedMember(staff.data(), c.ownerUid, room.id, 'educator')) invalid();
        const issuer = await getAuth(app).getUser(c.ownerUid).catch(invalid);
        if (issuer.disabled || issuer.customClaims?.educatorVerified !== true ||
            key.expiresAt.toMillis() <= Date.now()) invalid();
        // A removed learner cannot silently rejoin using another credential.
        if (existing.exists) {
          if (existing.get('status') === 'active') reject('already-exists', 'Already enrolled.');
          invalid();
        }
        const uses = key.uses + 1;
        tx.update(ref, { uses, updatedAt: now(), ...(uses === key.maxUses
          ? mode === 'code' ? { status: 'exhausted' } : { status: 'redeemed', redeemedAt: now() } : {}) });
        tx.create(member, membership(room, 'student'));
        tx.create(access.collection('student').doc(room.id), metadata());
        tx.update(room, { studentCount: FieldValue.increment(1), updatedAt: now() });
        signal(access, 1);
        signal(ownerAccess);
        audit(room.id, { kind: mode, credentialId: ref.id });
        return { id: room.id };
      }

      if (Object.hasOwn(assignments.operations, op) || Object.hasOwn(learning.operations, op)) {
        const handler = Object.hasOwn(learning.operations, op) ? learning : assignments;
        return handler.execute({
          ...shared, tx, db, uid, displayName, data, readClass, deny, conflict,
          token: request.auth.token, user,
          metadata, now, hash, page, signal, access, authorizedMember, audit, active,
        });
      }

      // Issue responses contain a one-time secret. A replay cannot recover it.
      const receipt = data.requestId && db.doc('education_commands/' + hash(uid + ':' + data.requestId));
      const prior = receipt && (await tx.get(receipt)).data();
      if (op === 'create') {
        if (prior) {
          if (prior.action !== op || prior.input !== hash(JSON.stringify(content()))) conflict();
          await readClass(classes.doc(prior.classId), 'educator');
          return { id: prior.classId };
        }
        const room = classes.doc();
        tx.create(room, { ...metadata(), ...content(), ownerUid: uid, status: 'active',
          revision: 1, studentCount: 0, hasIssued: false });
        tx.create(room.collection('members').doc(uid), membership(room, 'educator'));
        tx.create(access.collection('educator').doc(room.id), metadata());
        tx.create(receipt, { action: op, input: hash(JSON.stringify(content())), classId: room.id, ...metadata() });
        signal(access);
        audit(room.id);
        return { id: room.id };
      }

      const room = classes.doc(data.classId);
      const current = await readClass(room, role ?? 'educator');
      if (op === 'detail') return current;
      if (op === 'manage') {
        const roster = kind === 'roster';
        const query = roster ? room.collection('members') :
          db.collection(sources[kind]).where('classId', '==', room.id);
        const { docs, next } = await page(tx, query, data.after, roster);
        const rows = docs.flatMap(doc => {
          const row = doc.data();
          if (roster) return row.status === 'active' && row.role === 'student' && row.classId === room.id
            ? [{ id: row.memberId, name: row.displayName, joinedAt: row.joinedAt.toMillis() }] : [];
          const expiresAt = row.expiresAt.toMillis();
          const status = row.status !== 'active' ? row.status : current.status === 'archived'
            ? 'archived' : expiresAt <= Date.now() ? 'expired' : 'active';
          return [{ id: doc.id, status, expiresAt, uses: row.uses, maxUses: row.maxUses,
            createdAt: row.createdAt.toMillis(), ...(row.recipientName ? { name: row.recipientName } : {}) }];
        });
        return { rows, next };
      }
      if (current.status !== 'active') reject('failed-precondition', 'Class archived.');
      if (data.revision && current.revision !== data.revision) conflict();
      const details = {};
      let result = {};
      switch (op) {
        case 'edit':
        case 'archive':
          tx.update(room, { ...(op === 'edit' ? content() : { status: 'archived' }),
            revision: current.revision + 1, updatedAt: now() });
          break;
        case 'delete':
          if (!current.canDelete || current.studentCount !== 0) deny();
          tx.delete(room.collection('members').doc(uid));
          tx.delete(access.collection('educator').doc(room.id));
          tx.delete(room);
          break;
        case 'remove': {
          const matches = await tx.get(room.collection('members').where('memberId', '==', data.memberId).limit(2));
          const member = matches.docs[0], m = member?.data();
          if (matches.size !== 1 || m.role !== 'student' || m.status !== 'active' ||
              m.classId !== room.id || m.uid !== member.id || m.uid === uid) deny();
          const target = db.doc('education_access/' + m.uid);
          tx.update(member.ref, { status: 'removed', updatedAt: now() });
          tx.delete(target.collection('student').doc(room.id));
          tx.update(room, { studentCount: FieldValue.increment(-1), updatedAt: now() });
          signal(target, -1);
          details.memberId = m.memberId;
          break;
        }
        case 'revoke': {
          const ref = db.collection(sources[kind]).doc(data.id);
          const entry = (await tx.get(ref)).data();
          if (entry?.classId !== room.id || entry.status !== 'active') deny();
          tx.update(ref, { status: 'revoked', updatedAt: now() });
          Object.assign(details, { kind, credentialId: ref.id });
          break;
        }
        case 'issueCode':
        case 'invite': {
          if (prior) conflict();
          const single = op === 'invite';
          const mode = single ? 'invitation' : 'code';
          const recipient = {};
          if (single) {
            const matches = await tx.get(db.collection('education_access')
              .where('recipient', '==', data.recipient).limit(2));
            const student = matches.docs[0];
            if (matches.size !== 1 || student.id === uid || !active(student.data())) invalid();
            const [other, existing] = await tx.getAll(db.doc('users/' + student.id),
              room.collection('members').doc(student.id));
            if (other.get('accountStatus') !== 'active' || existing.exists) invalid();
            recipient.intendedRecipientRef = student.id;
            recipient.recipientName = other.get('displayName');
          }
          const ref = db.collection(sources[mode]).doc();
          const token = (single ? 'I.' : 'C.') + ref.id + '.' + randomBytes(24).toString('base64url');
          const expiresAt = Date.now() + (single ? 7 : data.days) * 86400000;
          tx.create(ref, { ...metadata(), ...recipient, classId: room.id, tokenHash: hash(token),
            expiresAt: Timestamp.fromMillis(expiresAt), status: 'active', uses: 0, maxUses: single ? 1 : data.maxUses });
          tx.update(room, { hasIssued: true, updatedAt: now() });
          tx.create(receipt, { action: op, classId: room.id, ...metadata() });
          Object.assign(details, { kind: mode, credentialId: ref.id });
          result = { token, expiresAt };
          break;
        }
        default: deny();
      }
      signal(access);
      audit(room.id, details);
      return result;
    });
  });
}
module.exports = { createCallable, active, authorizedMember };
