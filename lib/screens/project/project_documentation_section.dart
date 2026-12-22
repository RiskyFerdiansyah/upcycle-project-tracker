import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/database_types.dart';
import '../../features/projects/application/private_project_providers.dart';
import '../../features/projects/application/project_documentation_providers.dart';
import '../../features/projects/domain/project_documentation.dart';
import '../../features/projects/domain/project_media_store.dart';
import '../../features/projects/domain/project_record.dart';
import '../../features/projects/domain/project_repository.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/async_content.dart';
import 'private_project_feedback.dart';

String documentationFailureMessage(Object error) => switch (error) {
  ProjectMediaFailure(issue: ProjectMediaIssue.unsupportedImage) =>
    'Choose a valid JPEG or PNG image.',
  ProjectMediaFailure(issue: ProjectMediaIssue.invalidSize) =>
    'Choose an image up to 5 MB and 4096 pixels per side.',
  ProjectMediaFailure(issue: ProjectMediaIssue.interrupted) =>
    'The upload was interrupted. Try saving again.',
  ProjectMediaFailure() =>
    'Image storage is unavailable. Check the connection and retry.',
  DatabaseFailure() => projectFailureMessage(error),
  _ => 'Documentation could not be updated. Try again.',
};

class ProjectDocumentationSection extends ConsumerStatefulWidget {
  const ProjectDocumentationSection({
    required this.project,
    required this.accountId,
    super.key,
  });

  final ProjectRecord project;
  final String accountId;

  @override
  ConsumerState<ProjectDocumentationSection> createState() =>
      _ProjectDocumentationSectionState();
}

