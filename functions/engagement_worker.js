'use strict';
const { spawn } = require('node:child_process');
const { randomBytes } = require('node:crypto');
const { once } = require('node:events');
const { resolve } = require('node:path');
const { localOnly } = require('./engagement_service');
async function startService() {
  localOnly();
  const key = randomBytes(32);
  const child = spawn('python', ['-E', '-B', '-m', 'ml.service'], {
    cwd: resolve(__dirname, '..'), windowsHide: true,
    stdio: ['pipe', 'pipe', 'inherit'],
  });
  const exited = once(child, 'exit');
  const stop = async () => {
    if (child.exitCode === null && child.signalCode === null) child.kill();
    await exited;
  };
  const timer = setTimeout(() => child.kill(), 6000);
  try {
    child.stdin.on('error', () => child.kill());
    child.stdin.end(key);
    const line = await Promise.race([once(child.stdout, 'data'), exited.then(() => null)]);
    const port = Number(line?.[0]);
    if (!Number.isInteger(port) || port < 1 || port > 65535) throw new Error('Service startup failed');
    return { key, port, stop };
  } catch (error) {
    await stop();
    throw error;
  } finally {
    clearTimeout(timer);
  }
}

module.exports = { startService };
