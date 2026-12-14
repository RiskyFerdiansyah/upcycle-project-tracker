import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/firebase/firebase_environment.dart';
import '../core/firebase/firebase_services.dart';
import '../theme/app_theme.dart';
import '../widgets/async_content.dart';

class FirebaseBootstrap extends ConsumerWidget {
  const FirebaseBootstrap({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(firebaseEnvironmentProvider).isPrototype) return child;

    // Follow the current attempt while retrying, including after a timeout.
    return ref
        .watch(firebaseServicesProvider)
        .when(
          skipLoadingOnRefresh: false,
          data: (_) => child,
          loading: () => _status(
            AsyncContent.loading(message: 'Connecting to local Firebase'),
          ),
          error: (error, _) {
            final issue = error is FirebaseSetupFailure
                ? error
                : const FirebaseSetupFailure(FirebaseSetupIssue.unavailable);
            const title = 'Local Firebase could not start';
            final message = switch (issue.issue) {
              FirebaseSetupIssue.invalidEnvironment =>
                'Select prototype or emulator mode and restart the app.',
              FirebaseSetupIssue.invalidHost ||
              FirebaseSetupIssue.invalidPorts =>
                'Check the local emulator host and ports and restart the app.',
              FirebaseSetupIssue.unsupportedPlatform =>
                'Use a Flutter target that supports the Firebase plugins or select prototype mode.',
              FirebaseSetupIssue.wrongProject =>
                'Check that the app is using the Upcycle demo project.',
              FirebaseSetupIssue.timeout || FirebaseSetupIssue.unavailable =>
                'Check that local Firebase development is available and try again.',
            };
            return _status(
              issue.canRetry
                  ? AsyncContent.error(
                      title: title,
                      message: message,
                      onRetry: () => ref.invalidate(firebaseServicesProvider),
                    )
                  : AsyncContent.empty(
                      title: title,
                      message: message,
                      icon: Icons.settings_outlined,
                    ),
            );
          },
        );
  }

  Widget _status(Widget state) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    // Leave the platform's initial URL for GoRouter once Firebase is ready.
    builder: (_, _) => Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppSize.formWidth),
              child: state,
            ),
          ),
        ),
      ),
    ),
  );
}
