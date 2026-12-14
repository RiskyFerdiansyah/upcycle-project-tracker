import 'dart:js_interop';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_web/firebase_core_web.dart';
import 'package:firebase_core_web/firebase_core_web_interop.dart' as web_core;

import 'firebase_environment.dart';

@JS('loadUpcycleFirebaseSdk')
external JSPromise<JSAny?> _loadFirebaseSdk(JSString version);

@JS('firebase_auth.getAuth')
external _WebAuth _authForApp(JSObject app);

extension type _WebAuth(JSObject _) implements JSObject {
  external _EmulatorEndpoint? get emulatorConfig;
}

extension type _EmulatorEndpoint(JSObject _) implements JSObject {
  external JSString get host;
  external JSNumber? get port;
}

Future<FirebaseApp> initializeEmulatorApp(
  FirebaseEmulatorConfiguration configuration,
) async {
  await _loadFirebaseSdk(supportedFirebaseJsSdkVersion.toJS).toDart;
  const id = FirebaseEmulatorConfiguration.projectId;
  final jsApp = web_core.initializeApp(
    name: id,
    projectId: id,
    apiKey: 'ADemoProjectApiKey000000000000000000000',
    appId: '1:1:web:1',
    messagingSenderId: '1',
  );
  final app = Firebase.app(id);

  // Firebase.initializeApp on Web waits for Auth to restore its persisted
  // user. Connect in the same turn as Auth initialization, before that lookup.
  final auth = FirebaseAuth.instanceFor(app: app);
  await auth.useAuthEmulator(
    configuration.host,
    configuration.authPort,
    automaticHostMapping: false,
  );
  final endpoint = _authForApp(jsApp.jsObject).emulatorConfig;
  if (endpoint?.host.toDart != configuration.host ||
      endpoint?.port?.toDartInt != configuration.authPort) {
    throw const FirebaseSetupFailure(FirebaseSetupIssue.unavailable);
  }
  return app;
}
