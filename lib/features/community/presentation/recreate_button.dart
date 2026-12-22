import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/destinations.dart';
import '../../../core/database/database_types.dart';
import '../application/publication_providers.dart';
import '../domain/publication.dart';

class RecreateButton extends ConsumerStatefulWidget {
  const RecreateButton(this.project, {super.key});
  final Publication project;
  @override
  ConsumerState<RecreateButton> createState() => _RecreateButtonState();
}

class _RecreateButtonState extends ConsumerState<RecreateButton> {
  bool _busy = false;
  Future<void> _recreate(Future<String> Function(Publication) create) async {
    final source = widget.project;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Recreate this project?'),
        content: Text(
          'Start a private copy of “${source.title}” by ${source.creatorName} (version ${source.version}). Materials, tools and steps are included. Your progress starts at zero. An existing copy will reopen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    if (!mounted || accepted != true || _busy || source != widget.project) {
      return;
    }
    setState(() => _busy = true);
    try {
      final id = await create(source);
      if (mounted) {
        context.pushNamed(
          AppRoute.privateProjectDetails.name,
          pathParameters: {'projectId': id},
        );
      }
    } on Object catch (e) {
      if (!mounted) return;
      final gone = e is DatabaseFailure && e.issue == DatabaseIssue.notFound;
      if (gone) ref.invalidate(publicationDetailProvider(source.id));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            gone
                ? 'This version is no longer available.'
                : 'Could not open your copy. Please try again.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final create = ref.watch(recreateProvider);
    return FilledButton.icon(
      onPressed: _busy ? null : () => _recreate(create),
      icon: const Icon(Icons.content_copy_rounded),
      label: Text(_busy ? 'Opening…' : 'Recreate'),
    );
  }
}
