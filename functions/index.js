'use strict';

const { getApps, initializeApp } = require('firebase-admin/app');
const { FieldValue, getFirestore } = require('firebase-admin/firestore');
const { onCall, HttpsError } = require('firebase-functions/v2/https');

const PROJECT = 'demo-upcycle';
const VERSION = 2;
// Replacing every row can require two writes per row plus the project update.
const MAX_ROWS = 240;
const ID = /^[A-Za-z0-9_-]{1,128}$/;
const loopback = /^(?:127\.0\.0\.1|localhost):[0-9]{1,5}$/;
const baseFields = ['ownerUid', 'origin', 'title', 'description', 'progressStatus',
  'totalSteps', 'completedSteps', 'schemaVersion', 'revision', 'createdAt', 'updatedAt'];
const legacyFields = ['materials', 'tools', 'tutorial'];
const versionedFields = ['structureVersion', 'structureHasChecks'];
const definitions = {
  materials: ['name', 'quantity', 'unit'],
  tools: ['name'],
  steps: ['title', 'instruction', 'isRequired'],
};

function reject(code, message, details) {
  throw new HttpsError(code, message, details);
}

// Only the trusted recreate transaction can create this exact shape.
// A remake can be edited and tracked, but never published or hard deleted.
function editableRemake(p) {
  const source = p.source;
  return p.origin === 'remake' && p.schemaVersion === 1 && p.structureVersion === VERSION &&
    p.documentationEnabled === true &&
    hasKeys(p, [...baseFields, ...versionedFields, 'structureCount', 'source', 'documentationEnabled']) &&
    hasKeys(source, ['publicationId', 'creatorId', 'version', 'creatorName', 'title']) &&
    /^[A-Za-z0-9]{20}$/.test(source.publicationId) && /^[a-f0-9]{64}$/.test(source.creatorId) &&
    Number.isSafeInteger(source.version) && source.version > 0 &&
    text(source.creatorName, 80) && text(source.title, 160);
}

function hasKeys(object, fields, optional = []) {
  return !!object && typeof object === 'object' && !Array.isArray(object) &&
    fields.every(field => Object.hasOwn(object, field)) &&
    Object.keys(object).every(field => fields.includes(field) || optional.includes(field));
}

function text(value, length, optional = false) {
  return typeof value === 'string' && [...value].length <= length &&
    (optional || !/^[\s\p{Z}\u000B\u0085\uFEFF]*$/u.test(value));
}

function validEntry(kind, entry) {
  switch (kind) {
    case 'materials':
      return text(entry.name, 120) && text(entry.unit, 32) &&
        Number.isFinite(entry.quantity) && entry.quantity > 0 && entry.quantity <= 1000000;
    case 'tools':
      return text(entry.name, 120);
    case 'steps':
      return text(entry.title, 120) && text(entry.instruction, 1200) &&
        typeof entry.isRequired === 'boolean';
    default:
      return false;
  }
}

function normalizeContent(content, before) {
  const kinds = Object.keys(definitions);
  if (!hasKeys(content, kinds) || !kinds.every(kind => Array.isArray(content[kind])) ||
      kinds.reduce((count, kind) => count + content[kind].length, 0) > MAX_ROWS) {
    reject('invalid-argument', 'The project structure exceeds the supported transaction size.');
  }
  const checked = new Map(before.steps.map(step => [step.id, step]));
  return Object.fromEntries(kinds.map(kind => {
    const ids = new Set();
    const entries = content[kind].map(entry => {
      if (!hasKeys(entry, ['id', ...definitions[kind]]) ||
          typeof entry.id !== 'string' || !ID.test(entry.id) || ids.has(entry.id) ||
          !validEntry(kind, entry)) {
        reject('invalid-argument', 'Invalid or duplicate project entry.');
      }
      ids.add(entry.id);
      if (kind !== 'steps') return entry;
      const old = checked.get(entry.id);
      return {
        ...entry,
        isChecked: old?.isChecked === true && old.title === entry.title &&
          old.instruction === entry.instruction && old.isRequired === entry.isRequired,
      };
    });
    return [kind, entries];
  }));
}

