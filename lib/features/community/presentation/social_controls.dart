import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/destinations.dart';
import '../../../theme/app_tokens.dart';
import '../../../widgets/async_content.dart';
import '../application/publication_providers.dart';
import '../application/social_providers.dart';
import '../domain/publication.dart';
import '../domain/social.dart';
import 'moderation.dart';

class CreatorAvatar extends StatelessWidget {
  const CreatorAvatar(this.name, {this.large = false, super.key});
  final String name;
  final bool large;
  @override
  Widget build(BuildContext context) {
    final words = name.trim().split(RegExp(r'\s+'));
    final initials = [
      words.first,
      if (words.length > 1) words.last,
    ].map((s) => s.characters.first.toUpperCase()).join();
    return CircleAvatar(
      radius: large ? 31 : 19,
      backgroundColor: AppColors.primary,
      foregroundColor: Colors.white,
      child: Text(
        initials,
        style:
            (large
                    ? Theme.of(context).textTheme.titleLarge
                    : Theme.of(context).textTheme.labelLarge)
                ?.copyWith(color: AppColors.surface),
      ),
    );
  }
}

class CreatorIdentity extends StatelessWidget {
  const CreatorIdentity(this.project, {super.key});
  final Publication project;
  @override
  Widget build(BuildContext context) => TextButton(
    style: TextButton.styleFrom(
      padding: const EdgeInsets.symmetric(vertical: 4),
    ),
    onPressed: () => context.pushNamed(
      AppRoute.creator.name,
      pathParameters: {'id': project.creatorId},
    ),
    child: Row(
      children: [
        CreatorAvatar(project.creatorName),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'By ${project.creatorName}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(
                'View portfolio',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: AppColors.primary),
              ),
            ],
          ),
        ),
        const Icon(Icons.chevron_right_rounded),
      ],
    ),
  );
}

// Keep a single pending action per control. Authentication is checked again
// by the captured account scope when the request completes.
mixin SocialMutation<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  bool busy = false;
  Future<bool> run(
    Future<void> Function(SocialRepository) action, {
    SocialTarget? target,
    bool follows = false,
  }) async {
    if (busy) return false;
    setState(() => busy = true);
    try {
      final repo = await ref.read(socialRepositoryProvider.future);
      if (!mounted) return false;
      await action(repo);
      return true;
    } on Object catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(socialError(e))));
      }
      return false;
    } finally {
      if (mounted) {
        if (follows) {
          ref.invalidate(followingProvider);
          ref.invalidate(socialStateProvider);
        } else if (target != null) {
          ref.invalidate(socialStateProvider(target));
        }
        setState(() => busy = false);
      }
    }
  }
}

class SocialControls extends ConsumerStatefulWidget {
  const SocialControls(
    this.project, {
    this.followOnly = false,
    this.reporting = false,
    super.key,
  });
  final Publication project;
  final bool followOnly;
  final bool reporting;
  @override
  ConsumerState<SocialControls> createState() => _ControlsState();
}

class _ControlsState extends ConsumerState<SocialControls> with SocialMutation {
  @override
  Widget build(BuildContext context) {
    final project = widget.project;
    final target = project.target;
    final provider = socialStateProvider(target);
    final status = ref.watch(provider);
    final value = status.asData?.value;
    if (status.hasError) {
      return TextButton.icon(
        onPressed: () {
          ref.invalidate(sequenceProvider(target));
          ref.invalidate(provider);
        },
        icon: const Icon(Icons.refresh),
        label: const Text('Retry interactions'),
      );
    }
    if (value == null) {
      return const SizedBox(
        height: 48,
        child: Center(child: LinearProgressIndicator()),
      );
    }
    final following = value.following;
    return Wrap(
      spacing: AppSpacing.xs,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (widget.followOnly)
          Text(
            '${value.followers} ${value.followers == 1 ? "follower" : "followers"}',
          ),
        if (!widget.followOnly) ...[
          TextButton.icon(
            onPressed: busy
                ? null
                : () => run(
                    (r) => r.like(target, !value.liked, value.likeRevision),
                    target: target,
                  ),
            icon: Icon(
              value.liked ? Icons.favorite : Icons.favorite_border,
              color: value.liked ? AppColors.primary : null,
            ),
            label: Text('${value.liked ? "Unlike" : "Like"} (${value.likes})'),
          ),
          TextButton.icon(
            onPressed: () => context.pushNamed(
              AppRoute.discussion.name,
              pathParameters: {
                'id': target.id,
                'version': target.version.toString(),
              },
            ),
            icon: const Icon(Icons.mode_comment_outlined),
            label: Text('Comments (${value.comments})'),
          ),
        ],
        if (widget.reporting && !value.mine) ReportButton(target),
        if (!value.mine)
          TextButton.icon(
            onPressed: busy
                ? null
                : () => run(
                    (r) => following
                        ? r.unfollow(project.creatorId, value.followRevision)
                        : r.follow(target, value.followRevision),
                    follows: true,
                  ),
            icon: Icon(
              following
                  ? Icons.person_remove_outlined
                  : Icons.person_add_alt_1_outlined,
            ),
            label: Text(following ? 'Unfollow' : 'Follow'),
          ),
      ],
    );
  }
}

