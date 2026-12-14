import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import 'firebase_environment.dart';

Future<FirebaseApp> initializeEmulatorApp(
  FirebaseEmulatorConfiguration configuration,
) => Firebase.initializeApp(
  // The native Firestore delegate looks up the default app during setup.
  name: defaultTargetPlatform == TargetPlatform.android
      ? defaultFirebaseAppName
      : null,
  demoProjectId: FirebaseEmulatorConfiguration.projectId,
);
