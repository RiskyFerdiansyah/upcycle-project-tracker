import 'package:flutter/foundation.dart';

import '../errors/app_failure.dart';

enum FirebaseSetupIssue {
  invalidEnvironment,
  invalidHost,
  invalidPorts,
  unsupportedPlatform,
  wrongProject,
  unavailable,
  timeout,
}

final class FirebaseSetupFailure extends AppFailure {
  const FirebaseSetupFailure(this.issue);

  final FirebaseSetupIssue issue;

  bool get canRetry =>
      issue == FirebaseSetupIssue.unavailable ||
      issue == FirebaseSetupIssue.timeout;
}

class FirebaseEnvironment {
  const FirebaseEnvironment({
    this.selection = 'emulator',
    this.host = '',
    this.authPort = '9099',
    this.firestorePort = '8080',
    this.storagePort = '9199',
    this.functionsPort = '5001',
  });

  const FirebaseEnvironment.fromDefines()
    : selection = const String.fromEnvironment(
        'UPCYCLE_FIREBASE_ENV',
        defaultValue: 'emulator',
      ),
      host = const String.fromEnvironment('UPCYCLE_FIREBASE_HOST'),
      authPort = const String.fromEnvironment(
        'UPCYCLE_FIREBASE_AUTH_PORT',
        defaultValue: '9099',
      ),
      firestorePort = const String.fromEnvironment(
        'UPCYCLE_FIREBASE_FIRESTORE_PORT',
        defaultValue: '8080',
      ),
      storagePort = const String.fromEnvironment(
        'UPCYCLE_FIREBASE_STORAGE_PORT',
        defaultValue: '9199',
      ),
      functionsPort = const String.fromEnvironment(
        'UPCYCLE_FIREBASE_FUNCTIONS_PORT',
        defaultValue: '5001',
      );

  final String selection;
  final String host;
  final String authPort;
  final String firestorePort;
  final String storagePort;
  final String functionsPort;

  bool get isPrototype => selection == 'prototype';
  bool get isDemo => selection == 'demo';

  FirebaseEmulatorConfiguration? resolve({
    required bool isWeb,
    required TargetPlatform platform,
  }) {
    if (isPrototype || isDemo) return null;
    if (selection != 'emulator') {
      throw const FirebaseSetupFailure(FirebaseSetupIssue.invalidEnvironment);
    }
    if (!isWeb &&
        (platform == TargetPlatform.linux ||
            platform == TargetPlatform.fuchsia)) {
      throw const FirebaseSetupFailure(FirebaseSetupIssue.unsupportedPlatform);
    }

    final defaultHost = !isWeb && platform == TargetPlatform.android
        ? '10.0.2.2'
        : '127.0.0.1';
    final configuredHost = host.trim().toLowerCase();
    final resolvedHost = switch (configuredHost) {
      '' => defaultHost,
      'localhost' => '127.0.0.1',
      '127.0.0.1' || '10.0.2.2' => configuredHost,
      _ => throw const FirebaseSetupFailure(FirebaseSetupIssue.invalidHost),
    };

    if (resolvedHost == '10.0.2.2' &&
        (isWeb || platform != TargetPlatform.android)) {
      throw const FirebaseSetupFailure(FirebaseSetupIssue.invalidHost);
    }

    final resolvedAuthPort = _port(authPort);
    final resolvedFirestorePort = _port(firestorePort);
    final resolvedStoragePort = _port(storagePort);
    final resolvedFunctionsPort = _port(functionsPort);
    if ({
          resolvedAuthPort,
          resolvedFirestorePort,
          resolvedStoragePort,
          resolvedFunctionsPort,
        }.length !=
        4) {
      throw const FirebaseSetupFailure(FirebaseSetupIssue.invalidPorts);
    }

    return FirebaseEmulatorConfiguration._(
      host: resolvedHost,
      authPort: resolvedAuthPort,
      firestorePort: resolvedFirestorePort,
      storagePort: resolvedStoragePort,
      functionsPort: resolvedFunctionsPort,
    );
  }

  int _port(String value) {
    final port = int.tryParse(value, radix: 10);
    if (port == null || port < 1 || port > 65535) {
      throw const FirebaseSetupFailure(FirebaseSetupIssue.invalidPorts);
    }
    return port;
  }
}

class FirebaseEmulatorConfiguration {
  const FirebaseEmulatorConfiguration._({
    required this.host,
    required this.authPort,
    required this.firestorePort,
    required this.storagePort,
    required this.functionsPort,
  });

  static const projectId = 'demo-upcycle';
  static const storageBucket = 'demo-upcycle.appspot.com';
  final String host;
  final int authPort;
  final int firestorePort;
  final int storagePort;
  final int functionsPort;
}