class PageButtons extends StatelessWidget {
  const PageButtons({this.back, this.next, super.key});
  final VoidCallback? back, next;
  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    children: [
      if (back != null)
        TextButton(onPressed: back, child: const Text('Previous page')),
      if (next != null)
        TextButton(onPressed: next, child: const Text('Next page')),
    ],
  );
}

class DiscussionScreen extends ConsumerStatefulWidget {
  const DiscussionScreen(this.target, {super.key});
  final SocialTarget target;
  @override
  ConsumerState<DiscussionScreen> createState() => _DiscussionState();
}

class _DiscussionState extends ConsumerState<DiscussionScreen>
    with SocialMutation {
  final input = TextEditingController();
  final pages = <String?>[null];
  CommunityComment? editing;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  void reset() {
    setState(() {
      input.clear();
      editing = null;
      pages
        ..clear()
        ..add(null);
    });
    ref.invalidate(discussionProvider);
  }

  Future<void> submit() async {
    final text = input.text.trim();
    final row = editing;
    if (text.isEmpty) return;
    final done = await run(
      (r) => row == null
          ? r.post(widget.target, text)
          : r.edit(widget.target, row, text),
      target: widget.target,
    );
    if (mounted && done) reset();
  }

  Future<void> remove(CommunityComment comment) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete your comment?'),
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
    if (!mounted || yes != true) return;
    final done = await run(
      (r) => r.remove(widget.target, comment),
      target: widget.target,
    );
    if (mounted && done) reset();
  }

  Widget tile(CommunityComment item) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CreatorAvatar(item.name),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  item.name,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (!item.mine) ReportButton(widget.target, comment: item),
              if (item.mine) ...[
                IconButton(
                  tooltip: 'Edit comment',
                  onPressed: busy
                      ? null
                      : () => setState(() {
                          editing = item;
                          input.text = item.body;
                        }),
                  icon: const Icon(Icons.edit_outlined),
                ),
                IconButton(
                  tooltip: 'Delete comment',
                  onPressed: busy ? null : () => remove(item),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Text(item.body),
          if (item.revision > 1)
            const Text('Edited', style: TextStyle(color: AppColors.mutedText)),
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final target = widget.target;
    final live = ref.watch(activeVersionProvider(target.id));
    final open = live.asData?.value == target.version;
    final provider = discussionProvider((target: target, after: pages.last));
    final data = open ? ref.watch(provider) : null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Comments'),
        leading: BackButton(onPressed: () => AppRoute.home.popOrGo(context)),
        actions: [
          IconButton(
            tooltip: 'Refresh comments',
            onPressed: () {
              ref.invalidate(sequenceProvider(target));
              ref.invalidate(provider);
              ref.invalidate(activeVersionProvider(target.id));
            },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: AppSize.listWidth),
            child: !open
                ? live.isLoading
                      ? AsyncContent.loading()
                      : AsyncContent.empty(
                          title: 'Comments unavailable',
                          message: 'Refresh or return to Community.',
                        )
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      TextField(
                        controller: input,
                        maxLength: 500,
                        minLines: 2,
                        maxLines: 5,
                        enabled: !busy,
                        decoration: InputDecoration(
                          labelText: editing == null
                              ? 'Add a comment'
                              : 'Edit your comment',
                          helperText:
                              'Keep it kind. Leave out personal details.',
                          helperMaxLines: 2,
                        ),
                      ),
                      Wrap(
                        alignment: WrapAlignment.end,
                        children: [
                          if (editing != null)
                            TextButton(
                              onPressed: busy ? null : reset,
                              child: const Text('Cancel'),
                            ),
                          ValueListenableBuilder(
                            valueListenable: input,
                            builder: (_, value, _) => FilledButton(
                              onPressed: busy || value.text.trim().isEmpty
                                  ? null
                                  : submit,
                              child: Text(
                                editing == null
                                    ? 'Post comment'
                                    : 'Save changes',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      data!.when(
                        skipLoadingOnRefresh: false,
                        loading: () => AsyncContent.loading(),
                        error: (_, _) => AsyncContent.error(
                          message: 'Could not load comments.',
                          onRetry: () => ref.invalidate(provider),
                        ),
                        data: (page) => Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (page.rows.isEmpty)
                              const Text(
                                'No comments yet. Start the conversation.',
                              ),
                            for (final row in page.rows) tile(row),
                            PageButtons(
                              back: pages.length > 1
                                  ? () => setState(() => pages.removeLast())
                                  : null,
                              next: page.next == null
                                  ? null
                                  : () => setState(() => pages.add(page.next)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
