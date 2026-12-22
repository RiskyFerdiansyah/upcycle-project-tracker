// Imported setup asserts the isolated demo project and four loopback hosts.
// Launch only under b501_local.ps1 with a fresh in-memory emulator instance.
import assert from 'node:assert/strict';
import { setTimeout as sleep } from 'node:timers/promises';
import { db, close } from './publication_fixtures.mjs';
assert.equal(process.env.B501_SUITE, 'review');
await db.doc('publication_environment/local').create({ mode: 'isolated-synthetic-accounts' });
console.log('Local publication review enabled for synthetic accounts. Start the local Flutter build in a second shell.');
console.log('Stop with Ctrl+C. This instance exits after one hour and has no export.');
await close();
await sleep(60 * 60 * 1000);
