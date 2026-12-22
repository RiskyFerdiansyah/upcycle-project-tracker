'use strict';

// Read-only synthetic educator projection. No account queries or grade writes.
const { authorizedClass, authorized, snapshot, jobFor, invalid, deny } = require('./engagement_access');
const { history } = require('./engagement');
const { aggregateMany, stamp } = require('./feature_snapshot');
const { service, localOnly, featureSchemaVersion, modelVersion } = require('./engagement_service');
const { startService } = require('./engagement_worker');

const maximumRoster = 200;
const envelope = (classId, name, end) => ({
  classId, name, cutoff: stamp(end), featureSchemaVersion,
});

function row(scope, features) {
  if (features.version !== featureSchemaVersion || features.scope !== 'class' ||
      typeof scope.member.displayName !== 'string' || !scope.member.displayName.trim()) deny();
  return { memberId: scope.memberId, name: scope.member.displayName,
    start: features.start, counts: features.counts, coverage: features.coverage };
}

async function overview(token, classId) {
  return authorizedClass(token, classId, async ({ tx, members, course, learnerScope }) => {
    const roster = await tx.get(members.where('role', '==', 'student')
      .where('status', '==', 'active').limit(maximumRoster + 1));
    const size = course.get('studentCount');
    const header = envelope(classId, course.get('name'), roster.readTime);
    if (!Number.isSafeInteger(size) || size < 0 || roster.size !== Math.min(size, maximumRoster + 1)) deny();
    if (size > maximumRoster) return { ...header, size, rows: null };
    // Never present a roster page, a truncated event stream or a missing value as a whole class.
    const scopes = [], inputs = [];
    for (let i = 0; i < size; i += 12) {
      const batch = await Promise.all(roster.docs.slice(i, i + 12).map(doc => learnerScope(doc, roster.readTime)));
      scopes.push(...batch);
      const data = await Promise.all(batch.map(s => snapshot(s, jobFor(s, roster.readTime))));
      inputs.push(...data.map(d => d.input));
    }
    if (new Set(scopes.map(s => s.memberId)).size !== size) deny();
    const features = size ? await aggregateMany(inputs) : [];
    const rows = scopes.map((s, i) => row(s, features[i]));
    rows.sort((a, b) => a.name.localeCompare(b.name) || a.memberId.localeCompare(b.memberId));
    return { ...header, size, rows };
  });
}

// A failed transport is never converted into an eligibility outcome.
async function availability(job, features, start = startService) {
  let worker;
  try {
    worker = await start();
    return await service(worker)(job, features);
  } catch {
    return { status: 'service_error', reasonCode: 'unavailable' };
  } finally {
    await worker?.stop();
  }
}

async function individual(token, { classId, memberId, cursor }) {
  if (cursor !== null && (typeof cursor !== 'string' || !/^[a-f0-9]{64}$/.test(cursor))) invalid();
  const target = { classId, memberId };
  const { job, input, header, scopeRow } = await authorized(token, target, async scope => {
    const job = jobFor(scope, scope.readTime);
    const { input } = await snapshot(scope, job);
    return { job, input, header: envelope(classId, scope.className, scope.readTime),
      scopeRow: { memberId, member: { displayName: scope.member.displayName } } };
  });
  const [features] = await aggregateMany([input]);
  const current = await availability(job, features);
  // A fresh live authorization after the service call also gates the observed data.
  const page = await history(token, { ...target, after: cursor });
  const checks = page.rows.map(r => ({ start: r.windowStart, end: r.windowEnd,
    createdAt: r.createdAt, status: r.status, reasonCode: r.reasonCode, modelVersion: r.modelVersion }));
  return { ...header, learner: row(scopeRow, features), modelVersion, current, checks, next: page.next };
}

async function query(token, data) {
  localOnly();
  if (!['b703', 'b703chrome'].includes(process.env.B501_SUITE)) deny();
  if (data.operation === 'classAnalytics') return overview(token, data.classId);
  if (data.operation === 'learnerAnalytics') return individual(token, data);
  invalid();
}

module.exports = { query, availability };
