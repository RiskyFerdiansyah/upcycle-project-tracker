import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_configuration.dart';
import '../../../app/destinations.dart';
import '../../../layouts/page_gutter.dart';
import '../../../theme/app_tokens.dart';
import '../../../widgets/async_content.dart';
import '../../auth/application/session_controller.dart';
import '../../projects/application/private_project_providers.dart';
import '../../projects/domain/project_record.dart';
import '../application/publication_providers.dart';
import '../application/social_providers.dart';
import '../domain/publication.dart';
import 'publication_card.dart';

class DiscoveryView extends ConsumerStatefulWidget {
  const DiscoveryView({this.home = false, super.key});
  final bool home;
  @override
  ConsumerState<DiscoveryView> createState() => _DiscoveryViewState();
}

class _DiscoveryViewState extends ConsumerState<DiscoveryView> {
  final _categoryScroll = ScrollController();
  final _search = TextEditingController();
  Timer? _debounce;
  String? _category, _difficulty;
  String _prefix = '';
  bool _alphabetical = false;

  void _apply() {
    _debounce?.cancel();
    setState(() => _prefix = _search.text.trim());
  }

  void _reset() {
    _search.clear();
    _category = null;
    _difficulty = null;
    _alphabetical = false;
    _apply();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _categoryScroll.dispose();
    _search.dispose();
    super.dispose();
  }

