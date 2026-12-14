import 'package:dart_application/app/app.dart';
import 'package:dart_application/app/app_configuration.dart';
import 'package:dart_application/app/router.dart';
import 'package:dart_application/features/auth/application/session_controller.dart';
import 'package:dart_application/features/auth/data/demo_account.dart';
import 'package:dart_application/core/firebase/firebase_environment.dart';
import 'package:dart_application/core/firebase/firebase_services.dart';
import 'package:dart_application/features/projects/application/project_providers.dart';
import 'package:dart_application/features/projects/application/project_documentation_providers.dart';
import 'package:dart_application/features/projects/data/prototype_project_store.dart';
import 'package:dart_application/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const fixtureEmail = 'demo@example.test';
const fixturePassword = 'synthetic-test-password';

Widget testApp({
  String? initialLocation,
  bool signedIn = false,
  void Function(PrototypeProjectStore)? arrangeProjects,
  SessionController? sessionController,
  TransitionBuilder? builder,
  PickProjectImage? pickImage,
}) {
  return ProviderScope(
    key: UniqueKey(),
    overrides: [
      appConfigurationProvider.overrideWithValue(
        AppConfiguration(initialLocation: initialLocation),
      ),
      firebaseEnvironmentProvider.overrideWithValue(
        const FirebaseEnvironment(selection: 'prototype'),
      ),
      demoAccountProvider.overrideWith((ref) {
        final account = DemoAccountStore()
          ..register(
            name: 'Demo User',
            email: fixtureEmail,
            password: fixturePassword,
          );
        if (!signedIn) account.signOut();
        ref.onDispose(account.dispose);
        return account;
      }),
      if (arrangeProjects != null)
        projectStoreProvider.overrideWith((ref) {
          ref.watch(
            activeSessionProvider.select((session) => session?.accountId),
          );
          final store = PrototypeProjectStore();
          arrangeProjects(store);
          ref.onDispose(store.dispose);
          return store;
        }),
      if (pickImage != null)
        pickProjectImageProvider.overrideWithValue(pickImage),
      if (sessionController != null)
        sessionControllerProvider.overrideWith(() => sessionController),
    ],
    child: builder == null
        ? const UpcycleApp()
        : Consumer(
            builder: (context, ref, _) => MaterialApp.router(
              theme: AppTheme.light,
              routerConfig: ref.watch(appRouterProvider),
              builder: builder,
            ),
          ),
  );
}
