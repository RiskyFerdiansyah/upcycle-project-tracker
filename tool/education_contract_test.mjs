import { test } from 'node:test';
import assert from 'node:assert/strict';
import { createHash } from 'node:crypto';

// Executable P6-09 v1 fixture boundary only. No writer or SDK.
const kinds = ['login', 'class_view', 'attendance_recorded', 'resource_download',
  'assignment_submitted', 'forum_created', 'quiz_attempted', 'quiz_completed'];
const key = e => createHash('sha256').update(JSON.stringify([e.eventVersion,
  e.subjectUid, e.classId ?? null, e.eventType, e.sourceRef])).digest('hex');
function valid(e) {
  const fields = ['schemaVersion', 'eventVersion', 'eventType', 'subjectUid',
    'occurredAt', 'receivedAt', 'createdAt', 'sourceRef', 'idempotencyKey'];
  if (e.eventType !== 'login') fields.push('classId');
  return fields.every(k => Object.hasOwn(e, k)) && Object.keys(e).length === fields.length &&
    e.schemaVersion === 1 && e.eventVersion === 1 && kinds.includes(e.eventType) &&
    [e.subjectUid, e.sourceRef, ...(e.eventType === 'login' ? [] : [e.classId])]
      .every(id => typeof id === 'string' && /^[A-Za-z0-9_-]{1,128}$/.test(id)) &&
    [e.occurredAt, e.receivedAt, e.createdAt].every(t => t instanceof Date) &&
    e.occurredAt <= e.receivedAt && e.receivedAt <= e.createdAt && e.idempotencyKey === key(e);
}
function sample(eventType = 'class_view', changes = {}) {
  const e = { schemaVersion: 1, eventVersion: 1, eventType, subjectUid: 'synthetic',
    ...(eventType === 'login' ? {} : { classId: 'class1' }), sourceRef: 'instance1',
    occurredAt: new Date(1), receivedAt: new Date(2), createdAt: new Date(3), ...changes };
  return { ...e, idempotencyKey: key(e) };
}
test('v1 admits only the documented occurrence shapes and ordered times', () => {
  for (const kind of kinds) assert.ok(valid(sample(kind)));
  for (const change of [{ classId: '' }, { eventVersion: 2 }, { schemaVersion: 0 },
    { subjectUid: 'name@example.test' }, { token: 'forbidden' }, { occurredAt: new Date(4) },
    { eventType: 'enrollment' }, { sourceRef: null }, { body: 'text' }]) {
    assert.ok(!valid(sample('class_view', change)));
  }
  assert.ok(!valid(sample('login', { classId: 'class1' })));
});
test('v1 stable retry key separates classes, subjects, types and occurrences', () => {
  const e = sample();
  assert.equal(key(e), key({ ...e, receivedAt: new Date(3) }));
  for (const field of ['classId', 'subjectUid', 'eventType', 'sourceRef']) {
    const altered = { ...e, [field]: 'quiz_completed' };
    assert.notEqual(key(e), key(altered));
    assert.ok(!valid(altered));
  }
});
