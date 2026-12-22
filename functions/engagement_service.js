'use strict';

// Local server-to-server adapter. No endpoints, model choices or counts from clients.
const { createHmac, randomBytes, timingSafeEqual } = require('node:crypto');
const { request } = require('node:http');
const { isolated } = require('./publication_environment');

const path = '/v1/engagement/predict';
const featureSchemaVersion = 'upcycle.descriptive.v1';
const modelVersion = 'moodle.app2.ann-initial.v1';
const unavailable = () => new Error('Eligibility service unavailable');
const mac = (key, body) => createHmac('sha256', key).update(body).digest('hex');

function localOnly() {
  if (!isolated() || !['b702', 'b703', 'b703chrome'].includes(process.env.B501_SUITE)) throw unavailable();
}

function outcome(status, reasonCode) {
  return (status === 'insufficient_data' && reasonCode === 'coverage_gap') ||
    (status === 'incompatible_data' && ['native_units', 'source_integrity'].includes(reasonCode));
}

function verify(key, nonce, response, raw, input, aggregate) {
  const proof = response.headers['x-service-proof'];
  if (response.statusCode !== 200 || response.headers['content-type'] !== 'application/json' ||
      typeof proof !== 'string' || !/^[a-f0-9]{64}$/.test(proof) ||
      !timingSafeEqual(Buffer.from(proof), Buffer.from(mac(key, 'response\n' + nonce + '\n' + raw)))) {
    throw unavailable();
  }
  const data = JSON.parse(raw);
  const { status, reasonCode } = data;
  const covered = Object.values(aggregate.coverage).every(value => value === 'covered');
  // Require the exact canonical reply. Reject duplicates, extensions and any classification.
  if (raw !== JSON.stringify({ requestId: input.requestId, featureSchemaVersion, modelVersion,
    status, reasonCode }) || !outcome(status, reasonCode) || status !== aggregate.candidate_status ||
    (reasonCode === 'native_units') !== covered) throw unavailable();
  return { status, reasonCode };
}

function service({ port, key, timeoutMs = 2500 }) {
  localOnly();
  if (!Number.isInteger(port) || port < 1 || port > 65535 || !Buffer.isBuffer(key) ||
      key.length !== 32 || !Number.isInteger(timeoutMs) || timeoutMs < 1 || timeoutMs > 5000) {
    throw unavailable();
  }
  return async (job, aggregate) => {
    localOnly();
    if (aggregate.scope !== 'class' || aggregate.version !== featureSchemaVersion) throw unavailable();
    const input = {
      requestId: job.requestId,
      subjectRef: mac(key, 'member\n' + job.classId + '\n' + job.memberId),
      scopeRef: mac(key, 'class\n' + job.classId),
      windowStart: job.windowStart, windowEnd: job.windowEnd, featureSchemaVersion, modelVersion,
      features: { counts: aggregate.counts, coverage: aggregate.coverage },
    };
    const body = JSON.stringify(input);
    const issued = Math.floor(Date.now() / 1000);
    const nonce = randomBytes(16).toString('hex');
    const auth = mac(key, ['POST', path, issued, nonce, body].join('\n'));
    // One bounded attempt. No redirects, implicit retries or fallback result.
    return new Promise((resolve, reject) => {
      const req = request({ host: '127.0.0.1', port, path, method: 'POST', agent: false,
        headers: { 'Content-Type': 'application/json', 'Content-Length': Buffer.byteLength(body),
          'X-Service-Auth': [issued, nonce, auth].join('.') } });
      const timer = setTimeout(fail, timeoutMs);
      function fail() {
        clearTimeout(timer);
        req.destroy();
        reject(unavailable());
      }
      req.on('error', fail);
      req.on('response', res => {
        let raw = '';
        res.on('error', fail);
        res.on('data', chunk => {
          raw += chunk.toString('latin1');
          if (raw.length > 1024) fail();
        });
        res.on('end', () => {
          clearTimeout(timer);
          try {
            resolve(verify(key, nonce, res, raw, input, aggregate));
          } catch {
            fail();
          }
        });
      });
      req.end(body);
    });
  };
}

module.exports = { featureSchemaVersion, modelVersion, service, outcome, localOnly };
