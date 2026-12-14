import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/destinations.dart';
import '../../features/auth/application/session_controller.dart';
import '../../features/projects/application/project_providers.dart';
import '../../features/projects/data/prototype_project_store.dart';
import '../../layouts/page_gutter.dart';
import '../../models/project.dart';
import '../../theme/app_theme.dart';
import '../../widgets/floating_pill_navigation_bar.dart';
import '../../widgets/project_card.dart';

class HomeDashboard extends StatelessWidget {
  const HomeDashboard({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    const titles = ['Upcycle', 'Community Gallery', 'My Projects', 'Profile'];
    final index = navigationShell.currentIndex;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Icon(Icons.recycling_rounded, size: 23),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                titles[index],
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            onPressed: () => context.pushNamed(AppRoute.workspaces.name),
            tooltip: 'Switch workspace',
            icon: const Icon(Icons.swap_horiz_rounded),
          ),
          if (index != 3)
            IconButton(
              onPressed: () => context.pushNamed(AppRoute.createProject.name),
              tooltip: 'Create project',
              icon: const Icon(Icons.add_circle_outline_rounded),
            ),
        ],
      ),
      body: navigationShell,
      bottomNavigationBar: FloatingPillNavigationBar(
        selectedIndex: index,
        onDestinationSelected: (index) => navigationShell.goBranch(index),
      ),
    );
  }
}

class HomeDashboardContent extends ConsumerWidget {
  const HomeDashboardContent({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final store = ref.watch(projectStoreProvider);
    final prototype = ref.watch(prototypeIdentityProvider);
    final session = ref.watch(activeSessionProvider);
    final demo = prototype ? ref.watch(demoAccountProvider) : null;
    return ListenableBuilder(
      listenable: Listenable.merge([store, demo?.revision]),
      builder: (context, _) => _buildContent(
        context,
        store,
        prototype,
        (demo?.name ?? session?.profile?.displayName ?? session?.displayName)
            ?.trim(),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    PrototypeProjectStore store,
    bool prototype,
    String? displayName,
  ) {
    void onExplore() => context.goNamed(AppRoute.explore.name);
    final featuredProjects = store.gallery.take(3);
    final myProjects = store.myProjects;
    final completedCount = myProjects
        .where((project) => project.status == ProjectStatus.completed)
        .length;

    return SafeArea(
      top: false,
      child: PageGutter(
        maxWidth: AppSize.workspaceWidth,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(
            top: AppSpacing.md,
            bottom: AppSpacing.xl,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                displayName == null || displayName.isEmpty
                    ? 'Hello!'
                    : 'Hello, $displayName!',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'What will you make today?',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.lg),
              _InspirationBanner(onExplore: onExplore),
              const SizedBox(height: AppSpacing.xl),
              if (prototype) ...[
                Text(
                  'Your progress',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: _ProgressCard(
                        icon: Icons.lightbulb_outline_rounded,
                        count: '${myProjects.length}',
                        label: 'Projects tracked',
                        color: AppColors.mint,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: _ProgressCard(
                        icon: Icons.check_circle_outline_rounded,
                        count: '$completedCount',
                        label: 'Completed',
                        color: AppColors.warmSurface,
                      ),
                    ),
                  ],
                ),
              ] else
                OutlinedButton.icon(
                  onPressed: () => context.goNamed(AppRoute.projects.name),
                  icon: const Icon(Icons.folder_outlined),
                  label: const Text('View My Projects'),
                ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      prototype ? 'Featured projects' : 'Demo projects',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  TextButton(
                    onPressed: onExplore,
                    child: const Text('See all'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  spacing: AppSpacing.md,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final project in featuredProjects)
                      SizedBox(
                        width: AppSize.featuredCardWidth,
                        child: ProjectCard(project: project),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              _SustainabilityNote(onExplore: onExplore),
            ],
          ),
        ),
      ),
    );
  }
}

class _InspirationBanner extends StatelessWidget {
  const _InspirationBanner({required this.onExplore});

  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        borderRadius: AppRadius.dialog,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, AppColors.forestHighlight],
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.16),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Give old things a new life',
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: colors.onPrimary,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Find a simple project and start creating.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onPrimary,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                TextButton.icon(
                  onPressed: onExplore,
                  style:
                      TextButton.styleFrom(
                        foregroundColor: colors.onPrimary,
                        padding: EdgeInsets.zero,
                      ).copyWith(
                        side: AppInteraction.focusSide(colors.onPrimary),
                        overlayColor: AppInteraction.overlay(colors.onPrimary),
                      ),
                  icon: const Icon(Icons.explore_outlined, size: 18),
                  label: const Text('Explore ideas'),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Container(
            width: 70,
            height: 70,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.eco_rounded,
              color: AppColors.mint,
              size: 42,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({
    required this.icon,
    required this.count,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String count;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: AppRadius.card,
        border: Border.all(color: AppColors.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color,
              borderRadius: AppRadius.input,
            ),
            child: Icon(icon, color: AppColors.primary, size: 23),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(count, style: Theme.of(context).textTheme.titleLarge),
                Text(label, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SustainabilityNote extends StatelessWidget {
  const _SustainabilityNote({required this.onExplore});

  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.warmSurface,
        borderRadius: AppRadius.card,
      ),
      child: Row(
        children: [
          const Icon(Icons.public_rounded, color: AppColors.primary, size: 26),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              'Small acts of reuse support responsible consumption.',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: AppColors.text),
            ),
          ),
          IconButton(
            onPressed: onExplore,
            tooltip: 'Explore projects',
            color: AppColors.primary,
            icon: const Icon(Icons.arrow_forward_rounded),
          ),
        ],
      ),
    );
  }
}
