'use strict';

const { createHash } = require('node:crypto');
const { readBytes } = require('./publication_bytes');
const sharp = require('sharp');
const { HttpsError } = require('firebase-functions/v2/https');
const hash = bytes => createHash('sha256').update(bytes).digest('hex');
const bad = () => { throw new HttpsError('failed-precondition', 'Choose valid cover and final photos.', 'photos'); };
const conflict = () => { throw new HttpsError('aborted', 'Photo changed. Preview again.'); };

async function inspect(file, expectedSize, mime) {
  const [meta] = await file.getMetadata();
  if (Number(meta.size) !== expectedSize || meta.contentType !== mime || !meta.generation) bad();
  return String(meta.generation);
}

// The source path and generation are never part of a readable record.
// Recheck generation after download too, including on the emulator.
async function normalize(bytes, type) {
  if (!bytes.length || bytes.length > 5242880 || !['image/jpeg', 'image/png'].includes(type)) bad();
  try {
    const image = sharp(bytes, { failOn: 'warning', limitInputPixels: 4096 ** 2 });
    const info = await image.metadata();
    if (type !== 'image/' + info.format || info.width > 4096 || info.height > 4096 ||
        (info.pages ?? 1) !== 1) bad();
    // Explicit opaque off-white matte. Never copy EXIF, profiles or tokens.
    const encode = (width, quality) => image.clone().rotate().flatten({ background: '#f7f7f0' })
      .resize(width, width, { fit: 'inside', withoutEnlargement: true })
      .jpeg({ quality }).toBuffer();
    for (const quality of [84, 74, 62, 50]) {
      const jpeg = await encode(1440, quality);
      if (jpeg.length <= 768 * 1024) return jpeg;
    }
  } catch { bad(); }
  bad();
}

async function sourcePhotos(bucket, selections) {
  const pins = [];
  const photos = {};
  for (const { slot, path, size, type, pin } of selections) {
    const file = bucket.file(path);
    try {
      const generation = await inspect(file, size, type);
      if (pin && generation !== pin.generation) conflict();
      const bytes = await readBytes(file, size, generation);
      if (pin && hash(bytes) !== pin.digest) conflict();
      if (generation !== await inspect(file, size, type)) conflict();
      if (bytes.length !== size) bad();
      photos[slot] = await normalize(bytes, type);
      if (slot === 'cover') photos.thumbnail = await sharp(photos.cover)
        .resize(600, 600, { fit: 'inside', withoutEnlargement: true }).jpeg({ quality: 84 }).toBuffer();
      pins.push({ generation, digest: hash(bytes) });
    } catch (error) {
      if (error instanceof HttpsError) throw error;
      bad();
    }
  }
  if (pins[0].digest === pins[1].digest || photos.cover.equals(photos.result)) bad();
  return { pins, photos };
}

async function readCopy(bucket, copy) {
  const file = bucket.file(copy.path);
  if (await inspect(file, copy.size, 'image/jpeg') !== copy.generation) conflict();
  const bytes = await readBytes(file, copy.size, copy.generation);
  if (await inspect(file, copy.size, 'image/jpeg') !== copy.generation) conflict();
  if (hash(bytes) !== copy.digest) conflict();
  return bytes;
}

// A durable, request-specific prefix is reserved before the first write.
// Exact retries reuse only matching objects. Never overwrite another version.
async function stageCopies(bucket, prefix, photos, checkpoint = async () => {}) {
  const copies = {};
  for (const [slot, bytes] of Object.entries(photos)) {
    const path = prefix + '/' + slot + '.jpg';
    const file = bucket.file(path);
    await checkpoint(slot);
    if (!(await file.exists())[0]) {
      try {
        await file.save(bytes, {
          resumable: false, preconditionOpts: { ifGenerationMatch: 0 },
          metadata: { contentType: 'image/jpeg', cacheControl: 'private, no-store' },
        });
      } catch (error) {
        if (error.code !== 412) throw error;
      }
    }
    const generation = await inspect(file, bytes.length, 'image/jpeg');
    const copy = { path, size: bytes.length, digest: hash(bytes), generation };
    await readCopy(bucket, copy);
    await checkpoint(slot, copy);
    copies[slot] = copy;
  }
  return copies;
}

async function verifyPins(bucket, selections, pins, copies) {
  for (const [index, { path, size, type }] of selections.entries()) {
    if (await inspect(bucket.file(path), size, type) !== pins[index].generation) conflict();
  }
  for (const copy of Object.values(copies)) {
    if (await inspect(bucket.file(copy.path), copy.size, 'image/jpeg') !== copy.generation) conflict();
  }
}

module.exports = { hash, normalize, sourcePhotos, stageCopies, verifyPins, readCopy };
