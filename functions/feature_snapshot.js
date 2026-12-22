'use strict';

// Private, synthetic projection shared with the B7-01 learner probe.
const { execFile } = require('node:child_process');
const { Timestamp } = require('firebase-admin/firestore');
const { valid } = require('./learning_events');
const { localOnly } = require('./engagement_service');
const stamp = t => t instanceof Timestamp ? [t.seconds, t.nanoseconds] : null;

function project(query) {
  if (query.size > 200) return Array(201).fill(null);
  return query.docs.map(doc => {
    const event = doc.data();
    // Never pass an unexpected field, raw content or credential to Python.
    if (!valid(event, doc.id) || !/^[a-f0-9]{64}$/.test(event.sourceRef)) return null;
    for (const k of ['occurredAt', 'receivedAt', 'createdAt']) event[k] = stamp(event[k]);
    return [doc.id, event];
  });
}

function aggregateMany(snapshots) {
  localOnly();
  // Keep the original v1 inputs on the trusted host. Only class counts and
  // their coverage leave this process for the authenticated service.
  const source = 'import json,sys; from ml.features import aggregate; ' +
    'print(json.dumps([aggregate(**row) for row in json.load(sys.stdin)]))';
  return new Promise((resolve, reject) => {
    const fail = () => reject(new Error('Feature snapshot unavailable'));
    const child = execFile('python', ['-B', '-E', '-S', '-c', source], {
      cwd: require('node:path').resolve(__dirname, '..'), timeout: 5000,
      windowsHide: true, maxBuffer: 256 * 1024,
    }, (error, stdout) => {
      if (error) return fail();
      try {
        resolve(JSON.parse(stdout));
      } catch {
        fail();
      }
    });
    child.stdin.on('error', fail);
    child.stdin.end(JSON.stringify(snapshots));
  });
}

async function aggregate(snapshot) {
  return (await aggregateMany([snapshot]))[0];
}

module.exports = { stamp, project, aggregate, aggregateMany };
