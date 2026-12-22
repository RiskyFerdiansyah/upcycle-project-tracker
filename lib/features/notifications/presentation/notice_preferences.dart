import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_types.dart';
import '../../../theme/app_tokens.dart';
import '../../../widgets/async_content.dart';
import '../../community/application/social_providers.dart';
import '../domain/preferences.dart';

class NoticePreferences extends ConsumerWidget {
  const NoticePreferences({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ref
      .watch(noticePreferencesProvider)
      .when(
        skipLoadingOnRefresh: false,
        skipLoadingOnReload: false,
        loading: () => AsyncContent.loading(message: 'Loading preferences'),
        error: (_, _) => AsyncContent.error(
          title: 'Preferences unavailable',
          message: 'Check your access and connection, then try again.',
          onRetry: () => ref.invalidate(noticePreferencesProvider),
        ),
        data: (saved) => _Options(saved, key: ValueKey(saved.revision)),
      );
}

class _Options extends ConsumerStatefulWidget {
  const _Options(this.saved, {super.key});
  final NotificationPreferences saved;
  @override
  ConsumerState<_Options> createState() => _OptionsState();
}

class _OptionsState extends ConsumerState<_Options> {
  late final selected = {...widget.saved.enabled};
  bool saving = false;
  bool reload = false;
  String? failure;

  void discard({bool refresh = false}) {
    // A fast read can return the same revision without an intervening
    // loading frame. Explicitly discard the old draft in that case too.
    setState(() {
      selected
        ..clear()
        ..addAll(widget.saved.enabled);
      saving = false;
      reload = false;
      failure = null;
    });
    if (refresh) {
      ref.invalidate(inboxProvider);
      ref.invalidate(noticePreferencesProvider);
    }
  }

  Future<void> save() async {
    if (saving) return;
    final value = NotificationPreferences(widget.saved.revision, selected);
    setState(() {
      saving = true;
      failure = null;
    });
    try {
      final repo = await ref.read(socialRepositoryProvider.future);
      if (!mounted) return;
      await repo.savePreferences(value);
      if (!mounted) return;
      ref.invalidate(inboxProvider);
      ref.invalidate(noticePreferencesProvider);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Preferences saved')));
    } catch (e) {
      if (!mounted) return;
      final denied =
          e is DatabaseFailure &&
          [
            DatabaseIssue.permissionDenied,
            DatabaseIssue.accountChanged,
            DatabaseIssue.unauthenticated,
          ].contains(e.issue);
      if (denied) {
        discard(refresh: true);
        return;
      }
      setState(() {
        saving = false;
        reload = e is DatabaseFailure && e.issue == DatabaseIssue.conflict;
        failure = reload
            ? 'Your settings changed. Reload before editing again.'
            : 'Could not confirm your changes. Check your connection and try again.';
      });
    }
  }

  Widget option(NoticeOption option, String title, {String? hint}) =>
      SwitchListTile(
        title: Text(title),
        subtitle: hint == null ? null : Text(hint),
        value: selected.contains(option),
        onChanged: saving || reload
            ? null
            : (on) => setState(() {
                if (on) {
                  selected.add(option);
                } else {
                  selected.remove(option);
                }
              }),
      );

  Widget group(String text, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(text, style: Theme.of(context).textTheme.titleMedium),
        ),
        const SizedBox(height: AppSpacing.xs),
        Card(child: Column(children: children)),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final dirty = !setEquals(selected, widget.saved.enabled);
    return PopScope(
      canPop: !saving,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'In-app notifications',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.sm),
          const Text(
            'Choose which new updates appear in your inbox. Existing items stay there. Device push is off.',
          ),
          group('Community', [
            option(NoticeOption.like, 'Project likes'),
            option(NoticeOption.comment, 'Project comments'),
            option(NoticeOption.follow, 'New followers'),
          ]),
          group('Education', [
            option(NoticeOption.review, 'Reviews of my submissions'),
            option(NoticeOption.submission, 'Submissions to classes I teach'),
          ]),
          group('Inbox privacy', [
            option(
              NoticeOption.showDetails,
              'Show names and project titles',
              hint:
                  'Turn off to hide these details in new and existing Community notifications.',
            ),
          ]),
          const SizedBox(height: AppSpacing.md),
          if (saving)
            const LinearProgressIndicator(semanticsLabel: 'Saving preferences'),
          if (failure != null)
            Semantics(
              liveRegion: true,
              child: Text(
                failure!,
                style: const TextStyle(color: AppColors.error),
              ),
            ),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              if (reload)
                OutlinedButton(
                  onPressed: () => discard(refresh: true),
                  child: const Text('Reload settings'),
                )
              else ...[
                TextButton(
                  onPressed: !dirty || saving ? null : discard,
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: !dirty || saving ? null : save,
                  child: Text(saving ? 'Saving…' : 'Save changes'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
