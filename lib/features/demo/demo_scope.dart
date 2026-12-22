import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_configuration.dart';
import '../../app/destinations.dart';
import '../../core/firebase/firebase_services.dart';
import '../../layouts/page_gutter.dart';
import '../../theme/app_tokens.dart';
import '../auth/application/session_controller.dart';
import '../auth/domain/session_repository.dart';
import '../projects/application/private_project_providers.dart';
import 'demo_projects.dart';

class DemoScope extends StatelessWidget {
  const DemoScope({required this.child, super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) => ProviderScope(
    overrides: [
      firebaseServicesProvider.overrideWith((_) async => null),
      sessionRepositoryProvider.overrideWith(
        (_) => throw const AuthFailure(AuthIssue.unavailable),
      ),
      activeSessionProvider.overrideWithValue(
        AppSession(accountId: demoUid, displayName: 'Sam'),
      ),
    ],
    child: child,
  );
}

class DemoNotice extends ConsumerWidget {
  const DemoNotice({required this.child, super.key});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    children: [
      Material(
        color: AppColors.primary,
        child: SafeArea(
          bottom: false,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: ValueListenableBuilder(
              valueListenable: ref.watch(demoProjectsProvider).persistent,
              builder: (_, saved, _) => Text.rich(
                TextSpan(
                  children: [
                    const TextSpan(
                      text: '$betaLabel  ·  ',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const TextSpan(text: 'Demo with illustrative projects. '),
                    TextSpan(
                      text: saved
                          ? 'Saved in this browser only. '
                          : 'Changes reset on reload. ',
                    ),
                    const TextSpan(
                      text:
                          'No cloud sync. Avoid personal or sensitive details.',
                    ),
                  ],
                ),
                textAlign: TextAlign.center,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: Colors.white),
              ),
            ),
          ),
        ),
      ),
      Expanded(child: child),
    ],
  );
}

class DemoProfile extends ConsumerWidget {
  const DemoProfile({super.key});

  Future<void> _reset(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Reset demo data?'),
        content: const Text(
          'Remove all demo projects saved in this browser, including completed projects? The sample tutorials will stay.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Reset projects'),
          ),
        ],
      ),
    );
    if (!context.mounted || confirmed != true) return;
    final repo = ref.read(demoProjectsProvider)..reset();
    ref.invalidate(privateProjectsProvider);
    ref.invalidate(privateProjectProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          repo.persistent.value
              ? 'Demo projects removed from this browser.'
              : 'Session reset. Browser storage is unavailable.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    return PageGutter(
      maxWidth: AppSize.listWidth,
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.md,
                children: [
                  const CircleAvatar(
                    backgroundColor: AppColors.mint,
                    child: Icon(Icons.eco_outlined),
                  ),
                  Text('Sam · Demo profile', style: text.headlineSmall),
                  const Text(
                    'Everyone explores as Sam. Anyone using this browser profile can see your demo projects. Use sample details only.',
                  ),
                  FilledButton.icon(
                    onPressed: () => context.goNamed(AppRoute.projects.name),
                    icon: const Icon(Icons.folder_outlined),
                    label: const Text('View My Projects'),
                  ),
                  const Divider(),
                  Text('About this demo', style: text.titleLarge),
                  const Text(
                    'The tutorials and creators are illustrative. Accounts, photo uploads, publishing, remakes, social features, Education and predictions are unavailable.',
                  ),
                  TextButton(
                    onPressed: () => context.goNamed(AppRoute.onboarding.name),
                    child: const Text('Replay introduction'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _reset(context, ref),
                    icon: const Icon(Icons.restart_alt),
                    label: const Text('Reset Demo Data'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
