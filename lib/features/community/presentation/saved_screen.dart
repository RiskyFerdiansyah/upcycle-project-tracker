import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/destinations.dart';
import '../../../core/database/database_types.dart';
import '../../../layouts/page_gutter.dart';
import '../../../theme/app_tokens.dart';
import '../../../widgets/async_content.dart';
import '../application/publication_providers.dart';
import '../application/saved_providers.dart';
import '../domain/publication.dart';
import '../domain/saved_projects.dart';
import 'publication_card.dart';
import 'save_controls.dart';

class SavedScreen extends ConsumerStatefulWidget {
  const SavedScreen({super.key});
  @override
  ConsumerState<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends ConsumerState<SavedScreen> {
  String? selection;
  final history = <DatabaseCursor?>[null];
  bool busy = false;

  void select(String? id) => setState(() {
    selection = id;
    history
      ..clear()
      ..add(null);
  });

  void refresh() {
    ref.invalidate(collectionsProvider);
    ref.invalidate(bookmarkProvider);
    ref.invalidate(savedPageProvider);
    ref.invalidate(activeVersionProvider);
    ref.invalidate(savedCardProvider);
    select(selection);
  }

  Future<void> remove(SavedCollection group, LibraryActions actions) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete collection?'),
        content: Text(
          '“${group.name}” will be deleted. Its projects will stay in All saved.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => busy = true);
    try {
      await actions.run((repo) => repo.delete(group));
      if (mounted) select(null);
    } on Object catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(libraryError(e))));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final actions = ref.watch(libraryActionsProvider);
    final groups = ref.watch(collectionsProvider);
    final selected = groups.asData?.value
        .where((g) => g.id == selection)
        .firstOrNull;
    final page = savedPageProvider((
      collectionId: selection,
      after: history.last,
    ));
    final state = ref.watch(page);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Saved projects'),
        leading: BackButton(onPressed: () => AppRoute.explore.popOrGo(context)),
        actions: [
          IconButton(
            onPressed: refresh,
            tooltip: 'Refresh saved projects',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: PageGutter(
          maxWidth: AppSize.workspaceWidth,
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'My collections',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  TextButton.icon(
                    onPressed: busy
                        ? null
                        : () => showDialog<void>(
                            context: context,
                            builder: (_) => const CollectionEditor(),
                          ),
                    icon: const Icon(Icons.add),
                    label: const Text('New collection'),
                  ),
                ],
              ),
              groups.when(
                skipLoadingOnRefresh: false,
                loading: () => const LinearProgressIndicator(),
                error: (_, _) => AsyncContent.error(
                  message: 'Could not load collections.',
                  onRetry: refresh,
                ),
                data: (list) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      children: [
                        ChoiceChip(
                          label: const Text('All saved'),
                          selected: selection == null,
                          onSelected: busy ? null : (_) => select(null),
                        ),
                        for (final group in list)
                          ChoiceChip(
                            label: Text('${group.name} (${group.count})'),
                            selected: group.id == selection,
                            onSelected: busy ? null : (_) => select(group.id),
                          ),
                      ],
                    ),
                    if (list.isEmpty)
                      const Text(
                        'Create a collection to organize your saved ideas.',
                      ),
                    if (selected != null)
                      Wrap(
                        children: [
                          TextButton.icon(
                            onPressed: busy
                                ? null
                                : () => showDialog<void>(
                                    context: context,
                                    builder: (_) =>
                                        CollectionEditor(group: selected),
                                  ),
                            icon: const Icon(Icons.edit_outlined),
                            label: const Text('Rename'),
                          ),
                          TextButton.icon(
                            onPressed: busy
                                ? null
                                : () => remove(selected, actions),
                            icon: const Icon(Icons.delete_outline),
                            label: const Text('Delete collection'),
                          ),
                        ],
                      ),
                    if (selection != null && selected == null)
                      TextButton(
                        onPressed: () => select(null),
                        child: const Text(
                          'Collection unavailable. View all saved projects.',
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              if (selection == null || selected != null)
                state.when(
                  skipLoadingOnRefresh: false,
                  loading: () =>
                      AsyncContent.loading(message: 'Loading saved projects'),
                  error: (_, _) => AsyncContent.error(
                    message: 'Could not load saved projects.',
                    onRetry: refresh,
                  ),
                  data: (result) {
                    final ids = result.records;
                    if (ids.isEmpty) {
                      return AsyncContent.empty(
                        icon: Icons.bookmark_border_rounded,
                        title: history.length > 1
                            ? 'No more saved projects'
                            : selection == null
                            ? 'No saved projects yet'
                            : 'This collection is empty',
                        message: selection == null
                            ? 'Save a Community project to find it here.'
                            : 'Choose Organize on a saved project to add it here.',
                        action: selection == null
                            ? (
                                label: 'Explore projects',
                                onPressed: () =>
                                    context.goNamed(AppRoute.explore.name),
                              )
                            : (
                                label: 'Show all saved',
                                onPressed: () => select(null),
                              ),
                      );
                    }
                    return LayoutBuilder(
                      builder: (_, box) {
                        final wide =
                            box.maxWidth >= 840 &&
                            MediaQuery.textScalerOf(context).scale(16) < 20;
                        return Wrap(
                          spacing: AppSpacing.md,
                          runSpacing: AppSpacing.md,
                          children: [
                            for (final id in ids)
                              SizedBox(
                                width: wide
                                    ? (box.maxWidth - AppSpacing.md) / 2
                                    : box.maxWidth,
                                child: _SavedTile(
                                  id,
                                  selected,
                                  key: ValueKey(id),
                                ),
                              ),
                          ],
                        );
                      },
                    );
                  },
                ),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                children: [
                  if (history.length > 1)
                    TextButton(
                      onPressed: () => setState(() => history.removeLast()),
                      child: const Text('Previous page'),
                    ),
                  if (state.asData?.value.nextCursor case final cursor?)
                    TextButton(
                      onPressed: () => setState(() => history.add(cursor)),
                      child: const Text('Next page'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SavedTile extends ConsumerWidget {
  const _SavedTile(this.id, this.group, {super.key});
  final String id;
  final SavedCollection? group;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = savedCardProvider(id);
    final state = ref.watch(provider);
    return Material(
      color: AppColors.surface,
      borderRadius: AppRadius.card,
      clipBehavior: Clip.antiAlias,
      child: state.when(
        skipLoadingOnRefresh: false,
        loading: () => AsyncContent.loading(message: 'Checking publication'),
        error: (_, _) => AsyncContent.error(
          message: 'Could not check this publication.',
          onRetry: () {
            ref.invalidate(activeVersionProvider(id));
            ref.invalidate(provider);
          },
        ),
        data: (project) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (project == null)
              const ListTile(
                leading: Icon(Icons.visibility_off_outlined),
                title: Text('Publication unavailable'),
                subtitle: Text('The creator may have archived it.'),
              )
            else
              InkWell(
                onTap: () => context.pushNamed(
                  AppRoute.publication.name,
                  pathParameters: {'id': id},
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AspectRatio(
                      aspectRatio: 2.3,
                      child: PublicationPhoto(project, PhotoSlot.thumbnail),
                    ),
                    ListTile(
                      title: Text(
                        project.title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      subtitle: Text(
                        'By ${project.creatorName} · Version ${project.version}',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (project != null) OrganizeButton(project),
                  _RemoveSaved(id, group),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RemoveSaved extends ConsumerStatefulWidget {
  const _RemoveSaved(this.id, this.group);
  final String id;
  final SavedCollection? group;
  @override
  ConsumerState<_RemoveSaved> createState() => _RemoveSavedState();
}

class _RemoveSavedState extends ConsumerState<_RemoveSaved> {
  bool busy = false;
  @override
  Widget build(BuildContext context) {
    final provider = bookmarkProvider(widget.id);
    final state = ref.watch(provider);
    final saved = state.asData?.value;
    final actions = ref.watch(libraryActionsProvider);
    final group = widget.group;
    if (state.hasError) {
      return TextButton(
        onPressed: () => ref.invalidate(provider),
        child: const Text('Retry'),
      );
    }
    return TextButton.icon(
      onPressed: busy || saved == null
          ? null
          : () async {
              setState(() => busy = true);
              final messenger = ScaffoldMessenger.of(context);
              try {
                await actions.run(
                  (repo) => group == null
                      ? repo.unsave(saved)
                      : repo.membership(saved, group),
                  id: widget.id,
                );
              } on Object catch (e) {
                if (messenger.mounted) {
                  messenger.showSnackBar(
                    SnackBar(content: Text(libraryError(e))),
                  );
                }
              } finally {
                if (mounted) setState(() => busy = false);
              }
            },
      icon: Icon(
        group == null
            ? Icons.bookmark_remove_outlined
            : Icons.remove_circle_outline,
      ),
      label: Text(group == null ? 'Unsave' : 'Remove from collection'),
    );
  }
}