const emptyContent = () => ({ materials: [], tools: [], steps: [] });

function legacyContent(project) {
  if (!Object.hasOwn(project, 'tutorial')) return emptyContent();
  const { order, steps, required, checked } = project.tutorial;
  return {
    materials: project.materials.map((entry, position) => ({...entry, id: 'legacy-' + position})),
    tools: project.tools.map((entry, position) => ({...entry, id: 'legacy-' + position})),
    steps: order.map(id => ({
      id, ...steps[id], isRequired: required.includes(id), isChecked: checked.includes(id),
    })),
  };
}

function progressOf(content) {
  const required = content.steps.filter(step => step.isRequired);
  const completed = required.filter(step => step.isChecked).length;
  return {
    totalSteps: required.length,
    completedSteps: completed,
    structureCount: Object.values(content).flat().length,
    structureHasChecks: content.steps.some(step => step.isChecked),
    progressStatus: completed ? 'in_progress' : 'not_started',
  };
}

async function loadContent(transaction, ref, project) {
  if (project.structureVersion !== VERSION) {
    const content = legacyContent(project);
    assertProgress(project, content);
    return { content, storedRows: [] };
  }
  const snapshot = await transaction.get(ref.collection('project_content').limit(MAX_ROWS + 1));
  if (snapshot.size > MAX_ROWS) reject('failed-precondition', 'Project structure requires repair.');
  const content = emptyContent();
  for (const row of snapshot.docs) {
    const { kind, position, ...entry } = row.data();
    const fields = definitions[kind];
    if (!Object.hasOwn(definitions, kind) ||
        !hasKeys(entry, ['id', ...fields, ...(kind === 'steps' ? ['isChecked'] : [])]) ||
        typeof entry.id !== 'string' || !ID.test(entry.id) ||
        !Number.isInteger(position) || position < 0 || position >= MAX_ROWS ||
        row.id !== rowId(kind, entry.id) ||
        !validEntry(kind, entry) || (kind === 'steps' && typeof entry.isChecked !== 'boolean')) {
      reject('failed-precondition', 'Project structure requires repair.');
    }
    content[kind].push({ position, entry });
  }
  for (const kind of Object.keys(definitions)) {
    content[kind] = content[kind].sort((a, b) => a.position - b.position)
      .map(({position, entry}, index) => {
        if (position !== index) reject('failed-precondition', 'Project order requires repair.');
        return entry;
      });
  }
  assertProgress(project, content);
  return { content, storedRows: snapshot.docs };
}

function assertProgress(project, content) {
  const summary = progressOf(content);
  const status = project.progressStatus;
  if (summary.totalSteps !== project.totalSteps ||
      summary.completedSteps !== project.completedSteps ||
      (project.structureVersion === VERSION &&
        (summary.structureHasChecks !== project.structureHasChecks ||
          (Object.hasOwn(project, 'structureCount') && summary.structureCount !== project.structureCount))) ||
      (status === 'completed'
        ? summary.totalSteps === 0 || summary.totalSteps !== summary.completedSteps
        : summary.progressStatus !== status)) {
    reject('failed-precondition', 'Project progress requires repair.');
  }
}

const rowId = (kind, id) => kind + '~' + id;

function saveContent(transaction, ref, storedRows, content) {
  const existing = new Map(storedRows.map(row => [row.id, row]));
  for (const [kind, entries] of Object.entries(content)) {
    entries.forEach((entry, position) => {
      const id = rowId(kind, entry.id);
      const prior = existing.get(id);
      const data = { kind, position, ...entry };
      if (!prior || Object.entries(data).some(([key, value]) => prior.get(key) !== value)) {
        transaction.set(ref.collection('project_content').doc(id), data);
      }
      existing.delete(id);
    });
  }
  for (const row of existing.values()) transaction.delete(row.ref);
}

