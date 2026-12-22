import { randomBytes, randomUUID } from 'node:crypto';
import { createRequire } from 'node:module';
import assert from 'node:assert/strict';
import { db, person, call, ok } from './publication_fixtures.mjs';

const require = createRequire(new URL('../functions/index.js', import.meta.url));
const { getAuth } = require('firebase-admin/auth');
export const grant = who => db.doc('education_access/' + who.uid);
export const claims = (who, educatorVerified) =>
  getAuth().setCustomUserClaims(who.uid, { educatorVerified });
export async function fixture(name, educator = false) {
  const who = await person(name);
  who.recipient = randomBytes(8).toString('hex');
  await grant(who).create({ schemaVersion: 1, scope: 'synthetic-education', active: true,
    educator, recipient: who.recipient, learningCount: 0, sequence: 0,
    createdAt: new Date(), updatedAt: new Date() });
  if (educator) {
    await claims(who, true);
    const response = await fetch('http://127.0.0.1:39099/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=demo-only',
      { method: 'POST', headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ email: who.email, password: who.password, returnSecureToken: true }) });
    assert.equal(response.status, 200);
    who.token = (await response.json()).idToken;
  }
  return who;
}
export const command = (who, operation, fields) => call(who?.token, { operation, ...fields }, 'education');
export const send = async (...args) => ok(await command(...args));
export const details = { name: 'Garden studio', description: 'Make a planter from an empty tin.',
  institution: 'Upcycle Lab', academicPeriod: 'Spring 2027', coverPath: 'garden' };
export const create = async (who, name = details.name) =>
  (await send(who, 'create', { ...details, name, requestId: randomUUID() })).id;
export const code = (who, classId, maxUses = 3) => send(who, 'issueCode',
  { classId, maxUses, days: 3, requestId: randomUUID() });
export const invite = (who, classId, student) => send(who, 'invite',
  { classId, recipient: student.recipient, requestId: randomUUID() });
export const join = (who, { token }) => send(who, 'redeem', { token });
export const manage = (who, classId, kind = 'roster', after = null) =>
  send(who, 'manage', { classId, kind, after });
