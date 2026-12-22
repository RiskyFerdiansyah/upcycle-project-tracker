'use strict';

const { FieldValue } = require('firebase-admin/firestore');
const { HttpsError } = require('firebase-functions/v2/https');
const { hash } = require('./publication_media');
const { clean } = require('./publication_snapshot');
const now = () => FieldValue.serverTimestamp();
const target = ['publicationId', 'version'];
const change = [...target, 'requestId'];
const moderation = require('./moderation');
const notices = require('./notifications');
const operations = {
  notificationPreferences: [],
  saveNotificationPreferences: [...notices.options, 'revision', 'requestId'],
  ...moderation.operations,
  socialState: target,
  discussion: [...target, 'after'],
  setLike: [...change, 'enabled', 'revision'],
  followCreator: [...change, 'revision'],
  unfollowCreator: ['creatorId', 'requestId', 'revision'],
  postComment: [...change, 'body'],
  editComment: [...change, 'commentId', 'revision', 'body'],
  deleteComment: [...change, 'commentId', 'revision'],
  following: ['after'],
  inbox: ['after'],
  markRead: ['notificationId', 'requestId'],
};

function fail(code = 'permission-denied', detail = 'denied') {
  throw new HttpsError(code, 'Community request declined.', detail);
}
const conflict = () => fail('aborted', 'refresh');
const invalid = () => fail('invalid-argument', 'fields');
const unavailable = () => fail('not-found', 'unavailable');
const digest = (...parts) => hash(JSON.stringify(parts));
const key = value => typeof value === 'string' && /^[a-f0-9]{64}$/.test(value);
const active = (head, version) => head?.status === 'published' && head.version === version &&
  head.synthetic === true && head.origin === 'original' && key(head.creatorId);

function validate(data, hasKeys) {
  const fields = operations[data.operation];
  if (!hasKeys(data, ['operation', ...fields])) invalid();
  for (const field of fields) {
    const v = data[field];
    if (notices.options.includes(field)) {
      if (typeof v !== 'boolean') invalid();
      continue;
    }
    switch (field) {
      case 'publicationId': if (typeof v !== 'string' || !/^[a-zA-Z0-9]{20}$/.test(v)) invalid(); break;
      case 'version': if (!Number.isSafeInteger(v) || v < 1) invalid(); break;
      case 'revision': if (!Number.isSafeInteger(v) || v < 0) invalid(); break;
      case 'requestId': if (typeof v !== 'string' || !/^[\w-]{16,80}$/.test(v)) invalid(); break;
      case 'enabled': if (typeof v !== 'boolean') invalid(); break;
      case 'body': clean(v, 500, 'comment'); break;
      case 'reason': if (!['spam','unsafe','abuse','rights','privacy'].includes(v)) invalid(); break;
      case 'note': clean(v, 240, 'note'); break;
      case 'outcome': if (!['dismiss','remove'].includes(v)) invalid(); break;
      case 'commentId': if (!(data.operation === 'reportContent' && v === null) && !key(v)) invalid(); break;
      case 'after': if (v !== null && !key(v)) invalid(); break;
      default: if (!key(v)) invalid();
    }
  }
}

// Walk only a single scoped page. The snapshot cursor includes the document
// key, so equal timestamps do not skip entries. Tombstones remain valid anchors.
async function page(tx, ref, after, status) {
  let query = status ? ref.where('status', '==', status) : ref;
  query = query.orderBy('createdAt', 'desc');
  if (after) {
    const anchor = await tx.get(ref.doc(after));
    if (!anchor.exists) conflict();
    query = query.startAfter(anchor);
  }
  const docs = (await tx.get(query.limit(13))).docs;
  return { docs: docs.slice(0, 12), next: docs.length > 12 ? docs[11].id : null };
}

function thread(db, publicationId, version) {
  return db.doc('publications/' + publicationId + '/activity/' + version);
}

async function owner(tx, db, publicationId, card) {
  const links = await tx.get(db.collection('publication_links')
    .where('publicationId', '==', publicationId).limit(2));
  const link = links.docs[0];
  if (links.size !== 1 || link.get('status') !== 'published' ||
      link.get('version') !== card.version || link.get('revision') !== card.revision ||
      hash('creator:' + link.get('uid')) !== card.creatorId) unavailable();
  return link;
}

