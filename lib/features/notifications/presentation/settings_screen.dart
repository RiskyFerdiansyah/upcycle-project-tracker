import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/destinations.dart';
import '../../../layouts/page_gutter.dart';
import '../../../theme/app_tokens.dart';
import '../../education/application/education_providers.dart';
import 'notice_preferences.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final local = ref.watch(isolatedEducationProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        leading: BackButton(onPressed: () => AppRoute.profile.popOrGo(context)),
      ),
      body: SafeArea(
        child: PageGutter(
          maxWidth: AppSize.formWidth,
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!local)
                  const Text(
                    'These settings are available only in the local test environment.',
                  )
                else ...[
                  const NoticePreferences(),
                  const Divider(height: AppSpacing.xxl),
                  Semantics(
                    header: true,
                    child: Text(
                      'Sharing and retention',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  const Text(
                    'Projects start private. Sharing a class project requires your consent and educator approval for the same version. Open the project to withdraw consent. This removes the shared version from the gallery.',
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      icon: const Icon(Icons.folder_outlined),
                      onPressed: () =>
                          context.pushNamed(AppRoute.projects.name),
                      label: const Text('Review my projects'),
                    ),
                  ),
                  const Text(
                    'Only eligible private drafts can be deleted. Submissions, feedback and managed records are retained. Account deletion and automatic cleanup are unavailable while retention rules await approval.',
                  ),
                  const SizedBox(height: AppSpacing.md),
                  const Text(
                    'Use synthetic data only. This local test records sign-ins and class activity for progress review. Grades and feedback stay out of notifications. Predictions are off.',
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
