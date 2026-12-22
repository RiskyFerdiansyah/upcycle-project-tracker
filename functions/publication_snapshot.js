'use strict';

const { HttpsError } = require('firebase-functions/v2/https');
const { hash } = require('./publication_media');
const MAX_BYTES = 1400000;
const CHUNK_ROWS = 24;
const MAX_CHUNKS = 10;

function invalid(reason = 'structure') {
  throw new HttpsError('failed-precondition', 'Check the publication requirements.', reason);
}

function budget(value, maximum = MAX_BYTES) {
  const size = Buffer.byteLength(JSON.stringify(value));
  if (size > maximum) invalid('size');
  return size;
}

function clean(value, limit, reason = 'structure') {
  if (typeof value !== 'string' || [...value].length > limit) invalid(reason);
  const result = value.trim().normalize('NFC');
  if (!result || /[\x00-\x08\x0b\x0c\x0e-\x1f\x7f\u202a-\u202e\u2066-\u2069]|(?:https?|gs|file):|(?:^|[/\s])private[/\\]|@|[?&]token=/iu.test(result)) {
    invalid(reason);
  }
  return result;
}

// Revalidate legacy shape before the shared reader expands the embedded map.
function legacy(p, { hasKeys, validEntry }) {
  const t = p.tutorial;
  if (!hasKeys(t, ['order', 'required', 'checked', 'steps']) ||
      ![p.materials, p.tools, t.order, t.required, t.checked].every(
        list => Array.isArray(list) && list.length <= 4) ||
      p.materials.length + p.tools.length + t.order.length > 5 ||
      ![t.order, t.checked, t.required].every(ids => new Set(ids).size === ids.length &&
        ids.every(id => typeof id === 'string' && /^[\w-]{1,128}$/.test(id) && t.order.includes(id))) ||
      !hasKeys(t.steps, t.order) ||
      !t.order.every(id => hasKeys(t.steps[id], ['title', 'instruction'])) ||
      !p.materials.every(m => hasKeys(m, ['name', 'unit', 'quantity']) && validEntry('materials', m)) ||
      !p.tools.every(t => hasKeys(t, ['name']))) invalid();
}

async function selections(tx, ref, uid) {
  const result = [];
  for (const slot of ['cover', 'result']) {
    // Separate synthetic final-result slot. Progress logs are never sources.
    const media = (await tx.get(ref.collection('project_' + slot).doc(slot))).data();
    if (media?.schemaVersion !== 1 || !Number.isSafeInteger(media.revision) || media.revision < 1 ||
        typeof media.mediaId !== 'string' || !/^[\w-]{24}$/.test(media.mediaId)) invalid(slot);
    const ticket = (await tx.get(ref.collection('media_tickets').doc(media.mediaId))).data();
    if (ticket?.schemaVersion !== 1 || ticket.authorUid !== uid || ticket.slot !== slot ||
        ticket.revision !== 1 || ticket.mediaState !== 'staged' ||
        !['image/jpeg', 'image/png'].includes(ticket.contentType) ||
        !Number.isInteger(ticket.byteCount) || ticket.byteCount < 1 || ticket.byteCount > 5242880) invalid(slot);
    result.push({ slot, revision: media.revision, ticketRevision: ticket.revision,
      path: 'private/' + uid + '/projects/' + ref.id + '/' + media.mediaId,
      size: ticket.byteCount, type: ticket.contentType });
  }
  return result;
}

async function snapshot(tx, ref, p, profile, input, shared, dedicated) {
  if (!shared.mutableProject(p) || p.origin !== 'original') invalid('relationships');
  if (p.progressStatus !== 'completed' || !(p.totalSteps > 0)) invalid('completion');
  if (!dedicated && !p.documentationEnabled) invalid('photos');
  if (p.structureVersion !== 2) legacy(p, shared);
  else if (!Number.isInteger(p.structureCount)) invalid('save-structure');
  const { content } = await shared.loadContent(tx, ref, p);
  if (!content.materials.length) invalid('materials');
  const title = clean(p.title, 160, 'title');
  const card = {
    schemaVersion: 1, status: 'published', origin: 'original', synthetic: true,
    creatorId: hash('creator:' + p.ownerUid), creatorDisplayName: clean(profile.displayName, 80, 'name'),
    title, titleKey: title.toLowerCase(), difficulty: input.difficulty, categoryId: input.categoryId,
    stepCount: content.steps.length,
  };
  if (Buffer.byteLength(card.titleKey) > 1400) invalid('title');
  const description = clean(p.description, 10000, 'description');
  const rows = [
    ...content.materials.map(m => ({ kind: 'material', name: clean(m.name, 120),
      quantity: m.quantity, unit: clean(m.unit, 32) })),
    ...content.tools.map(t => ({ kind: 'tool', name: clean(t.name, 120) })),
    ...content.steps.map(s => ({ kind: 'step', title: clean(s.title, 120),
      instruction: clean(s.instruction, 1200), isRequired: s.isRequired })),
  ];
  const chunks = [];
  for (let i = 0; i < rows.length; i += CHUNK_ROWS) {
    const chunk = { rows: rows.slice(i, i + CHUNK_ROWS) };
    budget(chunk, 192 * 1024);
    chunks.push(chunk);
  }
  if (chunks.length > MAX_CHUNKS) invalid('size');
  const bytes = budget({ card, description, chunks });
  return { card, description, chunks, bytes, sources: dedicated ?? await selections(tx, ref, p.ownerUid) };
}

module.exports = { clean, snapshot, budget, MAX_BYTES, MAX_CHUNKS };
