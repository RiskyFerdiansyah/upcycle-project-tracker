'use strict';

// Server only. The URL is fixed to the Storage emulator. Neither the path
// nor this emulator-only admin credential is ever returned to a client.
async function readBytes(file, size, generation) {
  if (process.env.FIREBASE_STORAGE_EMULATOR_HOST !== '127.0.0.1:39199' ||
      process.env.GCLOUD_PROJECT !== 'demo-upcycle' ||
      file.bucket.name !== 'demo-upcycle.appspot.com' ||
      !Number.isSafeInteger(size) || size < 1 || size > 5242880 ||
      !/^\d+$/.test(generation)) throw Error('Invalid local object');
  const url = new URL('http://127.0.0.1:39199/v0/b/demo-upcycle.appspot.com/o/' +
    encodeURIComponent(file.name));
  url.searchParams.set('alt', 'media');
  url.searchParams.set('generation', generation);
  const response = await fetch(url, {
    headers: { Authorization: 'Bearer owner' }, redirect: 'error',
    signal: AbortSignal.timeout(8000),
  });
  if (response.status !== 200) {
    await response.body?.cancel();
    throw Error('Object unavailable');
  }
  const buffer = Buffer.alloc(size);
  let offset = 0;
  for await (const chunk of response.body) {
    if (offset + chunk.length > size) throw Error('Unexpected object size');
    buffer.set(chunk, offset);
    offset += chunk.length;
  }
  if (offset !== size) throw Error('Incomplete object');
  return buffer;
}

module.exports = { readBytes };
