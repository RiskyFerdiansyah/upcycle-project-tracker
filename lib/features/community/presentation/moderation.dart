import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/destinations.dart';
import '../../../layouts/page_gutter.dart';
import '../../../theme/app_tokens.dart';
import '../../../widgets/async_content.dart';
import '../application/publication_providers.dart';
import '../application/social_providers.dart';
import '../domain/social.dart';

class ReportButton extends ConsumerStatefulWidget {
  const ReportButton(this.target, {this.comment, super.key});
  final SocialTarget target;
  final CommunityComment? comment;
  @override
  ConsumerState<ReportButton> createState() => _ReportState();
}

class _ReportState extends ConsumerState<ReportButton> {
  bool pending = false;
  Future<void> submit() async {
    final repo = ref.read(socialRepositoryProvider.future);
    final target = widget.target;
    final comment = widget.comment;
    final reason = await showDialog<ReportReason>(
      context: context,
      builder: (_) => _ReportDialog(comment != null),
    );
    if (!mounted || reason == null) return;
    setState(() => pending = true);
    try {
      await (await repo).report(target, comment, reason);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Report sent for review.')),
        );
      }
    } on Object catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(socialError(error))));
      }
    } finally {
      if (mounted) setState(() => pending = false);
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: pending ? null : submit,
    tooltip: widget.comment == null ? 'Report project' : 'Report comment',
    icon: const Icon(Icons.flag_outlined),
  );
}

class _ReportDialog extends StatefulWidget {
  const _ReportDialog(this.comment);
  final bool comment;
  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  ReportReason? reason;
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.comment ? 'Report this comment' : 'Report this project'),
    scrollable: true,
    content: RadioGroup<ReportReason>(
      groupValue: reason,
      onChanged: (value) => setState(() => reason = value),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Only authorized reviewers can see your report.'),
          for (final r in ReportReason.values)
            RadioListTile<ReportReason>(
              contentPadding: EdgeInsets.zero,
              value: r,
              title: Text(r.label),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: reason == null ? null : () => Navigator.pop(context, reason),
        child: const Text('Send report'),
      ),
    ],
  );
}

class ReviewScreen extends ConsumerStatefulWidget {
  const ReviewScreen({super.key});
  @override
  ConsumerState<ReviewScreen> createState() => _ReviewState();
}

class _ReviewState extends ConsumerState<ReviewScreen> {
  bool history = false, busy = false;
  final pages = <String?>[null];
  void refresh() {
    ref.invalidate(reviewerProvider);
    ref.invalidate(casesProvider);
  }

  void show(bool value) => setState(() {
    history = value;
    pages
      ..clear()
      ..add(null);
  });
  Future<void> decide(ReviewCase item, bool remove) async {
    final repo = ref.read(socialRepositoryProvider.future);
    final label = remove
        ? 'Remove ${item.kind.toLowerCase()}'
        : 'Dismiss report';
    var note = '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text('$label?'),
          scrollable: true,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                remove
                    ? 'This content will no longer be available in Community. The decision will be recorded.'
                    : 'Close this report without removing the content.',
              ),
              const SizedBox(height: 12),
              TextField(
                maxLength: 240,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Decision reason'),
                onChanged: (value) => update(() => note = value.trim()),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: note.isEmpty
                  ? null
                  : () => Navigator.pop(context, true),
              child: const Text('Confirm decision'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => busy = true);
    try {
      await (await repo).decide(item.id, remove, note);
      if (!mounted) return;
      show(false);
      ref.invalidate(discoveryProvider);
      ref.invalidate(inboxProvider);
      ref.invalidate(followingProvider);
      ref.invalidate(publicationStatusProvider);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Decision recorded.')));
    } on Object catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(socialError(e))));
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
        refresh();
      }
    }
  }

  Widget tile(ReviewCase item) {
    final id = item.publicationId;
    final available =
        id != null &&
        ref.watch(activeVersionProvider(id)).asData?.value == item.version;
    if (id != null && item.kind == 'Comment') {
      ref.listen(sequenceProvider((id: id, version: item.version)), (
        old,
        next,
      ) {
        if (old?.asData?.value != null &&
            old?.asData?.value != next.asData?.value) {
          ref.invalidate(casesProvider);
        }
      });
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${item.kind} · ${item.reason.label}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(
              'Case ${item.id.substring(0, 8)} · Version ${item.version}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            if (history) ...[
              Text(switch (item.outcome) {
                'remove' => 'Removed',
                'dismiss' => 'Dismissed',
                _ => 'Closed after content changed',
              }, style: Theme.of(context).textTheme.titleSmall),
              Text(item.note ?? ''),
              Text(
                item.decidedAt.toString().split('.').first,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ] else ...[
              if (available) ...[
                Text(
                  item.title!,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                if (item.body!.isNotEmpty) Text(item.body!),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    icon: const Icon(Icons.menu_book_outlined),
                    onPressed: () => context.pushNamed(
                      AppRoute.publication.name,
                      pathParameters: {'id': id},
                    ),
                    label: const Text('View tutorial'),
                  ),
                ),
              ] else
                const Text(
                  'The reported version is unavailable or has changed.',
                ),
              if (!item.eligible)
                const Text('Another reviewer must decide this case.')
              else
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: busy ? null : () => decide(item, false),
                      child: const Text('Dismiss report'),
                    ),
                    if (available)
                      FilledButton(
                        onPressed: busy ? null : () => decide(item, true),
                        child: Text('Remove ${item.kind.toLowerCase()}'),
                      ),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final access = ref.watch(reviewerProvider);
    final allowed = access.asData?.value == true;
    final state = allowed
        ? ref.watch(casesProvider((history: history, after: pages.last)))
        : null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Community review'),
        leading: BackButton(onPressed: () => AppRoute.home.popOrGo(context)),
        actions: [
          IconButton(
            tooltip: 'Refresh reports',
            onPressed: busy ? null : refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: PageGutter(
          maxWidth: AppSize.listWidth,
          child: !allowed
              ? access.isLoading
                    ? AsyncContent.loading()
                    : AsyncContent.empty(
                        title: 'Restricted access',
                        message:
                            'Only designated Community reviewers can open this page.',
                      )
              : ListView(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  children: [
                    Wrap(
                      spacing: 12,
                      children: [
                        ChoiceChip(
                          selected: !history,
                          label: const Text('Open reports'),
                          onSelected: busy ? null : (_) => show(false),
                        ),
                        ChoiceChip(
                          selected: history,
                          label: const Text('Decision history'),
                          onSelected: busy ? null : (_) => show(true),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    state!.when(
                      skipLoadingOnRefresh: false,
                      loading: () => AsyncContent.loading(),
                      error: (_, _) => AsyncContent.error(
                        message: 'Could not verify access or load reports.',
                        onRetry: refresh,
                      ),
                      data: (page) => Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (page.rows.isEmpty)
                            Text(
                              history
                                  ? 'No decisions yet.'
                                  : 'No open reports.',
                            ),
                          for (final item in page.rows) tile(item),
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            children: [
                              if (pages.length > 1)
                                TextButton(
                                  onPressed: () =>
                                      setState(() => pages.removeLast()),
                                  child: const Text('Previous page'),
                                ),
                              if (page.next != null)
                                TextButton(
                                  onPressed: () =>
                                      setState(() => pages.add(page.next)),
                                  child: const Text('Next page'),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
