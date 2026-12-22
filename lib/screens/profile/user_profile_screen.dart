import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/destinations.dart';
import '../../features/auth/application/session_controller.dart';
import '../../features/auth/domain/session_repository.dart';
import '../../features/education/application/education_providers.dart';
import '../../features/projects/application/project_providers.dart';
import '../../models/project.dart';
import '../../theme/app_theme.dart';
import '../../widgets/project_card.dart';

class UserProfileScreen extends StatelessWidget {
  const UserProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: const UserProfileContent(),
    );
  }
}

class UserProfileContent extends ConsumerStatefulWidget {
  const UserProfileContent({super.key});

  @override
  ConsumerState<UserProfileContent> createState() => _UserProfileContentState();
}

class _UserProfileContentState extends ConsumerState<UserProfileContent> {
  bool _emailUpdates = true;
  bool _projectReminders = false;

  void _openProject(Project project) {
    context.pushNamed(
      AppRoute.projectDetails.name,
      pathParameters: {'projectId': project.id},
    );
  }

  void _openAccountDetails() {
    context.pushNamed(AppRoute.accountDetails.name);
  }

  Future<void> _confirmLogout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You can sign in again at any time.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (shouldLogout != true || !mounted) return;
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(authActionsProvider.notifier).signOut();
      router.goNamed(AppRoute.onboarding.name);
    } on AuthFailure catch (failure) {
      if (messenger.mounted) {
        messenger.showSnackBar(SnackBar(content: Text(failure.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final signingOut = ref.watch(authActionsProvider);
    final prototype = ref.watch(prototypeIdentityProvider);
    final hasSettings = !prototype && ref.watch(isolatedEducationProvider);
    final store = ref.watch(projectStoreProvider);
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final myProjects = store.myProjects;
        final userContributions = store.contributions;
        final completedCount = myProjects
            .where((project) => project.status == ProjectStatus.completed)
            .length;
        final inProgressCount = myProjects
            .where((project) => project.status == ProjectStatus.inProgress)
            .length;

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _ProfileHeader(),
                  const SizedBox(height: 20),
                  Text(
                    'Your activity',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _ActivityCard(
                          count: '${myProjects.length}',
                          label: 'Projects',
                          icon: Icons.folder_open_rounded,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _ActivityCard(
                          count: '$inProgressCount',
                          label: 'In progress',
                          icon: Icons.autorenew_rounded,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _ActivityCard(
                          count: '$completedCount',
                          label: 'Completed',
                          icon: Icons.check_circle_outline_rounded,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'My contributions',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      Text(
                        '${userContributions.length}',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (userContributions.isEmpty)
                    const _EmptyContributionsCard()
                  else
                    ...userContributions.map(
                      (project) => ProjectCard(
                        key: ValueKey('contribution-${project.id}'),
                        project: project,
                        onTap: () => _openProject(project),
                      ),
                    ),
                  const SizedBox(height: 14),
                  Text(
                    'Account settings',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 10),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.outline),
                    ),
                    child: Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      child: Column(
                        children: [
                          ListTile(
                            key: const ValueKey('profile-account-details'),
                            leading: const Icon(Icons.person_outline_rounded),
                            title: const Text('Account details'),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: _openAccountDetails,
                          ),
                          if (hasSettings) ...[
                            const Divider(height: 1, indent: 16, endIndent: 16),
                            ListTile(
                              leading: const Icon(Icons.tune_rounded),
                              title: const Text('Notifications and privacy'),
                              trailing: const Icon(Icons.chevron_right_rounded),
                              onTap: () =>
                                  context.pushNamed(AppRoute.settings.name),
                            ),
                          ],
                          if (prototype) ...[
                            const Divider(height: 1, indent: 16, endIndent: 16),
                            SwitchListTile.adaptive(
                              secondary: const Icon(Icons.email_outlined),
                              title: const Text('Email updates'),
                              value: _emailUpdates,
                              onChanged: (value) =>
                                  setState(() => _emailUpdates = value),
                            ),
                            const Divider(height: 1, indent: 16, endIndent: 16),
                            SwitchListTile.adaptive(
                              secondary: const Icon(
                                Icons.notifications_outlined,
                              ),
                              title: const Text('Project reminders'),
                              value: _projectReminders,
                              onChanged: (value) =>
                                  setState(() => _projectReminders = value),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  OutlinedButton.icon(
                    onPressed: signingOut ? null : _confirmLogout,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.error,
                      side: BorderSide(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                    icon: const Icon(Icons.logout_rounded),
                    label: Text(signingOut ? 'Logging out…' : 'Log out'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ProfileHeader extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(activeSessionProvider);
    if (session == null) return const SizedBox.shrink();
    if (ref.watch(prototypeIdentityProvider)) {
      final demo = ref.watch(demoAccountProvider);
      return ValueListenableBuilder<int>(
        valueListenable: demo.revision,
        builder: (context, _, _) => _header(context, demo.name),
      );
    }
    return _header(
      context,
      session.profile?.displayName ?? session.displayName,
      emailVerified: session.emailVerified,
    );
  }

  Widget _header(
    BuildContext context,
    String name, {
    bool emailVerified = false,
  }) {
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part[0].toUpperCase())
        .join();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.outline),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 34,
            backgroundColor: AppColors.mint,
            child: Text(
              initials.isEmpty ? 'U' : initials,
              style: const TextStyle(
                color: AppColors.primary,
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 4),
                Text(
                  communityMemberLabel,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                if (emailVerified) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Email verified',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({
    required this.count,
    required this.label,
    required this.icon,
  });

  final String count;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.outline),
      ),
      child: Column(
        children: [
          Icon(icon, color: AppColors.primary, size: 21),
          const SizedBox(height: 5),
          Text(count, style: Theme.of(context).textTheme.titleLarge),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _EmptyContributionsCard extends StatelessWidget {
  const _EmptyContributionsCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.mint.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          const Icon(Icons.eco_outlined, color: AppColors.primary, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Projects you create will appear here.',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: AppColors.text),
            ),
          ),
        ],
      ),
    );
  }
}
