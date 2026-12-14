import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/destinations.dart';
import '../../features/auth/application/session_controller.dart';
import '../../features/projects/application/project_providers.dart';
import '../../layouts/page_gutter.dart';
import '../../models/project.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/async_content.dart';
import '../../widgets/project_card.dart';
import 'private_projects_content.dart';

class MyProjectsScreen extends StatelessWidget {
  const MyProjectsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Projects')),
      body: const MyProjectsContent(),
    );
  }
}

class MyProjectsContent extends ConsumerWidget {
  const MyProjectsContent({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(prototypeIdentityProvider)) {
      return const _PrototypeProjectsContent();
    }
    final accountId = ref.watch(activeSessionProvider)?.accountId;
    if (accountId == null) return const SizedBox.shrink();
    return PrivateProjectsContent(
      key: ValueKey(accountId),
      accountId: accountId,
    );
  }
}

class _PrototypeProjectsContent extends ConsumerStatefulWidget {
  const _PrototypeProjectsContent();

  @override
  ConsumerState<_PrototypeProjectsContent> createState() =>
      _PrototypeProjectsContentState();
}

class _PrototypeProjectsContentState
    extends ConsumerState<_PrototypeProjectsContent> {
  static const _filters = ['All', ...ProjectStatus.all];
  String _selectedFilter = 'All';

  List<Project> _projectsForFilter(List<Project> myProjects) {
    if (_selectedFilter == 'All') return myProjects;
    return myProjects
        .where((project) => project.status == _selectedFilter)
        .toList();
  }

  void _openProject(Project project) {
    context.pushNamed(
      AppRoute.projectDetails.name,
      pathParameters: {'projectId': project.id},
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    final store = ref.watch(projectStoreProvider);
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final projects = _projectsForFilter(store.myProjects);

        return SafeArea(
          top: false,
          child: PageGutter(
            maxWidth: AppSize.listWidth,
            child: CustomScrollView(
              primary: false,
              slivers: [
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Keep your upcycling ideas moving.',
                        style: textTheme.bodyMedium,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          spacing: AppSpacing.sm,
                          children: [
                            for (final filter in _filters)
                              ChoiceChip(
                                label: Text(filter),
                                selected: filter == _selectedFilter,
                                onSelected: (_) =>
                                    setState(() => _selectedFilter = filter),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.md,
                        runSpacing: AppSpacing.xs,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            _selectedFilter == 'All'
                                ? 'All your projects'
                                : _selectedFilter,
                            style: textTheme.titleLarge,
                          ),
                          Text(
                            '${projects.length} projects',
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                  ),
                ),
                if (projects.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: AsyncContent.empty(
                        icon: Icons.folder_open_rounded,
                        title: _selectedFilter == 'All'
                            ? 'No projects yet'
                            : 'No $_selectedFilter projects',
                        message:
                            'Create a project or recreate an idea from the gallery to see it here.',
                      ),
                    ),
                  )
                else
                  SliverList.builder(
                    itemCount: projects.length,
                    itemBuilder: (context, index) {
                      final project = projects[index];
                      return ProjectCard(
                        key: ValueKey(project.id),
                        project: project,
                        showStatus: true,
                        onTap: () => _openProject(project),
                        onStatusChanged: (status) =>
                            store.updateProjectStatus(project, status),
                      );
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