function updateCounts(tx, ref, totals, likes = 0, comments = 0) {
  const next = { likes: (totals?.likes ?? 0) + likes, comments: (totals?.comments ?? 0) + comments,
    sequence: (totals?.sequence ?? 0) + 1 };
  if (next.likes < 0 || next.comments < 0) conflict();
  tx.set(ref, next);
}

function hideComment(tx, ref, row, counts, totals, status) {
  tx.delete(counts.collection('comment_keys').doc(row.unique));
  tx.update(ref, { status, body: FieldValue.delete(), revision: row.revision + 1, updatedAt: now() });
  updateCounts(tx, counts, totals, 0, -1);
}

async function personal(ctx) {
  const { tx, user, data, db } = ctx;
  if (data.operation === 'markRead') {
    const ref = user.collection('notifications').doc(data.notificationId);
    const item = await tx.get(ref);
    if (!item.exists) unavailable();
    if (!item.get('readAt')) tx.update(ref, { readAt: now() });
    return {};
  }
  if (data.operation === 'following') {
    const { docs, next } = await page(tx, user.collection('follows'), data.after, 'active');
    const rows = await Promise.all(docs.map(async edge => {
      const result = await tx.get(db.collection('publications').where('status', '==', 'published')
        .where('creatorId', '==', edge.id).orderBy('publishedAt', 'desc').limit(1));
      const project = result.docs[0];
      const row = { creatorId: edge.id, revision: edge.get('revision') };
      if (!project || !active(project.data(), project.get('version'))) return row;
      return { ...row, publicationId: project.id, version: project.get('version'),
        name: project.get('creatorDisplayName'), title: project.get('title') };
    }));
    return { rows, next };
  }
  const { docs, next } = await page(tx, user.collection('notifications'), data.after);
  const details = (await notices.preferences(tx, user))?.showDetails === true;
  const rows = await Promise.all(docs.map(async entry => {
    const item = entry.data();
    const [head, event] = await tx.getAll(db.doc('publications/' + item.publicationId), db.doc(item.event));
    const card = head.data();
    const row = { id: entry.id, read: !!item.readAt };
    if (!active(card, item.version) || card.creatorId !== hash('creator:' + user.id) ||
        event.data()?.status !== 'active' || event.data()?.notification !== entry.id) return row;
    return { ...row, kind: item.kind, name: details ? item.name : 'Someone',
      title: details ? card.title : 'View project',
      publicationId: head.id, version: card.version };
  }));
  return { rows, next };
}

