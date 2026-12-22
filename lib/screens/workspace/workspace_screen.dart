import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/destinations.dart';
import '../../core/database/database_types.dart';
import '../../features/auth/application/session_controller.dart';
import '../../features/education/application/education_providers.dart';
import '../../features/education/domain/classroom.dart';
import '../../features/education/presentation/dashboard.dart';
import '../../features/education/presentation/forms.dart';
import '../../features/profile/application/account_profile_controller.dart';
import '../../features/profile/domain/user_record.dart';
import '../../features/profile/domain/user_repository.dart';
import '../../features/workspace/application/workspace_access_provider.dart';
import '../../features/workspace/domain/workspace_access.dart';
import '../../layouts/page_gutter.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/async_content.dart';

class WorkspaceScreen extends ConsumerWidget {
  const WorkspaceScreen({super.key});

  Future<void> _switch(
    BuildContext context,
    WidgetRef ref,
    EducationContext? target,
  ) async {
    final session = ref.read(activeSessionProvider);
    if (session == null || ref.read(accountProfileControllerProvider)) return;
    if (target != null &&
        resolvedWorkspaceAccess(
              ref.read(workspaceAccessProvider),
            )?.allows(target) !=
            true) {
      return;
    }
    final workspace = target == null
        ? WorkspacePreference.community
        : WorkspacePreference.education;
    try {
      if (!ref.read(prototypeIdentityProvider) &&
          (session.profile?.lastWorkspace != workspace ||
              (target != null &&
                  session.profile?.lastEducationContext != target))) {
        await ref
            .read(accountProfileControllerProvider.notifier)
            .save(
              session.accountId,
              UserProfilePatch(
                lastWorkspace: workspace,
                lastEducationContext: target,
              ),
            );
      }
      if (!context.mounted ||
          ref.read(activeSessionProvider)?.accountId != session.accountId) {
        return;
      }
      context.goNamed(switch (target) {
        EducationContext.learning => AppRoute.learning.name,
        EducationContext.teaching => AppRoute.teaching.name,
        null => AppRoute.home.name,
      });
    } on DatabaseFailure catch (failure) {
      if (!context.mounted ||
          ref.read(activeSessionProvider)?.accountId != session.accountId) {
        return;
      }
      final message = failure.issue == DatabaseIssue.accountChanged
          ? 'Your session changed. Sign in again.'
          : 'Your workspace preference could not be saved. Try again.';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = resolvedWorkspaceAccess(ref.watch(workspaceAccessProvider));
    final saving = ref.watch(accountProfileControllerProvider);
    return _WorkspacePage(
      title: 'Switch workspace',
      back: () => AppRoute.home.popOrGo(context),
      children: [
        if (saving) const LinearProgressIndicator(),
        Card(
          child: ListTile(
            leading: const Icon(Icons.recycling_rounded),
            title: const Text('Community'),
            subtitle: const Text(
              'Explore projects and manage your private drafts',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: saving ? null : () => _switch(context, ref, null),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text('Education', style: Theme.of(context).textTheme.titleLarge),
        if (access == null)
          AsyncContent.loading(message: 'Checking Education access')
        else
          Card(
            child: Column(
              children: [
                for (final (contextType, label, icon) in [
                  (
                    EducationContext.learning,
                    'Learning',
                    Icons.school_outlined,
                  ),
                  (
                    EducationContext.teaching,
                    'Teaching',
                    Icons.co_present_outlined,
                  ),
                ])
                  ListTile(
                    leading: Icon(icon),
                    title: Text(label),
                    subtitle: Text(
                      access.allows(contextType)
                          ? 'Open $label'
                          : 'Eligibility required',
                    ),
                    enabled: !saving && access.allows(contextType),
                    onTap: () => _switch(context, ref, contextType),
                  ),
              ],
            ),
          ),
        TextButton(
          onPressed: saving
              ? null
              : () => context.pushNamed(AppRoute.educationAccess.name),
          child: const Text('Education access'),
        ),
      ],
    );
  }
}

class EducationWorkspaceScreen extends ConsumerWidget {
  const EducationWorkspaceScreen({required this.educationContext, super.key});

  final EducationContext? educationContext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = resolvedWorkspaceAccess(ref.watch(workspaceAccessProvider));
    final active = educationContext;
    if (access == null || active == null || !access.allows(active)) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: AsyncContent.loading(message: 'Checking Education access'),
          ),
        ),
      );
    }
    final learning = active == EducationContext.learning;
    if (ref.watch(isolatedEducationProvider)) {
      final role = learning ? ClassRole.student : ClassRole.educator;
      return EducationDashboard(
        role,
        key: ValueKey((ref.watch(activeSessionProvider)?.accountId, role)),
      );
    }
    return _WorkspacePage(
      title: learning ? 'Learning' : 'Teaching',
      children: [
        Text(
          'Education workspace',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          learning
              ? 'Class activities will appear here when enrollment is available.'
              : 'Class management will appear here when Teaching features are available.',
        ),
        const SizedBox(height: AppSpacing.lg),
        OutlinedButton.icon(
          onPressed: () => context.pushNamed(AppRoute.workspaces.name),
          icon: const Icon(Icons.swap_horiz_rounded),
          label: const Text('Switch workspace'),
        ),
        TextButton(
          onPressed: () => context.pushNamed(AppRoute.accountDetails.name),
          child: const Text('Account details'),
        ),
        TextButton(
          onPressed: () => context.goNamed(AppRoute.explore.name),
          child: const Text('Community Gallery'),
        ),
      ],
    );
  }
}

class EducationAccessScreen extends ConsumerWidget {
  const EducationAccessScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final access = resolvedWorkspaceAccess(ref.watch(workspaceAccessProvider));
    final grant = ref.watch(educationAccessProvider).asData?.value;
    return _WorkspacePage(
      title: 'Education access',
      back: () => AppRoute.workspaces.popOrGo(context),
      children: [
        if (access == null)
          AsyncContent.loading(message: 'Checking Education access'),
        Text('Learning', style: Theme.of(context).textTheme.titleLarge),
        if (grant != null)
          JoinClass(
            grant.recipient,
            key: ValueKey(ref.watch(activeSessionProvider)?.accountId),
          )
        else if (access?.learning == true)
          const Text('Your account can open Learning.')
        else ...[
          for (final method in StudentActivationMethod.values)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(method.label),
              subtitle: Text(switch (method) {
                StudentActivationMethod.classJoinCode =>
                  'A reusable code issued for a class.',
                StudentActivationMethod.individualInvitation =>
                  'A single-use invitation for one learner.',
              }),
            ),
          const Text(
            'Enrollment will open when the class service is available.',
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        Text('Teaching', style: Theme.of(context).textTheme.titleLarge),
        Text(
          access?.teaching == true
              ? 'Your account can open Teaching.'
              : 'Educator verification requires review. Applications are currently closed.',
        ),
      ],
    );
  }
}

class _WorkspacePage extends StatelessWidget {
  const _WorkspacePage({
    required this.title,
    required this.children,
    this.back,
  });

  final String title;
  final List<Widget> children;
  final VoidCallback? back;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(title),
      automaticallyImplyLeading: false,
      leading: back == null ? null : BackButton(onPressed: back),
    ),
    body: SafeArea(
      top: false,
      child: PageGutter(
        maxWidth: AppSize.formWidth,
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          children: children,
        ),
      ),
    ),
  );
}
