import { createRequire } from 'node:module';
const require = createRequire(new URL('../functions/index.js', import.meta.url));
const { authorize, sweep } = require('./publication_cleanup');
authorize();
const { initializeApp, deleteApp } = require('firebase-admin/app');
const app = initializeApp({ projectId: 'demo-upcycle', storageBucket: 'demo-upcycle.appspot.com' });
try {
  console.log(await sweep(require('firebase-admin/firestore').getFirestore(app),
    require('firebase-admin/storage').getStorage(app).bucket()));
} finally {
  await deleteApp(app);
}