async function interact(ctx) {
  const { db, uid, tx, user, profile, data, card, receipt } = ctx;
  const { operation, publicationId, version } = data;
  if (['notificationPreferences', 'saveNotificationPreferences'].includes(operation)) {
    return notices.configure(ctx, conflict);
  }
  if (['following', 'inbox', 'markRead'].includes(operation)) return personal(ctx);
  const creatorId = card?.creatorId ?? data.creatorId;
  const creator = db.doc('community_creators/' + creatorId);
  const edge = user.collection('follows').doc(creatorId);
  if (operation === 'unfollowCreator') {
    const [follow, stats] = await tx.getAll(edge, creator);
    if (follow.data()?.status !== 'active') return {};
    if (follow.get('revision') !== data.revision || !(stats.get('count') > 0)) conflict();
    tx.update(edge, { status: 'inactive', revision: data.revision + 1 });
    tx.update(creator, { count: stats.get('count') - 1 });
    return {};
  }
  const counts = thread(db, publicationId, version);
  const like = counts.collection('likes').doc(uid);
  const comments = counts.collection('comments');
  const mine = hash('creator:' + uid) === creatorId;
  if (operation === 'discussion') {
    const { docs, next } = await page(tx, comments, data.after, 'active');
    return { rows: docs.map(doc => {
      const { authorUid, name, revision, body } = doc.data();
      return { id: doc.id, name, body, revision, mine: authorUid === uid };
    }), next };
  }
  const totals = (await tx.get(counts)).data();
  if (operation === 'socialState') {
    const [reaction, follow, stats] = await tx.getAll(like, edge, creator);
    return { likes: totals?.likes ?? 0, comments: totals?.comments ?? 0,
      liked: reaction.data()?.status === 'active', likeRevision: reaction.data()?.revision ?? 0,
      following: follow.data()?.status === 'active', followRevision: follow.data()?.revision ?? 0,
      followers: stats.data()?.count ?? 0, mine };
  }

  async function notify(kind, ref) {
    if (mine) return null;
    const link = await owner(tx, db, publicationId, card);
    const recipient = db.collection('users').doc(link.get('uid'));
    if (!await notices.enabled(tx, recipient, kind)) return null;
    const notification = recipient.collection('notifications').doc(receipt.id);
    tx.create(notification, { kind, event: ref.path, publicationId, version, createdAt: now(),
      name: clean(profile.displayName, 80, 'name') });
    return notification.id;
  }

  if (operation === 'setLike' || operation === 'followCreator') {
    const follow = operation === 'followCreator';
    if (mine && follow) fail('failed-precondition', 'self');
    const ref = follow ? edge : like;
    const previous = (await tx.get(ref)).data();
    const enabled = follow || data.enabled;
    if ((previous?.status === 'active') === enabled) return {};
    if ((previous?.revision ?? 0) !== data.revision) conflict();
    const followers = follow ? (await tx.get(creator)).data()?.count ?? 0 : 0;
    const notification = enabled ? await notify(follow ? 'follow' : 'like', ref) : null;
    tx.set(ref, { status: enabled ? 'active' : 'inactive', revision: data.revision + 1,
      notification, createdAt: now() });
    if (follow) tx.set(creator, { count: followers + 1 });
    else updateCounts(tx, counts, totals, enabled ? 1 : -1);
    return {};
  }

  const posting = operation === 'postComment';
  const ref = comments.doc(posting ? receipt.id : data.commentId);
  const prior = posting ? null : (await tx.get(ref)).data();
  if (!posting) {
    if (prior?.authorUid !== uid) fail();
    if (prior.status !== 'active' || data.revision !== prior.revision) conflict();
    if (operation === 'deleteComment') {
      hideComment(tx, ref, prior, counts, totals, 'deleted');
      return {};
    }
  }
  const body = clean(data.body, 500, 'comment');
  const unique = digest(uid, body);
  if (unique === prior?.unique) return {};
  const index = counts.collection('comment_keys');
  if ((await tx.get(index.doc(unique))).exists) fail('already-exists', 'duplicate');
  if (posting) {
    const notification = await notify('comment', ref);
    tx.create(ref, { authorUid: uid, name: clean(profile.displayName, 80, 'name'), unique,
      revision: 1, createdAt: now(), status: 'active', body, notification });
  } else {
    tx.delete(index.doc(prior.unique));
    tx.update(ref, { body, unique, revision: prior.revision + 1, updatedAt: now() });
  }
  tx.create(index.doc(unique), { id: ref.id });
  updateCounts(tx, counts, totals, 0, posting ? 1 : 0);
  return { id: ref.id };
}

async function execute(db, uid, data) {
  if (['notificationPreferences', 'saveNotificationPreferences', 'inbox', 'markRead'].includes(data.operation)) {
    const account = await require('firebase-admin/auth').getAuth().getUser(uid).catch(() => fail());
    if (account.disabled) fail();
  }
  const user = db.doc('users/' + uid);
  const receipt = data.requestId && db.doc('community_commands/' + digest(uid, data.requestId));
  const signature = receipt && digest(Object.keys(data).sort().map(k => [k, data[k]]));
  return db.runTransaction(async tx => {
    const profile = (await tx.get(user)).data();
    if (profile?.accountStatus !== 'active') fail();
    const card = data.publicationId ? (await tx.get(db.doc('publications/' + data.publicationId))).data() : null;
    if (data.publicationId && !active(card, data.version)) unavailable();
    const ctx = { db, tx, uid, user, profile, data, card, receipt };
    const review = Object.hasOwn(moderation.operations, data.operation);
    if (review) ctx.reviewer = await moderation.authorize(ctx, fail);
    const prior = receipt && (await tx.get(receipt)).data();
    if (prior) {
      if (prior.signature !== signature) conflict();
      return prior.result;
    }
    const result = review ? await moderation.run(ctx, {
      active, page, digest, thread, owner, fail, unavailable, conflict, hideComment,
    }) : await interact(ctx);
    // Receipts never contain the body of a comment or other private content.
    if (receipt) tx.create(receipt, { signature, result, createdAt: now() });
    return result;
  });
}

module.exports = { operations, validate, execute };
