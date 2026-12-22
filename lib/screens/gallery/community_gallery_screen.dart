import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_configuration.dart';
import '../../app/destinations.dart';
import '../../features/projects/application/project_providers.dart';
import '../../layouts/page_gutter.dart';
import '../../models/project.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/async_content.dart';
import '../../widgets/project_card.dart';

class CommunityGalleryScreen extends StatelessWidget {
  const CommunityGalleryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Demo catalog'),
        leading: IconButton(
          onPressed: () => AppRoute.explore.popOrGo(context),
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
        ),
      ),
      body: const CommunityGalleryContent(),
    );
  }
}

class CommunityGalleryContent extends ConsumerStatefulWidget {
  const CommunityGalleryContent({super.key});

  @override
  ConsumerState<CommunityGalleryContent> createState() =>
      _CommunityGalleryContentState();
}

class _CommunityGalleryContentState
    extends ConsumerState<CommunityGalleryContent> {
  static const _categories = [
    'All',
    'Garden',
    'Fashion',
    'Storage',
    'Decor',
    'Other',
  ];

  final _searchController = TextEditingController();
  String _selectedCategory = 'All';
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Project> _filteredProjects(List<Project> gallery) {
    final query = _searchQuery.trim().toLowerCase();

    return gallery.where((project) {
      final matchesCategory =
          _selectedCategory == 'All' || project.category == _selectedCategory;
      final searchableText =
          '${project.title} ${project.description} ${project.materials.join(' ')}'
              .toLowerCase();
      final matchesSearch = query.isEmpty || searchableText.contains(query);

      return matchesCategory && matchesSearch;
    }).toList();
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
        final projects = _filteredProjects(store.gallery);

        return SafeArea(
          top: false,
          child: PageGutter(
            maxWidth: AppSize.listWidth,
            child: CustomScrollView(
              primary: false,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: AppSpacing.sm),
                      TextField(
                        controller: _searchController,
                        onChanged: (value) =>
                            setState(() => _searchQuery = value),
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          labelText: 'Search projects or materials',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _searchQuery.isEmpty
                              ? null
                              : IconButton(
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                  tooltip: 'Clear search',
                                  icon: const Icon(Icons.close_rounded),
                                ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          spacing: AppSpacing.sm,
                          children: [
                            for (final category in _categories)
                              ChoiceChip(
                                label: Text(category),
                                selected: category == _selectedCategory,
                                onSelected: (_) => setState(
                                  () => _selectedCategory = category,
                                ),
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
                            publicDemo
                                ? 'Original project ideas'
                                : 'Ideas to make and share',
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
                        icon: Icons.search_off_rounded,
                        title: 'No projects found',
                        message:
                            'Try another search or choose a different category.',
                      ),
                    ),
                  )
                else
                  SliverList.builder(
                    itemCount: projects.length,
                    itemBuilder: (context, index) => ProjectCard(
                      project: projects[index],
                      onTap: () => _openProject(projects[index]),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
