import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dart_application/app/firebase_bootstrap.dart';
import 'package:dart_application/core/firebase/firebase_environment.dart';
import 'package:dart_application/core/firebase/firebase_services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _AuthFixture extends Fake implements FirebaseAuth {}

class _FirestoreFixture extends Fake implements FirebaseFirestore {}

FirebaseServices _services() =>
    FirebaseServices(auth: _AuthFixture(), firestore: _FirestoreFixture());

Matcher _failure(FirebaseSetupIssue issue) => isA<FirebaseSetupFailure>()
    .having((failure) => failure.issue, 'issue', issue);

FirebaseEmulatorConfiguration? _resolve(
  FirebaseEnvironment environment, {
  bool isWeb = true,
  TargetPlatform platform = TargetPlatform.android,
}) => environment.resolve(isWeb: isWeb, platform: platform);

Widget _startup(
  FirebaseEnvironment environment,
  InitializeFirebase initializer,
) => ProviderScope(
  overrides: [
    firebaseEnvironmentProvider.overrideWithValue(environment),
    firebaseInitializerProvider.overrideWithValue(initializer),
  ],
  child: const FirebaseBootstrap(
    child: MaterialApp(home: Scaffold(body: Text('Prototype ready'))),
  ),
);

void main() {
  const emulator = FirebaseEnvironment(selection: 'emulator');

  test('emulator is the default and an explicit prototype skips Firebase', () {
    expect(const FirebaseEnvironment.fromDefines().selection, 'emulator');
    expect(_resolve(const FirebaseEnvironment(selection: 'prototype')), isNull);
  });

  test(
    'Android emulator defaults to the host alias and web stays on loopback',
    () {
      final android = _resolve(emulator, isWeb: false)!;
      final web = _resolve(emulator)!;
      expect(android.host, '10.0.2.2');
      expect(web.host, '127.0.0.1');
      expect(web.authPort, 9099);
      expect(web.firestorePort, 8080);
      expect(FirebaseEmulatorConfiguration.projectId, 'demo-upcycle');
    },
  );

  test('explicit loopback and alternate ports work for a native target', () {
    final result = _resolve(
      const FirebaseEnvironment(
        selection: 'emulator',
        host: 'localhost',
        authPort: '9190',
        firestorePort: '8190',
      ),
      isWeb: false,
    )!;
    expect(result.host, '127.0.0.1');
    expect(result.authPort, 9190);
    expect(result.firestorePort, 8190);
  });

  test('hosted mode and unknown modes fail configuration', () {
    for (final selection in ['hosted', 'test', '']) {
      expect(
        () => _resolve(FirebaseEnvironment(selection: selection)),
        throwsA(_failure(FirebaseSetupIssue.invalidEnvironment)),
      );
    }
  });

  test('the endpoint must be local and Android host alias stays native', () {
    for (final host in [
      'https://127.0.0.1',
      'localhost:9099',
      'firestore.googleapis.com',
      '10.0.2.2',
    ]) {
      expect(
        () => _resolve(FirebaseEnvironment(selection: 'emulator', host: host)),
        throwsA(_failure(FirebaseSetupIssue.invalidHost)),
      );
    }
  });

  test('invalid or overlapping ports fail instead of using defaults', () {
    for (final port in ['abc', '0', '-1', '65536', '8080']) {
      expect(
        () => _resolve(
          FirebaseEnvironment(selection: 'emulator', authPort: port),
        ),
        throwsA(_failure(FirebaseSetupIssue.invalidPorts)),
      );
    }
  });

  test('an unsupported native target fails before plugin initialization', () {
    expect(
      () => _resolve(emulator, isWeb: false, platform: TargetPlatform.linux),
      throwsA(_failure(FirebaseSetupIssue.unsupportedPlatform)),
    );
  });

  test(
    'provider exposes only the completed, shared SDK initialization',
    () async {
      final pending = Completer<FirebaseServices>();
      final configured = _services();
      var calls = 0;
      final container = ProviderContainer(
        overrides: [
          firebaseEnvironmentProvider.overrideWithValue(emulator),
          firebaseInitializerProvider.overrideWithValue((configuration) {
            calls++;
            expect(configuration.firestorePort, 8080);
            return pending.future;
          }),
        ],
      );
      addTearDown(container.dispose);

      final first = container.read(firebaseServicesProvider.future);
      final second = container.read(firebaseServicesProvider.future);
      expect(calls, 1);
      expect(container.read(firebaseServicesProvider).isLoading, isTrue);

      pending.complete(configured);
      expect(await first, same(configured));
      expect(await second, same(configured));
      expect(
        container.read(firebaseServicesProvider).requireValue!.auth,
        same(configured.auth),
      );
      expect(
        container.read(firebaseServicesProvider).requireValue!.firestore,
        same(configured.firestore),
      );
    },
  );

  testWidgets('prototype bootstrap skips Firebase and renders immediately', (
    tester,
  ) async {
    await tester.pumpWidget(
      _startup(
        const FirebaseEnvironment(selection: 'prototype'),
        (_) => throw StateError('Unexpected Firebase initialization'),
      ),
    );
    expect(find.text('Prototype ready'), findsOneWidget);
    expect(find.text('Connecting to local Firebase'), findsNothing);
  });

  testWidgets(
    'emulator bootstrap waits until the injectable initializer is ready',
    (tester) async {
      final pending = Completer<FirebaseServices>();
      await tester.pumpWidget(_startup(emulator, (_) => pending.future));
      expect(find.text('Connecting to local Firebase'), findsOneWidget);
      expect(find.text('Prototype ready'), findsNothing);

      pending.complete(_services());
      await tester.pumpAndSettle();
      expect(find.text('Prototype ready'), findsOneWidget);
    },
  );

  testWidgets(
    'SDK failure blocks startup, hides raw diagnostics and permits retry',
    (tester) async {
      var attempts = 0;
      await tester.pumpWidget(
        _startup(emulator, (_) async {
          if (++attempts == 1) throw StateError('Internal test diagnostic');
          return _services();
        }),
      );
      await tester.pumpAndSettle();
      expect(find.text('Local Firebase could not start'), findsOneWidget);
      expect(find.textContaining('Internal test diagnostic'), findsNothing);
      expect(find.text('Prototype ready'), findsNothing);

      await tester.tap(find.widgetWithText(OutlinedButton, 'Retry'));
      await tester.pumpAndSettle();
      expect(attempts, 2);
      expect(find.text('Prototype ready'), findsOneWidget);
    },
  );

  testWidgets('invalid environment blocks startup before accessing the SDK', (
    tester,
  ) async {
    await tester.pumpWidget(
      _startup(
        const FirebaseEnvironment(selection: 'hosted'),
        (_) => throw StateError('Unexpected Firebase initialization'),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Select prototype or emulator mode and restart the app.'),
      findsOneWidget,
    );
    expect(find.text('Prototype ready'), findsNothing);
    expect(find.text('Retry'), findsNothing);
  });
}
