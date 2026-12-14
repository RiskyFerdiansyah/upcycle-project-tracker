import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'firebase_environment.dart';
import 'firebase_emulator_app.dart'
    if (dart.library.js_interop) 'firebase_emulator_app_web.dart';

class FirebaseServices {
  const FirebaseServices({
    required this.auth,
    required this.firestore,
    this.storage,
    this.configuration,
  });

  final FirebaseAuth auth;
  final FirebaseFirestore firestore;
  final FirebaseStorage? storage;
  final FirebaseEmulatorConfiguration? configuration;
}

typedef InitializeFirebase =
    Future<FirebaseServices> Function(
      FirebaseEmulatorConfiguration configuration,
    );

final firebaseEnvironmentProvider = Provider<FirebaseEnvironment>(
  (ref) => const FirebaseEnvironment.fromDefines(),
);

final firebaseInitializerProvider = Provider<InitializeFirebase>(
  (ref) => _FlutterFireInitializer().initialize,
);

/// Exposes clients only after both SDKs are configured for the demo project.
final firebaseServicesProvider = FutureProvider<FirebaseServices?>((ref) async {
  final configuration = ref
      .watch(firebaseEnvironmentProvider)
      .resolve(isWeb: kIsWeb, platform: defaultTargetPlatform);
  if (configuration == null) return null;
  return ref.watch(firebaseInitializerProvider)(configuration);
});

class _FlutterFireInitializer {
  Future<FirebaseServices>? _initialization;

  Future<FirebaseServices> initialize(
    FirebaseEmulatorConfiguration configuration,
  ) {
    // A timeout limits startup UI waiting. Retry still shares any in-flight SDK
    // initialization so callers cannot create or configure competing instances.
    final initialization = _initialization ??= _configure(configuration)
        .onError((Object error, StackTrace _) {
          _initialization = null;
          if (error is FirebaseSetupFailure) throw error;
          throw const FirebaseSetupFailure(FirebaseSetupIssue.unavailable);
        });
    return initialization.timeout(
      const Duration(seconds: 20),
      onTimeout: () =>
          throw const FirebaseSetupFailure(FirebaseSetupIssue.timeout),
    );
  }

  Future<FirebaseServices> _configure(
    FirebaseEmulatorConfiguration configuration,
  ) async {
    final app = await initializeEmulatorApp(configuration);
    if (app.options.projectId != FirebaseEmulatorConfiguration.projectId) {
      throw const FirebaseSetupFailure(FirebaseSetupIssue.wrongProject);
    }

    final firestore = FirebaseFirestore.instanceFor(app: app);
    firestore.useFirestoreEmulator(
      configuration.host,
      configuration.firestorePort,
      automaticHostMapping: false,
    );
    final auth = FirebaseAuth.instanceFor(app: app);
    await auth.useAuthEmulator(
      configuration.host,
      configuration.authPort,
      automaticHostMapping: false,
    );
    // FlutterFire Storage cannot bind an emulator on Windows. Keep Storage
    // inaccessible there so an operation cannot fall back to hosted Storage.
    FirebaseStorage? storage;
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.windows) {
      storage = FirebaseStorage.instanceFor(
        app: app,
        bucket: FirebaseEmulatorConfiguration.storageBucket,
      );
      await storage.useStorageEmulator(
        configuration.host,
        configuration.storagePort,
        automaticHostMapping: false,
      );
    }
    return FirebaseServices(
      auth: auth,
      firestore: firestore,
      storage: storage,
      configuration: configuration,
    );
  }
}