  Widget _filters(bool changed) {
    final searching = _prefix.isNotEmpty;
    final search = TextField(
      controller: _search,
      textInputAction: TextInputAction.search,
      inputFormatters: [
        TextInputFormatter.withFunction(
          (old, next) => next.text.runes.length <= 80 ? next : old,
        ),
      ],
      onChanged: (_) {
        _debounce?.cancel();
        _debounce = Timer(const Duration(milliseconds: 350), _apply);
      },
      onSubmitted: (_) => _apply(),
      decoration: InputDecoration(
        labelText: 'Search project titles',
        hintText: 'Enter the first words of a title',
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: ValueListenableBuilder(
          valueListenable: _search,
          builder: (_, value, _) => value.text.isEmpty
              ? const SizedBox.shrink()
              : IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _search.clear();
                    _apply();
                  },
                ),
        ),
      ),
    );
    final options = Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        PopupMenuButton<String>(
          tooltip: 'Filter difficulty',
          initialValue: _difficulty ?? 'Any level',
          itemBuilder: (_) => [
            for (final level in ['Any level', ...difficulties])
              PopupMenuItem(value: level, child: Text(level)),
          ],
          onSelected: (level) {
            _difficulty = level == 'Any level' ? null : level;
            _apply();
          },
          child: _MenuLabel(Icons.tune, _difficulty ?? 'Any level'),
        ),
        if (searching)
          const _MenuLabel(Icons.sort_by_alpha, 'Title A–Z', fixed: true)
        else
          PopupMenuButton<bool>(
            tooltip: 'Sort projects',
            initialValue: _alphabetical,
            itemBuilder: (_) => const [
              PopupMenuItem(value: false, child: Text('Newest')),
              PopupMenuItem(value: true, child: Text('Title A–Z')),
            ],
            onSelected: (alphabetical) {
              _alphabetical = alphabetical;
              _apply();
            },
            child: _MenuLabel(
              Icons.sort_rounded,
              _alphabetical ? 'Title A–Z' : 'Newest',
            ),
          ),
        if (changed) TextButton(onPressed: _reset, child: const Text('Reset')),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        LayoutBuilder(
          builder: (_, box) =>
              box.maxWidth >= AppBreakpoints.expanded &&
                  MediaQuery.textScalerOf(context).scale(16) <= 18
              ? Row(
                  spacing: AppSpacing.lg,
                  children: [
                    Expanded(child: search),
                    options,
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [search, options],
                ),
        ),
        Scrollbar(
          controller: _categoryScroll,
          thumbVisibility: true,
          interactive: true,
          child: SingleChildScrollView(
            controller: _categoryScroll,
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            scrollDirection: Axis.horizontal,
            child: Row(
              spacing: AppSpacing.sm,
              children: [
                for (final category in ['All', ...categories])
                  ChoiceChip(
                    label: Text(category),
                    showCheckmark: false,
                    selected: category == (_category ?? 'All'),
                    selectedColor: AppColors.primary,
                    labelStyle: TextStyle(
                      color: category == (_category ?? 'All')
                          ? Colors.white
                          : AppColors.text,
                    ),
                    onSelected: (_) {
                      _category = category == 'All' ? null : category;
                      _apply();
                    },
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final home = widget.home;
    final query = (
      prefix: _prefix,
      category: _category,
      difficulty: _difficulty,
      alphabetical: _alphabetical,
    );
    final provider = discoveryProvider((home: home, query: query));
    final page = ref.watch(provider);
    final text = Theme.of(context).textTheme;
    final user = ref.watch(activeSessionProvider);
    final name = (user?.profile?.displayName ?? user?.displayName)?.trim();
    Future<void> refresh() async {
      if (home && user != null) {
        ref.invalidate(privateProjectsProvider(user.accountId));
      }
      ref.invalidate(socialStateProvider);
      ref.invalidate(activeVersionProvider);
      ref.invalidate(publicationPhotoProvider);
      try {
        ref.invalidate(provider);
        await ref.read(provider.future);
      } on Object {
        // The provider owns the inline error and retry state.
      }
    }

    return SafeArea(
      top: false,
      child: PageGutter(
        maxWidth: AppSize.workspaceWidth,
        child: RefreshIndicator(
          onRefresh: refresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            primary: false,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: AppSpacing.lg),
                    if (home) ...[
                      _Welcome(name, user?.accountId),
                      const SizedBox(
                        height: publicDemo ? AppSpacing.xl : AppSpacing.sm,
                      ),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            home
                                ? publicDemo
                                      ? 'Fresh from the community'
                                      : 'Latest projects'
                                : 'Explore projects',
                            style: text.headlineSmall,
                          ),
                        ),
                        if (!home && !publicDemo && user != null)
                          IconButton(
                            tooltip: 'Saved projects',
                            icon: const Icon(Icons.bookmarks_outlined),
                            onPressed: () =>
                                context.pushNamed(AppRoute.saved.name),
                          ),
                        if (home)
                          TextButton(
                            onPressed: () =>
                                context.goNamed(AppRoute.explore.name),
                            child: const Text('See all'),
                          ),
                        IconButton(
                          tooltip: 'Refresh projects',
                          onPressed: refresh,
                          icon: const Icon(Icons.refresh_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    if (home && user != null && !publicDemo)
                      Wrap(
                        spacing: 8,
                        children: [
                          TextButton.icon(
                            icon: const Icon(Icons.people_outline_rounded),
                            label: const Text('Following'),
                            onPressed: () =>
                                context.pushNamed(AppRoute.following.name),
                          ),
                          TextButton.icon(
                            icon: const Icon(Icons.notifications_outlined),
                            label: const Text('Notifications'),
                            onPressed: () =>
                                context.pushNamed(AppRoute.notifications.name),
                          ),
                          if (ref.watch(reviewerProvider).asData?.value == true)
                            TextButton.icon(
                              icon: const Icon(Icons.fact_check_outlined),
                              label: const Text('Review reports'),
                              onPressed: () =>
                                  context.pushNamed(AppRoute.review.name),
                            ),
                        ],
                      )
                    else
                      Text(
                        publicDemo
                            ? 'Choose a project to see how it was made.'
                            : 'Synthetic projects for local review',
                        style: text.bodyMedium?.copyWith(
                          color: AppColors.mutedText,
                        ),
                      ),
                    const SizedBox(height: AppSpacing.lg),
                    if (!home) _filters(query != recentProjects),
                  ],
                ),
              ),
              page.when(
                skipLoadingOnRefresh: false,
                loading: () => SliverToBoxAdapter(
                  child: AsyncContent.loading(
                    message: 'Loading community projects',
                  ),
                ),
                error: (error, _) => SliverToBoxAdapter(
                  child: AsyncContent.error(
                    title: 'Could not load projects',
                    message: discoveryAccessLost(error)
                        ? 'Access has changed. Check your account and retry.'
                        : 'Check your connection and try again.',
                    onRetry: refresh,
                  ),
                ),
                data: (data) {
                  if (data.cards.isEmpty && query != recentProjects) {
                    return SliverToBoxAdapter(
                      child: AsyncContent.empty(
                        icon: Icons.search_off_rounded,
                        title: 'No projects found',
                        message:
                            'Try the first words of a title or remove a filter.',
                        action: (label: 'Clear filters', onPressed: _reset),
                      ),
                    );
                  }
                  if (data.cards.isEmpty) {
                    return SliverToBoxAdapter(
                      child: AsyncContent.empty(
                        icon: Icons.eco_outlined,
                        title: 'No published projects yet',
                        message:
                            'Private projects stay in My Projects. Browse the separate demo catalog for ideas.',
                        action: (
                          label: 'Browse demo catalog',
                          onPressed: () =>
                              context.pushNamed(AppRoute.demoGallery.name),
                        ),
                      ),
                    );
                  }
                  return SliverLayoutBuilder(
                    builder: (context, size) {
                      final columns =
                          MediaQuery.textScalerOf(context).scale(16) > 22
                          ? 1
                          : switch (AppBreakpoints.of(size.crossAxisExtent)) {
                              AppWidth.compact => 1,
                              AppWidth.medium => 2,
                              AppWidth.expanded => home && !publicDemo ? 2 : 3,
                            };
                      return SliverList.builder(
                        itemCount: (data.cards.length / columns).ceil(),
                        itemBuilder: (_, row) => Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: AppSpacing.lg,
                            children: [
                              for (
                                var i = row * columns;
                                i < (row + 1) * columns;
                                i++
                              )
                                Expanded(
                                  child: i >= data.cards.length
                                      ? const SizedBox.shrink()
                                      : PublicationCard(
                                          data.cards[i],
                                          feed:
                                              home &&
                                              user != null &&
                                              !publicDemo,
                                          key: ValueKey(data.cards[i].id),
                                        ),
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
              if (page.asData?.value case final data? when data.cursor != null)
                SliverToBoxAdapter(
                  child: Center(
                    child: data.loading
                        ? AsyncContent.loading(message: 'Loading more projects')
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (data.failed)
                                Semantics(
                                  liveRegion: true,
                                  child: const Padding(
                                    padding: EdgeInsets.only(
                                      bottom: AppSpacing.sm,
                                    ),
                                    child: Text(
                                      'Could not load more projects. Check your connection and retry.',
                                      textAlign: TextAlign.center,
                                    ),
                                  ),
                                ),
                              OutlinedButton(
                                onPressed: () =>
                                    ref.read(provider.notifier).more(),
                                child: Text(
                                  data.failed
                                      ? 'Retry loading more'
                                      : 'Load more',
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              if (!home && page.asData?.value.cards.isNotEmpty == true)
                SliverToBoxAdapter(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      icon: const Icon(Icons.collections_bookmark_outlined),
                      onPressed: () =>
                          context.pushNamed(AppRoute.demoGallery.name),
                      label: const Text(
                        publicDemo
                            ? 'More ideas from the original catalog'
                            : 'Separate demo catalog',
                      ),
                    ),
                  ),
                ),
              const SliverToBoxAdapter(child: SizedBox(height: AppSpacing.xl)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Welcome extends ConsumerWidget {
  const _Welcome(this.name, this.uid);
  final String? name, uid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final projects = uid == null
        ? null
        : ref.watch(privateProjectsProvider(uid!));
    final page = projects?.asData?.value;
    String summary() {
      if (page == null || !page.metadata.isServerConfirmed) {
        return projects?.isLoading == true
            ? 'Checking your projects…'
            : 'Open My Projects to check your progress.';
      }
      final count = page.records.length;
      if (count == 0) return 'What will you make today?';
      final done = page.records
          .where((item) => item.progress == ProjectProgress.completed)
          .length;
      return '${page.nextCursor != null ? 'Latest ' : ''}$count private ${count == 1 ? 'project' : 'projects'}  ·  $done completed';
    }

    if (!publicDemo) {
      return Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: const BoxDecoration(
          color: AppColors.mint,
          borderRadius: AppRadius.card,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name == null || name!.isEmpty ? 'Hello!' : 'Hello, $name!',
                    style: text.titleMedium?.copyWith(color: AppColors.primary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(summary(), style: text.bodyMedium),
                ],
              ),
            ),
            if (uid != null)
              TextButton.icon(
                onPressed: () => context.pushNamed(AppRoute.saved.name),
                label: const Text('Saved'),
                icon: const Icon(Icons.bookmarks_outlined),
              ),
          ],
        ),
      );
    }
    final greeting = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.sm,
      children: [
        Text(
          name == null || name!.isEmpty ? 'Hello!' : 'Hello, $name!',
          style: text.headlineSmall?.copyWith(color: AppColors.primary),
        ),
        Text(summary(), style: text.bodyLarge),
      ],
    );
    final actions = Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.xs,
      children: [
        FilledButton.icon(
          onPressed: () => context.pushNamed(AppRoute.createProject.name),
          icon: const Icon(Icons.add),
          label: const Text('Create project'),
        ),
        TextButton(
          onPressed: () => context.goNamed(AppRoute.projects.name),
          child: const Text('View My Projects'),
        ),
      ],
    );
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: const BoxDecoration(
        color: AppColors.mint,
        borderRadius: AppRadius.dialog,
      ),
      child: LayoutBuilder(
        builder: (context, box) =>
            box.maxWidth > 760 &&
                MediaQuery.textScalerOf(context).scale(16) < 19
            ? Row(
                children: [
                  Expanded(child: greeting),
                  actions,
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.sm,
                children: [greeting, actions],
              ),
      ),
    );
  }
}

class _MenuLabel extends StatelessWidget {
  const _MenuLabel(this.icon, this.label, {this.fixed = false});
  final IconData icon;
  final String label;
  final bool fixed;
  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: AppSize.tapTarget),
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 20, color: AppColors.primary),
        const SizedBox(width: AppSpacing.xs),
        Flexible(child: Text(label)),
        if (!fixed) const Icon(Icons.expand_more_rounded, size: 19),
      ],
    ),
  );
}
