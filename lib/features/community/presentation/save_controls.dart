import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../theme/app_tokens.dart';
import '../../../widgets/async_content.dart';
import '../../projects/domain/project_repository.dart';
import '../application/saved_providers.dart';
import '../domain/publication.dart';
import '../domain/saved_projects.dart';

class SaveButton extends ConsumerStatefulWidget {
  const SaveButton(this.project, {this.compact = false, super.key});
  final Publication project;
  final bool compact;
  @override
  ConsumerState<SaveButton> createState() => _SaveButtonState();
}

class _SaveButtonState extends ConsumerState<SaveButton> {
  bool busy = false;
  Future<void> toggle(Bookmark? current, LibraryActions actions) async {
    if (busy) return;
    setState(() => busy = true);
    final project = widget.project;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await actions.run(
        (repo) => current == null ? repo.save(project) : repo.unsave(current),
        id: project.id,
      );
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              current == null
                  ? 'Added to Saved projects'
                  : 'Removed from saved projects',
            ),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } on Object catch (e) {
      if (mounted) {
        messenger.showSnackBar(SnackBar(content: Text(libraryError(e))));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = bookmarkProvider(widget.project.id);
    final value = ref.watch(provider);
    final actions = ref.watch(libraryActionsProvider);
    final current = value.asData?.value;
    final loading = busy || value.isLoading;
    final name = value.hasError
        ? 'Retry save status'
        : current == null
        ? 'Save'
        : 'Unsave';
    final icon = Icon(
      value.hasError
          ? Icons.refresh
          : current == null
          ? Icons.bookmark_border_rounded
          : Icons.bookmark_rounded,
    );
    final VoidCallback? press = loading
        ? null
        : value.hasError
        ? () => ref.invalidate(provider)
        : () => toggle(current, actions);
    if (widget.compact) {
      return IconButton.filledTonal(
        style: IconButton.styleFrom(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.primary,
        ),
        onPressed: press,
        tooltip: '$name ${widget.project.title}',
        icon: icon,
      );
    }
    return OutlinedButton.icon(
      onPressed: press,
      icon: icon,
      label: Text(loading ? 'Checking…' : name),
    );
  }
}

class CollectionEditor extends ConsumerStatefulWidget {
  const CollectionEditor({this.group, super.key});
  final SavedCollection? group;
  @override
  ConsumerState<CollectionEditor> createState() => _CollectionEditorState();
}

class _CollectionEditorState extends ConsumerState<CollectionEditor> {
  final id = newProjectRequestId();
  late String name = widget.group?.name ?? '';
  String? error;
  bool busy = false;
  Future<void> submit(LibraryActions actions) async {
    if (busy) return;
    final value = name.trim();
    if (value.isEmpty || value.runes.length > 60) {
      setState(() => error = 'Use 1 to 60 characters.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final group = widget.group;
      await actions.run(
        (repo) =>
            group == null ? repo.create(id, value) : repo.rename(group, value),
      );
      if (mounted) Navigator.pop(context);
    } on Object catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = libraryError(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final actions = ref.watch(libraryActionsProvider);
    final creating = widget.group == null;
    return AlertDialog(
      title: Text(creating ? 'New collection' : 'Rename collection'),
      content: TextFormField(
        initialValue: name,
        autofocus: true,
        enabled: !busy,
        maxLength: 60,
        decoration: InputDecoration(
          labelText: 'Collection name',
          errorText: error,
          errorMaxLines: 3,
        ),
        onChanged: (v) => name = v,
        onFieldSubmitted: (_) => submit(actions),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: busy ? null : () => submit(actions),
          child: Text(creating ? 'Create' : 'Rename'),
        ),
      ],
    );
  }
}

class OrganizeButton extends ConsumerWidget {
  const OrganizeButton(this.project, {super.key});
  final Publication project;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(bookmarkProvider(project.id)).asData?.value == null) {
      return const SizedBox.shrink();
    }
    return TextButton.icon(
      onPressed: () => showModalBottomSheet<void>(
        context: context,
        useSafeArea: true,
        showDragHandle: true,
        builder: (_) => _Organize(project),
      ),
      icon: const Icon(Icons.create_new_folder_outlined),
      label: const Text('Organize'),
    );
  }
}

class _Organize extends ConsumerStatefulWidget {
  const _Organize(this.project);
  final Publication project;
  @override
  ConsumerState<_Organize> createState() => _OrganizeState();
}

class _OrganizeState extends ConsumerState<_Organize> {
  bool busy = false;
  String? error;
  Future<void> change(
    LibraryActions actions,
    Bookmark saved,
    SavedCollection group,
    bool add,
  ) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await actions.run(
        (repo) => repo.membership(
          saved,
          group,
          addVersion: add ? widget.project.version : null,
        ),
        id: widget.project.id,
      );
    } on Object catch (e) {
      error = libraryError(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final groups = ref.watch(collectionsProvider);
    final provider = bookmarkProvider(widget.project.id);
    final state = ref.watch(provider);
    final saved = state.asData?.value;
    final actions = ref.watch(libraryActionsProvider);
    return SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Add to collections',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              TextButton(
                onPressed: busy ? null : () => Navigator.pop(context),
                child: const Text('Done'),
              ),
            ],
          ),
          if (error != null)
            Text(error!, style: const TextStyle(color: AppColors.error)),
          if (groups.hasError || state.hasError)
            AsyncContent.error(
              message: 'Could not load your collections.',
              onRetry: () {
                ref.invalidate(provider);
                ref.invalidate(collectionsProvider);
              },
            )
          else if (saved == null && !state.isLoading)
            const Text('Save this project first.')
          else if (groups.asData == null || saved == null)
            const LinearProgressIndicator()
          else ...[
            for (final group in groups.requireValue)
              CheckboxListTile(
                title: Text(group.name),
                value: saved.collectionIds.contains(group.id),
                onChanged: busy
                    ? null
                    : (v) => change(actions, saved, group, v!),
              ),
            if (groups.requireValue.isEmpty)
              const Text('Create a collection to group your ideas.'),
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
        ],
      ),
    );
  }
}
