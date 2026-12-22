// Run only as part of the guarded emulator suite with node --expose-gc.
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';
import { bucket, close } from './publication_fixtures.mjs';
import { channel } from 'node:diagnostics_channel';
import { randomUUID } from 'node:crypto';
import assert from 'node:assert/strict';
const require = createRequire(new URL('../functions/index.js', import.meta.url));
const { readBytes } = require('./publication_bytes');
const sharp = require('sharp');
const data = await sharp(fileURLToPath(new URL('./fixtures/workshop.png', import.meta.url)))
  .resize(1440).jpeg({ quality: 84 }).toBuffer();
const file = bucket.file('benchmark/' + randomUUID());
await file.save(data, { resumable: false, contentType: 'image/jpeg' });
const [{ generation }] = await file.getMetadata();
let gets = 0;
const countGet = ({request}) => {
  if (request.method === 'GET' && request.path.includes('alt=media')) gets++;
};
channel('http.client.request.start').subscribe(countGet);
channel('undici:request:create').subscribe(countGet);
const warnings = new Set();
let count = 0;
process.on('warning', w => {
  if (w.name === 'MaxListenersExceededWarning') {
    count++;
    warnings.add(new WeakRef(w.emitter));
  }
});
for (const [name, read] of [
  ['sdk', async () => (await file.download())[0]],
  ['bounded', () => readBytes(file, data.length, generation)],
]) {
  gets = 0;
  warnings.clear();
  count = 0;
  global.gc();
  const start = process.memoryUsage().heapUsed;
  const samples = [];
  for (let i = 0; i < 16; i++) {
    const before = performance.now();
    assert.deepEqual(await read(), data);
    samples.push(performance.now() - before);
  }
  await new Promise(resolve => setTimeout(resolve, 150));
  global.gc();
  samples.sort((a, b) => a - b);
  console.log('MEDIA', JSON.stringify({ name, gets, reads: samples.length, bytes: data.length,
    medianMs: samples[7].toFixed(2), p95Ms: samples[15].toFixed(2),
    warnings: count, liveWarningRefs: [...warnings].filter(r => r.deref()).length,
    heapDelta: process.memoryUsage().heapUsed - start }));
}
await close();