class _ProjectDocumentationSectionState
    extends ConsumerState<ProjectDocumentationSection> {
  DocumentationKey get _key =>
      (accountId: widget.accountId, project: widget.project.key);
  ProjectRecord get _project => widget.project;
  bool _busy = false;
  String? _error;

  void _refresh() {
    ref.invalidate(projectCoverProvider(_key));
    ref.invalidate(projectDocumentationProvider(_key));
    if (!_project.documentationEnabled) {
      ref.invalidate(privateProjectsProvider(widget.accountId));
      ref.invalidate(
        privateProjectProvider((uid: widget.accountId, id: _project.key.id)),
      );
    }
  }

  Future<void> _edit({
    required bool cover,
    ProjectDocumentation? original,
  }) async {
    final repository = await ref.read(
      projectDocumentationRepositoryProvider(widget.accountId).future,
    );
    if (!mounted) return;
    final slot = cover ? 'cover' : original?.key.id ?? newProjectRequestId();
    var attempted = false;
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _DocumentationDialog(
        cover: cover,
        original: original,
        imagesAvailable: repository.supportsImages,
        save: (note, image, clearImage, onProgress) {
          attempted = true;
          return repository.save(
            project: _project,
            slot: slot,
            note: note,
            previous: original,
            image: image,
            clearImage: clearImage,
            onProgress: onProgress,
          );
        },
      ),
    );
    if (!mounted || !attempted) return;
    if (saved != null) {
      _message(
        saved ? 'Documentation saved.' : 'Saved. Image cleanup can be retried.',
      );
    }
    _refresh();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on Object catch (error) {
      if (mounted) setState(() => _error = documentationFailureMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _remove(ProjectDocumentation entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(
          entry.isCover ? 'Remove project cover?' : 'Remove progress note?',
        ),
        content: const Text(
          'This removes the selected documentation and detaches its image.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    final repository = await ref.read(
      projectDocumentationRepositoryProvider(widget.accountId).future,
    );
    final cleaned = await repository.remove(_project, entry);
    if (!mounted) return;
    _message(
      cleaned
          ? 'Documentation removed.'
          : 'Removed. Image cleanup can be retried.',
    );
    _refresh();
  }

  Future<void> _retryCleanup() async {
    final repository = await ref.read(
      projectDocumentationRepositoryProvider(widget.accountId).future,
    );
    final cleaned = await repository.retryCleanup(_project);
    if (mounted) {
      _message(
        cleaned
            ? 'Checked saved uploads for cleanup.'
            : 'Some image cleanup is still pending. Try again.',
      );
    }
  }

  void _message(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) {
    final repository = ref.watch(
      projectDocumentationRepositoryProvider(widget.accountId),
    );
    final history = _project.documentationEnabled
        ? ref.watch(projectDocumentationProvider(_key))
        : null;
    final status = history?.asData?.value;
    final theme = Theme.of(context);
    final ready =
        !_busy && repository.hasValue && (history == null || status != null);
    final cover = status?.cover;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.sm,
      children: [
        Text('Project documentation', style: theme.textTheme.titleLarge),
        if (repository.hasError || history?.hasError == true)
          AsyncContent.error(
            title: 'Could not load documentation',
            message: 'Check the database connection and try again.',
            onRetry: () {
              ref.invalidate(
                projectDocumentationRepositoryProvider(widget.accountId),
              );
              _refresh();
            },
          )
        else if (repository.isLoading || history?.isLoading == true)
          AsyncContent.loading(message: 'Loading documentation'),
        if (_error case final message?)
          Semantics(
            liveRegion: true,
            child: Text(
              message,
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
        if (ready || _busy) ...[
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              OutlinedButton.icon(
                onPressed: ready ? () => _run(() => _edit(cover: false)) : null,
                icon: const Icon(Icons.note_add_outlined),
                label: const Text('Add progress note'),
              ),
              if (repository.asData?.value.supportsImages == true)
                TextButton(
                  onPressed: ready
                      ? () => _run(() => _edit(cover: true, original: cover))
                      : null,
                  child: Text(
                    cover == null ? 'Add cover image' : 'Replace cover image',
                  ),
                ),
              if (cover != null)
                TextButton(
                  onPressed: ready ? () => _run(() => _remove(cover)) : null,
                  child: const Text('Remove cover image'),
                ),
            ],
          ),
          if (status?.history case final page?)
            _History(
              key: ObjectKey(page),
              document: _key,
              page: page,
              enabled: ready,
              edit: (entry) => _run(() => _edit(cover: false, original: entry)),
              remove: (entry) => _run(() => _remove(entry)),
            )
          else
            const Text('No progress notes yet.'),
          if (_project.documentationEnabled)
            const Text(
              'Projects with documentation require managed project deletion.',
            ),
          if (_project.documentationEnabled &&
              repository.asData?.value.supportsImages == true)
            TextButton(
              onPressed: ready ? () => _run(_retryCleanup) : null,
              child: const Text('Check pending image cleanup'),
            ),
        ],
      ],
    );
  }
}

class _History extends ConsumerStatefulWidget {
  const _History({
    required this.document,
    required this.page,
    required this.enabled,
    required this.edit,
    required this.remove,
    super.key,
  });

  final DocumentationKey document;
  final DatabasePage<ProjectDocumentation> page;
  final bool enabled;
  final ValueChanged<ProjectDocumentation> edit;
  final ValueChanged<ProjectDocumentation> remove;

  @override
  ConsumerState<_History> createState() => _HistoryState();
}

class _HistoryState extends ConsumerState<_History> {
  late final _records = widget.page.records.toList();
  late DatabaseCursor? _after = widget.page.nextCursor;
  bool _loading = false;
  String? _error;

  Future<void> _more() async {
    if (_loading || _after == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final key = widget.document;
      final store = await ref.read(
        projectDocumentationRepositoryProvider(key.accountId).future,
      );
      final next = await store.readHistory(key.project, after: _after);
      if (!next.metadata.isServerConfirmed) {
        throw const DatabaseFailure(DatabaseIssue.unavailable);
      }
      if (!mounted) return;
      setState(() {
        _records.addAll(next.records);
        _after = next.nextCursor;
      });
    } on Object catch (error) {
      if (mounted) setState(() => _error = documentationFailureMessage(error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_records.isEmpty) return const Text('No progress notes yet.');
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final entry in _records)
          Card(
            key: ValueKey(entry.key.id),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.sm,
                children: [
                  if (entry.metadata.createdAt case final created?)
                    Text(
                      MaterialLocalizations.of(
                        context,
                      ).formatMediumDate(created.toLocal()),
                      style: theme.textTheme.labelMedium,
                    ),
                  if (entry.note.isNotEmpty) Text(entry.note),
                  if (entry.mediaId case final id?)
                    _JournalImage(
                      document: widget.document,
                      mediaId: id,
                      label: 'Progress photo',
                    ),
                  Wrap(
                    spacing: AppSpacing.sm,
                    children: [
                      TextButton(
                        onPressed: widget.enabled
                            ? () => widget.edit(entry)
                            : null,
                        child: const Text('Edit progress note'),
                      ),
                      TextButton(
                        onPressed: widget.enabled
                            ? () => widget.remove(entry)
                            : null,
                        child: const Text('Remove progress note'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        if (_error case final error?) Text(error),
        if (_after != null)
          TextButton(
            onPressed: _loading || !widget.enabled ? null : _more,
            child: Text(
              _loading
                  ? 'Loading notes'
                  : _error == null
                  ? 'Load older notes'
                  : 'Retry loading notes',
            ),
          ),
      ],
    );
  }
}

class PrivateProjectCover extends ConsumerWidget {
  const PrivateProjectCover({
    required this.document,
    this.thumbnail = false,
    super.key,
  });
  final DocumentationKey document;
  final bool thumbnail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cover = projectCoverProvider(document);
    final current = ref.watch(cover);
    final id = current.asData?.value?.mediaId;
    if (!thumbnail) {
      return id == null
          ? const SizedBox.shrink()
          : _JournalImage(
              document: document,
              mediaId: id,
              label: 'Project cover',
            );
    }
    final provider = id == null
        ? null
        : projectDocumentImageProvider((key: document, mediaId: id));
    final image = provider == null ? null : ref.watch(provider);
    final bytes = image?.asData?.value;
    final retry = IconButton(
      tooltip: 'Retry cover image',
      icon: const Icon(Icons.refresh),
      onPressed: () =>
          provider == null ? ref.invalidate(cover) : ref.invalidate(provider),
    );
    return SizedBox.square(
      dimension: 52,
      child: current.hasError || image?.hasError == true
          ? retry
          : current.isLoading || image?.isLoading == true
          ? const Center(
              child: SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  semanticsLabel: 'Loading cover',
                ),
              ),
            )
          : bytes == null
          ? const Icon(Icons.folder_outlined)
          : ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image(
                image: ref.watch(
                  privateImageProvider((bytes: bytes, thumbnail: true)),
                ),
                fit: BoxFit.cover,
                semanticLabel: 'Private project cover',
                errorBuilder: (_, _, _) => retry,
              ),
            ),
    );
  }
}

class _JournalImage extends ConsumerWidget {
  const _JournalImage({
    required this.document,
    required this.mediaId,
    required this.label,
  });

  final DocumentationKey document;
  final String mediaId;
  final String label;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = projectDocumentImageProvider((
      key: document,
      mediaId: mediaId,
    ));
    final image = ref.watch(provider);
    return image.when(
      loading: () => AsyncContent.loading(message: 'Loading image'),
      error: (_, _) => TextButton.icon(
        onPressed: () => ref.invalidate(provider),
        icon: const Icon(Icons.refresh_rounded),
        label: const Text('Retry image'),
      ),
      data: (bytes) => ProjectImagePreview(bytes: bytes, label: label),
    );
  }
}

class ProjectImagePreview extends ConsumerWidget {
  const ProjectImagePreview({
    required this.bytes,
    required this.label,
    super.key,
  });

  final Uint8List bytes;
  final String label;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ClipRRect(
    borderRadius: AppRadius.input,
    child: Image(
      image: ref.watch(privateImageProvider((bytes: bytes, thumbnail: false))),
      width: 420,
      height: 170,
      fit: BoxFit.contain,
      semanticLabel: label,
      errorBuilder: (_, _, _) =>
          const Text('This image could not be displayed.'),
    ),
  );
}

typedef _SaveDocumentation =
    Future<bool> Function(
      String note,
      ProjectImage? image,
      bool clearImage,
      void Function(double) onProgress,
    );

class _DocumentationDialog extends ConsumerStatefulWidget {
  const _DocumentationDialog({
    required this.cover,
    required this.original,
    required this.imagesAvailable,
    required this.save,
  });

  final bool cover;
  final ProjectDocumentation? original;
  final bool imagesAvailable;
  final _SaveDocumentation save;

  @override
  ConsumerState<_DocumentationDialog> createState() =>
      _DocumentationDialogState();
}

class _DocumentationDialogState extends ConsumerState<_DocumentationDialog> {
  final _form = GlobalKey<FormState>();
  late final _note = TextEditingController(text: widget.original?.note);
  ProjectImage? _image;
  bool _clearImage = false;
  bool _choosing = false;
  bool _saving = false;
  bool _reloadRequired = false;
  String? _error;
  double? _progress;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  bool get _hasExisting => widget.original?.mediaId != null && !_clearImage;

  Future<void> _pick() async {
    if (_choosing || _saving) return;
    setState(() {
      _choosing = true;
      _error = null;
    });
    try {
      final image = await ref.read(pickProjectImageProvider)();
      if (image != null && mounted) setState(() => _image = image);
    } on Object catch (error) {
      if (mounted) setState(() => _error = documentationFailureMessage(error));
    } finally {
      if (mounted) setState(() => _choosing = false);
    }
  }

  Future<void> _save() async {
    if (_saving ||
        _choosing ||
        _reloadRequired ||
        !_form.currentState!.validate()) {
      return;
    }
    if (widget.cover && _image == null) {
      setState(() => _error = 'Choose a cover image.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
      _progress = _image == null ? null : 0;
    });
    try {
      final cleaned = await widget.save(_note.text, _image, _clearImage, (
        progress,
      ) {
        if (mounted) setState(() => _progress = progress);
      });
      if (mounted) Navigator.pop(context, cleaned);
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          _error = documentationFailureMessage(error);
          _reloadRequired =
              error is DatabaseFailure &&
              (error.issue == DatabaseIssue.conflict ||
                  error.issue == DatabaseIssue.notFound);
        });
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving && !_choosing,
    child: AlertDialog(
      title: Text(
        widget.cover
            ? 'Project cover'
            : widget.original == null
            ? 'Add progress note'
            : 'Edit progress note',
      ),
      scrollable: true,
      content: Form(
        key: _form,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.sm,
          children: [
            if (!widget.cover)
              TextFormField(
                controller: _note,
                enabled: !_saving,
                minLines: 3,
                maxLines: 6,
                decoration: const InputDecoration(labelText: 'Progress note'),
                validator: (value) =>
                    validProgressNote(
                      value?.trim() ?? '',
                      hasImage: _image != null || _hasExisting,
                    )
                    ? null
                    : 'Enter a note up to 2,000 characters or add a photo.',
              ),
            if (_image case final image?)
              ProjectImagePreview(
                bytes: image.bytes,
                label: 'Selected image preview',
              )
            else if (_hasExisting)
              const Text('Current image is attached.'),
            if (widget.imagesAvailable)
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  TextButton.icon(
                    onPressed: _saving || _choosing ? null : _pick,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text(_choosing ? 'Selecting image' : 'Choose image'),
                  ),
                  if (!widget.cover && (_image != null || _hasExisting))
                    TextButton(
                      onPressed: _saving
                          ? null
                          : () => setState(() {
                              _image = null;
                              _clearImage = true;
                            }),
                      child: const Text('Detach photo'),
                    ),
                ],
              ),
            if (_saving)
              LinearProgressIndicator(
                value: _progress,
                semanticsLabel: _image == null
                    ? 'Saving documentation'
                    : 'Uploading image',
              ),
            if (_error case final error?)
              Semantics(liveRegion: true, child: Text(error)),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving || _choosing ? null : () => Navigator.pop(context),
          child: Text(_reloadRequired ? 'Close and reload' : 'Cancel'),
        ),
        FilledButton(
          onPressed: _saving || _choosing || _reloadRequired ? null : _save,
          child: Text(
            _saving
                ? 'Saving documentation'
                : _error == null
                ? 'Save documentation'
                : 'Retry save',
          ),
        ),
      ],
    ),
  );
}