function validateDraft(draft, creating) {
  if (!hasKeys(draft, ['title', 'description'], ['content']) ||
      (creating && !Object.hasOwn(draft, 'content')) ||
      !text(draft.title, 160) || !text(draft.description, 10000, true)) {
    reject('invalid-argument', 'Invalid private project fields.');
  }
}

function mutableProject(project) {
  const extra = project.structureVersion === VERSION
    ? versionedFields
    : Object.hasOwn(project, 'tutorial') ? legacyFields : [];
  return project.origin === 'original' && project.schemaVersion === 1 &&
    hasKeys(project, [...baseFields, ...extra], project.structureVersion === VERSION
      ? ['documentationEnabled', 'structureCount'] : ['documentationEnabled']) &&
    (!Object.hasOwn(project, 'documentationEnabled') || project.documentationEnabled === true);
}

function checkCommand(data, uid) {
  const required = {
    create: ['draft'],
    read: ['revision'],
    save: ['revision', 'draft'],
    check: ['revision', 'stepId', 'checked'],
    complete: ['revision'],
    reopen: ['revision'],
    delete: ['revision'],
  };
  if (!data || !Object.hasOwn(required, data.operation) ||
      !hasKeys(data, ['operation', 'projectId', ...required[data.operation]])) {
    reject('invalid-argument', 'Unsupported private project command.');
  }
  const [owner, requestId, extra] = typeof data.projectId === 'string'
    ? data.projectId.split('~') : [];
  if (owner !== uid || typeof requestId !== 'string' || !ID.test(requestId) || extra !== undefined) {
    reject('permission-denied', 'Project access denied.');
  }
  if (data.operation !== 'create' && (!Number.isSafeInteger(data.revision) || data.revision < 1)) {
    reject('invalid-argument', 'A valid project revision is required.');
  }
  if (Object.hasOwn(data, 'draft')) validateDraft(data.draft, data.operation === 'create');
  if (data.operation === 'check' &&
    (typeof data.stepId !== 'string' || !ID.test(data.stepId) || typeof data.checked !== 'boolean')) {
    reject('invalid-argument', 'Invalid checklist change.');
  }
}

