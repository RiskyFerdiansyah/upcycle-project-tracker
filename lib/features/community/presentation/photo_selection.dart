import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_types.dart';
import '../../../theme/app_tokens.dart';
import '../../projects/domain/project_repository.dart';
import '../application/input_providers.dart';
import '../application/publication_providers.dart';
import '../data/prepare_photo.dart';
import '../domain/publication.dart';
import '../domain/publication_inputs.dart';

class PhotoSelection extends ConsumerStatefulWidget {
  const PhotoSelection(this.source, this.inputs, this.onBusy, {super.key});
  final PublicationSource source;
  final PublicationInputs inputs;
  final ValueChanged<bool> onBusy;
  @override
  ConsumerState<PhotoSelection> createState() => _PhotoSelectionState();
}

class _PhotoSelectionState extends ConsumerState<PhotoSelection> {
  String? _stage, _error;
  bool _cancel = false;
  (PhotoSlot, Uint8List)? _retry;

  Future<void> _change(
    PhotoSlot slot,
    PhotoAction action, [
    Uint8List? retry,
  ]) async {
    if (_stage != null) return;
    final uploading = action == PhotoAction.uploadPhoto;
    widget.onBusy(true);
    setState(() {
      _error = null;
      _cancel = false;
      _retry = null;
      _stage = uploading ? 'Preparing photo' : 'Saving selection';
    });
    final source = widget.source;
    final inputs = widget.inputs;
    final provider = publicationInputsProvider(source);
    try {
      final repo =
          await ref.read(publicationRepositoryProvider.future)
              as PublicationInputRepository;
      if (!mounted) return;
      final bytes = uploading
          ? retry ?? await ref.read(pickPublicationPhotoProvider)()
          : null;
      if (!mounted || _cancel || (uploading && bytes == null)) return;
      if (bytes != null) {
        _retry = (slot, bytes);
        setState(() => _stage = 'Uploading and checking photo');
      }
      final result = await repo.changePhoto(
        source,
        inputs.revision,
        slot,
        action,
        ticket: uploading
            ? newProjectRequestId()
            : action == PhotoAction.selectPhoto
            ? inputs.pending!.id
            : null,
        jpeg: bytes,
      );
      if (_cancel && uploading && result.pending != null) {
        await repo.changePhoto(
          source,
          result.revision,
          slot,
          PhotoAction.cancelPhoto,
        );
      }
      _retry = null;
      if (mounted) ref.invalidate(provider);
    } on PhotoFailure catch (e) {
      _error = e.message;
    } on DatabaseFailure catch (e) {
      if (e.reason == 'duplicate' || e.reason == 'photos') _retry = null;
      _error = switch (e.reason) {
        'duplicate' =>
          'Choose two different photos for the cover and final result.',
        'photos' => 'Choose a valid JPEG or PNG, up to 4096 pixels per side.',
        _ =>
          'Could not confirm this change. Check the saved selection and retry.',
      };
      if (mounted && e.issue == DatabaseIssue.conflict) {
        ref.invalidate(provider);
      }
    } on Object {
      _error = 'Could not load this photo. Please try again.';
    } finally {
      if (mounted) {
        widget.onBusy(false);
        setState(() => _stage = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final inputs = widget.inputs;
    final ticket = inputs.pending;
    final idle = _stage == null;
    Widget slot(PhotoSlot slot, Uint8List? image, String label) {
      final pending = ticket?.slot == slot;
      final shown = pending ? ticket!.thumbnail : image;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            slot == PhotoSlot.cover ? 'Cover photo' : 'Final result',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: AppRadius.card,
            child: ColoredBox(
              color: AppColors.mint,
              child: SizedBox(
                height: 130,
                child: shown == null
                    ? const Icon(Icons.add_photo_alternate_outlined, size: 36)
                    : Image(
                        image: ref.watch(scopedImageProvider(shown)),
                        fit: BoxFit.contain,
                        semanticLabel: '$label preview',
                      ),
              ),
            ),
          ),
          if (pending) ...[
            const Text('Upload saved. Confirm this photo to continue.'),
            FilledButton.tonal(
              onPressed: idle
                  ? () => _change(slot, PhotoAction.selectPhoto)
                  : null,
              child: Text('Use $label'),
            ),
            TextButton(
              onPressed: idle
                  ? () => _change(slot, PhotoAction.cancelPhoto)
                  : null,
              child: const Text('Cancel upload'),
            ),
          ] else ...[
            OutlinedButton(
              onPressed: idle && ticket == null
                  ? () => _change(slot, PhotoAction.uploadPhoto)
                  : null,
              child: Text(image == null ? 'Choose $label' : 'Replace $label'),
            ),
            if (image != null)
              TextButton(
                onPressed: idle && ticket == null
                    ? () => _change(slot, PhotoAction.removePhoto)
                    : null,
                child: Text('Remove $label'),
              ),
          ],
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        const Text(
          'Choose two different JPEG or PNG photos. Progress photos stay private. Transparent areas become off-white.',
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.md,
          children: [
            Expanded(child: slot(PhotoSlot.cover, inputs.cover, 'cover photo')),
            Expanded(
              child: slot(PhotoSlot.result, inputs.result, 'final photo'),
            ),
          ],
        ),
        if (_stage case final stage?) ...[
          LinearProgressIndicator(semanticsLabel: stage),
          Text(_cancel ? 'Cancelling upload' : stage),
          if (stage != 'Saving selection')
            TextButton(
              onPressed: _cancel ? null : () => setState(() => _cancel = true),
              child: const Text('Cancel transfer'),
            ),
        ],
        if (_error != null) ...[
          Semantics(
            liveRegion: true,
            child: Text(
              _error!,
              style: const TextStyle(color: AppColors.error),
            ),
          ),
          if (_retry case final retry? when ticket == null)
            TextButton(
              onPressed: () =>
                  _change(retry.$1, PhotoAction.uploadPhoto, retry.$2),
              child: const Text('Retry upload'),
            ),
        ],
      ],
    );
  }
}
