import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_types.dart';
import '../../../theme/app_tokens.dart';
import '../../projects/domain/project_record.dart';
import '../application/input_providers.dart';
import '../application/publication_providers.dart';
import '../domain/publication.dart';
import 'photo_selection.dart';
import 'tutorial_body.dart';

/// The trusted service independently checks local authorization and ownership.
class PublicationControls extends ConsumerStatefulWidget {
  const PublicationControls({
    required this.project,
    required this.reload,
    super.key,
  });
  final ProjectRecord project;
  final VoidCallback reload;

  @override
  ConsumerState<PublicationControls> createState() =>
      _PublicationControlsState();
}

class _PublicationControlsState extends ConsumerState<PublicationControls> {
  String? _category, _difficulty, _error, _request;
  bool _cover = false, _result = false, _busy = false, _stale = false;
  bool _photoBusy = false, _consent = false;
  PublicationPreview? _preview;

  PublicationSource get source =>
      (projectId: widget.project.key.id, revision: widget.project.revision);

  Future<void> _run(
    Future<void> Function(PublicationRepository repo) action,
  ) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final repo = await ref.read(publicationRepositoryProvider.future);
      if (mounted) await action(repo);
    } on DatabaseFailure catch (e) {
      _stale =
          e.issue == DatabaseIssue.conflict ||
          (_preview != null && e.issue == DatabaseIssue.failedPrecondition);
      if (_stale) {
        _preview = null;
        _consent = false;
        _request = null;
      }
      _error = _stale
          ? 'This version changed. Reload before continuing.'
          : switch (e.reason) {
              'completion' => 'Complete all required steps first.',
              'name' => 'Review your display name.',
              'expired' =>
                'The retry window ended. Replace a photo, then preview again.',
              'materials' => 'Add a material to your project.',
              'title' || 'description' =>
                'Check the title and description for missing text or private links.',
              'cover' ||
              'result' ||
              'photos' => 'Two valid, distinct photos are required.',
              'save-structure' =>
                'Reopen, save the tutorial and complete it again.',
              _ =>
                'Could not confirm this request. Check the project and retry.',
            };
    } on Object {
      _error = 'Could not confirm the request. Try again.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirm(PublicationStatus current) async {
    final archive = current.status == 'published';
    final label = archive ? 'Archive' : 'Publish';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('$label this synthetic project?'),
        content: Text(
          archive
              ? 'This removes the tutorial and photos from Community. History stays protected. Saved copies and screenshots cannot be recalled.'
              : 'Signed-in members of this test session can see the preview, including both photos and creator name.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(label),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await _run((repo) async {
      final request = _request ??= publicationRequestId(
        source,
        current.revision,
        archive ? null : _preview!.digest,
      );
      if (archive) {
        await repo.archive(source, current.revision, request);
      } else {
        await repo.publish(source, _preview!, request);
      }
      if (!mounted) return;
      _consent = false;
      _preview = null;
      _request = null;
      ref.invalidate(publicationRepositoryProvider);
    });
  }

  @override
  Widget build(BuildContext context) {
    final ordinary = ref.watch(localPublicationProvider);
    if (!ordinary &&
        !const bool.fromEnvironment('UPCYCLE_PUBLICATION_FIXTURES')) {
      return const Text(
        'Community publishing is unavailable. Your project stays private.',
      );
    }
    final status = ref.watch(publicationStatusProvider(source));
    final current = status.asData?.value;
    if (current == null) {
      return status.hasError
          ? TextButton(
              onPressed: () =>
                  ref.invalidate(publicationStatusProvider(source)),
              child: const Text('Retry publication access'),
            )
          : const LinearProgressIndicator();
    }
    if (current.status == 'removed') {
      return const Text(
        'Removed from Community after review. Your private project is unchanged.',
      );
    }
    final completed = widget.project.progress == ProjectProgress.completed;
    final preview = _preview;
    final enabled = !_busy && !_stale && !_photoBusy;
    final needInputs = ordinary && completed && current.status != 'published';
    final inputs = needInputs
        ? ref.watch(publicationInputsProvider(source))
        : null;
    final selected = inputs?.asData?.value;
    final ready = ordinary
        ? selected?.cover != null &&
              selected?.result != null &&
              selected?.pending == null &&
              selected?.fresh == true
        : _cover && _result;
    Widget choice(
      String label,
      List<String> choices,
      ValueChanged<String?> onChanged,
    ) => DropdownButtonFormField<String>(
      initialValue: label == 'Category' ? _category : _difficulty,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final value in choices)
          DropdownMenuItem(value: value, child: Text(value)),
      ],
      onChanged: enabled ? onChanged : null,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.md,
      children: [
        if (ordinary)
          Text(switch (current.status) {
            'published' => 'Published · Version ${current.version}',
            'archived' => 'Archived · Version ${current.version}',
            _ => 'Share with the Community',
          }, style: Theme.of(context).textTheme.titleMedium)
        else
          Text(
            'Synthetic publication · ${current.status} · v${current.version}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        if (current.status == 'published')
          OutlinedButton(
            onPressed: enabled ? () => _confirm(current) : null,
            child: const Text('Archive publication'),
          )
        else if (!completed)
          const Text('Complete your project before previewing.')
        else if (needInputs && selected == null)
          if (inputs!.hasError)
            TextButton(
              onPressed: () =>
                  ref.invalidate(publicationInputsProvider(source)),
              child: const Text('Retry loading your photos'),
            )
          else
            const LinearProgressIndicator()
        else if (selected?.fresh == false)
          const Text(
            'Reopen and complete this project again before republishing.',
          )
        else if (preview == null) ...[
          if (selected != null)
            PhotoSelection(
              source,
              selected,
              (busy) => setState(() => _photoBusy = busy),
            ),
          if (current.status == 'archived')
            const Text('Review your photos and share a new version.'),
          choice('Category', categories, (v) => setState(() => _category = v)),
          choice(
            'Difficulty',
            difficulties,
            (v) => setState(() => _difficulty = v),
          ),
          if (!ordinary)
            CheckboxListTile(
              value: _cover,
              title: const Text('Include the project cover'),
              onChanged: enabled ? (v) => setState(() => _cover = v!) : null,
            ),
          if (!ordinary)
            CheckboxListTile(
              value: _result,
              title: const Text('Include the final-result photo'),
              onChanged: enabled ? (v) => setState(() => _result = v!) : null,
            ),
          FilledButton.tonal(
            onPressed:
                !enabled || !ready || _category == null || _difficulty == null
                ? null
                : () => _run((repo) async {
                    _consent = false;
                    _preview = await repo.preview(source, (
                      category: _category!,
                      difficulty: _difficulty!,
                    ));
                  }),
            child: const Text('Preview publication'),
          ),
        ] else ...[
          TutorialBody(tutorial: preview.tutorial, preview: preview),
          if (ordinary) ...[
            const Text(
              'Check the text and photos for personal information. Only share work and images you have permission to use.',
            ),
            CheckboxListTile(
              value: _consent,
              title: const Text(
                'I have permission to share both photos and this tutorial.',
              ),
              onChanged: enabled ? (v) => setState(() => _consent = v!) : null,
            ),
          ],
          FilledButton(
            onPressed: enabled && (!ordinary || _consent)
                ? () => _confirm(current)
                : null,
            child: const Text('Publish preview'),
          ),
          TextButton(
            onPressed: enabled
                ? () => setState(() {
                    _consent = false;
                    _preview = null;
                    _category = null;
                    _difficulty = null;
                    _request = null;
                  })
                : null,
            child: const Text('Change selection'),
          ),
        ],
        if (_busy)
          const LinearProgressIndicator(
            semanticsLabel: 'Processing publication',
          ),
        if (_error != null)
          Semantics(
            liveRegion: true,
            child: Text(
              _error!,
              style: const TextStyle(color: AppColors.error),
            ),
          ),
        if (_stale)
          TextButton(
            onPressed: widget.reload,
            child: const Text('Reload project'),
          ),
      ],
    );
  }
}
