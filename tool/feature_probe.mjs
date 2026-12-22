// Test only. The fixture module asserts demo-upcycle and all loopback hosts.
import { createRequire } from 'node:module';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { db } from './publication_fixtures.mjs';

const require = createRequire(new URL('../functions/index.js', import.meta.url));
const { getAuth } = require('firebase-admin/auth');
const { project, stamp } = require('../functions/feature_snapshot.js');
const deny = () => { throw new Error('Feature probe denied'); };

export async function probe(token, classId) {
  if (!['b701', 'b702', 'b703'].includes(process.env.B501_SUITE) || typeof classId !== 'string' ||
      !/^[A-Za-z0-9_-]{1,128}$/.test(classId)) deny();
  const { uid, auth_time } = await getAuth().verifyIdToken(token, true).catch(deny);
  const data = await db.runTransaction(async tx => {
    const room = db.doc('classes/' + classId);
    const [profile, grant, course, membership] = await tx.getAll(
      db.doc('users/' + uid), db.doc('education_access/' + uid),
      room, room.collection('members').doc(uid));
    const g = grant.data(), m = membership.data();
    if (profile.get('accountStatus') !== 'active' || g?.schemaVersion !== 1 ||
        g.scope !== 'synthetic-education' || g.active !== true ||
        typeof g.educator !== 'boolean' || !Number.isSafeInteger(g.learningCount) ||
        g.learningCount < 0 || !Number.isSafeInteger(g.sequence) || g.sequence < 0 ||
        typeof g.recipient !== 'string' || !/^[a-f0-9]{16}$/.test(g.recipient) ||
        course.get('schemaVersion') !== 1 || course.get('status') !== 'active' ||
        course.get('ownerUid') === uid || m?.schemaVersion !== 1 ||
        m.uid !== uid || m.role !== 'student' || m.classId !== classId ||
        m.status !== 'active' || !stamp(m.joinedAt)) deny();
    const mine = db.collection('activity_logs').where('subjectUid', '==', uid);
    const sessions = await tx.get(mine.where('eventType', '==', 'login').limit(201));
    const activity = await tx.get(mine.where('classId', '==', classId).limit(201));
    // Use separate, explicit windows for this fixture. A login can predate enrollment.
    return {
      account: { subject: uid, class_id: null, rows: project(sessions), start: [auth_time, 0],
        end: stamp(sessions.readTime), snapshot: stamp(sessions.readTime) },
      room: { subject: uid, class_id: classId, rows: project(activity), start: stamp(m.joinedAt),
        coverage_from: stamp(m.eventCoverageV1), end: stamp(activity.readTime),
        snapshot: stamp(activity.readTime) },
    };
  });
  const source = 'import json,sys; from ml.features import aggregate; ' +
    'print(json.dumps({k:aggregate(**v) for k,v in json.load(sys.stdin).items()}))';
  return JSON.parse(execFileSync('python', ['-B', '-E', '-S', '-c', source], {
    input: JSON.stringify(data), encoding: 'utf8', timeout: 15000, windowsHide: true,
    cwd: fileURLToPath(new URL('../', import.meta.url)),
  }));
}
