import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/destinations.dart';
import '../../../core/database/database_types.dart';
import '../../../layouts/page_gutter.dart';
import '../../../theme/app_tokens.dart';
import '../../../widgets/async_content.dart';
import '../../education/application/education_providers.dart';
import '../../education/domain/classroom.dart';
import '../../notifications/presentation/class_notices.dart';
import '../../workspace/application/workspace_access_provider.dart';
import '../application/publication_providers.dart';
import '../application/social_providers.dart';
import '../domain/social.dart';
import 'publication_card.dart';
import 'social_controls.dart';

class CreatorScreen extends ConsumerStatefulWidget {
  const CreatorScreen(this.creatorId, {super.key});
  final String creatorId;
  @override
  ConsumerState<CreatorScreen> createState() => _CreatorState();
}

class _CreatorState extends ConsumerState<CreatorScreen> {
  final history = <DatabaseCursor?>[null];
  @override
  Widget build(BuildContext context) {
    final provider = portfolioProvider((
      creatorId: widget.creatorId,
      after: history.last,
    ));
    void refresh() {
      ref.invalidate(provider);
      ref.invalidate(socialStateProvider);
      ref.invalidate(activeVersionProvider);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Creator portfolio'),
        leading: BackButton(onPressed: () => AppRoute.home.popOrGo(context)),
        actions: [
          IconButton(
            tooltip: 'Refresh portfolio',
            onPressed: refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: PageGutter(
          maxWidth: AppSize.listWidth,
          child: ref
              .watch(provider)
              .when(
                skipLoadingOnRefresh: false,
                loading: () => AsyncContent.loading(),
                error: (_, _) => AsyncContent.error(
                  message: 'Could not load this portfolio.',
                  onRetry: refresh,
                ),
                data: (page) {
                  final projects = page.records;
                  final first = projects.firstOrNull;
                  final live = first != null
                      ? ref.watch(activeVersionProvider(first.id))
                      : null;
                  if (first != null) {
                    ref.listen(activeVersionProvider(first.id), (_, next) {
                      final n = next.asData?.value;
                      if (n != null && n != first.version) {
                        ref.invalidate(provider);
                      }
                    });
                  }
                  return ListView(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    children: [
                      if (first == null)
                        const Text('No more published projects.')
                      else if (live?.asData?.value == first.version) ...[
                        Row(
                          children: [
                            CreatorAvatar(first.creatorName, large: true),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    first.creatorName,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.headlineSmall,
                                  ),
                                  SocialControls(first, followOnly: true),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Published projects',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 16),
                        for (final p in projects)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: PublicationCard(p, key: ValueKey(p.id)),
                          ),
                      ] else if (live?.isLoading == true)
                        AsyncContent.loading()
                      else
                        const Text('Portfolio unavailable.'),
                      PageButtons(
                        back: history.length > 1
                            ? () => setState(() => history.removeLast())
                            : null,
                        next: page.nextCursor == null
                            ? null
                            : () =>
                                  setState(() => history.add(page.nextCursor)),
                      ),
                    ],
                  );
                },
              ),
        ),
      ),
    );
  }
}

class CommunityActivity extends ConsumerStatefulWidget {
  const CommunityActivity({
    this.following = false,
    this.initialRole,
    super.key,
  });
  final bool following;
  final ClassRole? initialRole;
  @override
  ConsumerState<CommunityActivity> createState() => _ActivityState();
}

class _ActivityState extends ConsumerState<CommunityActivity>
    with SocialMutation {
  final history = <String?>[null];
  late ClassRole? selected = widget.initialRole;
  void refresh() {
    ref.invalidate(classNoticesProvider);
    ref.invalidate(inboxProvider);
    ref.invalidate(followingProvider);
    ref.invalidate(activeVersionProvider);
  }

  Widget pages(String? next) => PageButtons(
    back: history.length == 1
        ? null
        : () => setState(() => history.removeLast()),
    next: next == null ? null : () => setState(() => history.add(next)),
  );
  ActivityLink? visible(ActivityLink? link) {
    if (link == null) return null;
    return ref.watch(activeVersionProvider(link.target.id)).asData?.value ==
            link.target.version
        ? link
        : null;
  }

  Widget eventTile(CommunityEvent entry) {
    final link = visible(entry.link);
    final label = switch (entry.kind) {
      EventKind.like => 'liked your project',
      EventKind.comment => 'commented on your project',
      EventKind.follow => 'followed you',
      null => '',
    };
    return Card(
      child: ListTile(
        leading: Icon(
          entry.read
              ? Icons.notifications_none_rounded
              : Icons.notifications_active_outlined,
          color: AppColors.primary,
        ),
        title: Text(
          link == null ? 'Activity unavailable' : '${link.name} $label',
          style: TextStyle(
            fontWeight: entry.read ? FontWeight.normal : FontWeight.bold,
          ),
        ),
        subtitle: link == null ? null : Text(link.title),
        onTap: link == null
            ? null
            : () => context.pushNamed(
                AppRoute.publication.name,
                pathParameters: {'id': link.target.id},
              ),
        trailing: entry.read
            ? const Icon(Icons.done_all, semanticLabel: 'Read')
            : IconButton(
                tooltip: 'Mark as read',
                icon: const Icon(Icons.done),
                onPressed: busy
                    ? null
                    : () async {
                        if (await run((repo) => repo.markRead(entry.id)) &&
                            mounted) {
                          ref.invalidate(inboxProvider);
                        }
                      },
              ),
      ),
    );
  }

  Widget followTile(FollowedCreator person) {
    final link = visible(person.latest);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (link != null)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CreatorAvatar(link.name),
                title: Text(link.name),
                subtitle: Text('Latest project · ${link.title}'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.pushNamed(
                  AppRoute.creator.name,
                  pathParameters: {'id': person.id},
                ),
              )
            else
              const Text('No available project'),
            TextButton(
              onPressed: busy
                  ? null
                  : () => run(
                      (repo) => repo.unfollow(person.id, person.revision),
                      follows: true,
                    ),
              child: const Text('Unfollow'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final follows = widget.following;
    final isolated = !follows && ref.watch(isolatedEducationProvider);
    final access = isolated
        ? resolvedWorkspaceAccess(ref.watch(workspaceAccessProvider))
        : null;
    final choices = <ClassRole?, String>{
      null: 'Community',
      if (access?.learning == true) ClassRole.student: 'Learning',
      if (access?.teaching == true) ClassRole.educator: 'Teaching',
    };
    final role = selected;
    Widget error(Object _, StackTrace _) => AsyncContent.error(
      message: 'Could not load this page.',
      onRetry: refresh,
    );
    Widget loading() => AsyncContent.loading();
    final after = history.last;
    final list = role != null && !follows
        ? choices.containsKey(role)
              ? ClassNotices(role, key: ValueKey(role))
              : ListView(
                  children: [
                    if (isolated && access == null)
                      AsyncContent.loading()
                    else
                      AsyncContent.error(
                        title: 'Notifications unavailable',
                        message:
                            'Check your workspace access or return to Community.',
                        onRetry: () {
                          ref.invalidate(educationAccessProvider);
                          ref.invalidate(workspaceClaimsProvider);
                        },
                      ),
                  ],
                )
        : follows
        ? ref
              .watch(followingProvider(after))
              .when(
                skipLoadingOnRefresh: false,
                loading: loading,
                error: error,
                data: (page) => ListView(
                  children: [
                    if (page.rows.isEmpty)
                      AsyncContent.empty(
                        title: 'No creators here yet',
                        message: 'Follow a creator from a Community tutorial.',
                      ),
                    for (final item in page.rows) followTile(item),
                    pages(page.next),
                  ],
                ),
              )
        : ref
              .watch(inboxProvider(after))
              .when(
                skipLoadingOnRefresh: false,
                loading: loading,
                error: error,
                data: (page) => ListView(
                  children: [
                    if (page.rows.isEmpty)
                      AsyncContent.empty(
                        title: 'You’re all caught up',
                        message:
                            'New likes, comments and follows will appear here.',
                      ),
                    for (final item in page.rows) eventTile(item),
                    pages(page.next),
                  ],
                ),
              );
    return Scaffold(
      appBar: AppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(follows ? 'Following' : 'Notifications'),
        ),
        leading: BackButton(onPressed: () => AppRoute.home.popOrGo(context)),
        actions: [
          if (isolated)
            IconButton(
              tooltip: 'Notifications and privacy',
              icon: const Icon(Icons.tune_rounded),
              onPressed: () => context.pushNamed(AppRoute.settings.name),
            ),
          IconButton(
            tooltip: 'Refresh activity',
            onPressed: refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: PageGutter(
          maxWidth: AppSize.listWidth,
          child: choices.length == 1 && role == null
              ? list
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final entry in choices.entries)
                          ChoiceChip(
                            label: Text(entry.value),
                            selected: role == entry.key,
                            onSelected: (_) =>
                                setState(() => selected = entry.key),
                          ),
                      ],
                    ),
                    Expanded(child: list),
                  ],
                ),
        ),
      ),
    );
  }
}
