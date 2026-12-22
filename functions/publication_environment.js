'use strict';

// No client flag or token claim can substitute for the isolated server.
function isolated(env = process.env) {
  return env.GCLOUD_PROJECT === 'demo-upcycle' &&
    env.FIRESTORE_EMULATOR_HOST === '127.0.0.1:38080' &&
    env.FIREBASE_AUTH_EMULATOR_HOST === '127.0.0.1:39099' &&
    env.FIREBASE_STORAGE_EMULATOR_HOST === '127.0.0.1:39199';
}
function localFunction(env = process.env) {
  return isolated(env) && env.FUNCTIONS_EMULATOR === 'true';
}

module.exports = { isolated, localFunction };