async function transact(db, data, uid) {
  const ref = db.collection('projects').doc(data.projectId);
  return db.runTransaction(async transaction => {
    const snapshot = await transaction.get(ref);
    if (data.operation === 'create') {
      if (snapshot.exists) reject('already-exists', 'This draft was already created.');
      const profile = await transaction.get(db.collection('users').doc(uid));
      if (!profile.exists) reject('failed-precondition', 'An account profile is required.');
      const content = normalizeContent(data.draft.content, emptyContent());
      transaction.create(ref, {
        ownerUid: uid, origin: 'original', schemaVersion: 1, structureVersion: VERSION,
        title: data.draft.title, description: data.draft.description, ...progressOf(content),
        revision: 1, createdAt: FieldValue.serverTimestamp(), updatedAt: FieldValue.serverTimestamp(),
      });
      saveContent(transaction, ref, [], content);
      return {};
    }
    if (!snapshot.exists) reject('not-found', 'Project not found.');
    const project = snapshot.data();
    if (project.ownerUid !== uid) reject('permission-denied', 'Project access denied.');
    if (project.revision !== data.revision) reject('aborted', 'The project revision has changed.');
    if (data.operation === 'read' && project.structureVersion !== VERSION) {
      reject('failed-precondition', 'This project uses the legacy structure.');
    }
    if (project.origin === 'remake') {
      const owner = await transaction.get(db.collection('users').doc(uid));
      if (!editableRemake(project) || owner.data()?.accountStatus !== 'active' || data.operation === 'delete') {
        reject('permission-denied', 'Protected remake.');
      }
    } else if (data.operation !== 'read' && !mutableProject(project)) {
      reject('permission-denied', 'The project has protected relationships.');
    }
    const { content, storedRows } = await loadContent(transaction, ref, project);
    if (data.operation === 'read') return content;
    const status = project.progressStatus;
    if (data.operation === 'delete') {
      if (project.structureVersion !== VERSION || project.documentationEnabled === true ||
          (await transaction.get(db.collection('education_projects').doc(data.projectId))).exists ||
          (await transaction.get(db.collection('publication_links').doc(data.projectId))).exists ||
          (await transaction.get(db.collection('publication_inputs').doc(data.projectId))).exists ||
          status !== 'not_started' || progressOf(content).structureHasChecks) {
        reject('permission-denied', 'The project is ineligible for standalone deletion.');
      }
      saveContent(transaction, ref, storedRows, emptyContent());
      transaction.delete(ref);
      return {};
    }
    let transition;
    let draftFields = {};
    let next = content;
    switch (data.operation) {
      case 'save':
        if (status === 'completed') reject('permission-denied', 'Reopen the project before editing.');
        if (Object.hasOwn(data.draft, 'content')) {
          next = normalizeContent(data.draft.content, content);
        }
        draftFields = {
          title: data.draft.title, description: data.draft.description,
          ...(project.structureVersion === VERSION ? {} : Object.fromEntries(
            legacyFields.map(key => [key, FieldValue.delete()]))),
        };
        break;
      case 'check': {
        if (project.structureVersion !== VERSION || status === 'completed') {
          reject('permission-denied', 'Reopen the project before changing checklist items.');
        }
        const step = content.steps.find(item => item.id === data.stepId);
        if (!step) reject('invalid-argument', 'Checklist step not found.');
        if (step.isChecked === data.checked) return {};
        step.isChecked = data.checked;
        break;
      }
      case 'complete': {
        if (project.structureVersion !== VERSION || status === 'completed') {
          reject('permission-denied', 'The project cannot be completed.');
        }
        const summary = progressOf(content);
        if (!summary.totalSteps) {
          reject('failed-precondition', 'Add a required checklist step first.', 'empty-checklist');
        }
        if (summary.completedSteps !== summary.totalSteps) {
          reject('failed-precondition', 'Finish all required checklist steps first.', 'incomplete-checklist');
        }
        transition = 'completed';
        break;
      }
      case 'reopen':
        if (project.structureVersion !== VERSION || status !== 'completed') {
          reject('permission-denied', 'Only completed projects can be reopened.');
        }
        transition = 'in_progress';
        break;
    }
    const summary = progressOf(next);
    transaction.update(ref, {
      ...draftFields, ...summary, ...(transition ? { progressStatus: transition } : {}),
      structureVersion: VERSION, revision: project.revision + 1, updatedAt: FieldValue.serverTimestamp(),
    });
    saveContent(transaction, ref, storedRows, next);
    return {};
  });
}

exports.privateProjectStructure = onCall({region: 'us-central1'}, async request => {
  if (process.env.FUNCTIONS_EMULATOR !== 'true' || process.env.GCLOUD_PROJECT !== PROJECT ||
      !loopback.test(process.env.FIRESTORE_EMULATOR_HOST ?? '') ||
      !loopback.test(process.env.FIREBASE_AUTH_EMULATOR_HOST ?? '')) {
    reject('unavailable', 'This command requires the local Upcycle emulator suite.');
  }
  const uid = request.auth?.uid;
  if (!uid || request.auth.token.aud !== PROJECT) {
    reject('unauthenticated', 'Sign in to the local Upcycle project.');
  }
  checkCommand(request.data, uid);
  const app = getApps()[0] ?? initializeApp({ projectId: PROJECT });
  try {
    return await transact(getFirestore(app), request.data, uid);
  } catch (error) {
    if (error?.code === 10) reject('aborted', 'The project revision has changed.');
    throw error;
  }
});

exports.education = require('./education').createCallable({
  hasKeys, reject, PROJECT, loadContent, mutableProject, editableRemake,
});

exports.communityPublication = require('./publication').createCallable({
  hasKeys, loadContent, mutableProject, validEntry, reject, loopback, PROJECT,
  normalizeContent, emptyContent, progressOf, saveContent, text,
});
