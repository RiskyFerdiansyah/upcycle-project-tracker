import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_configuration.dart';
import '../../app/destinations.dart';
import '../../core/database/database_types.dart';
import '../../features/projects/application/private_project_providers.dart';
import '../../features/projects/domain/project_record.dart';
import '../../layouts/page_gutter.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/async_content.dart';
import '../project/private_project_feedback.dart';
import '../project/project_documentation_section.dart';

class PrivateProjectsContent extends ConsumerWidget {
  const PrivateProjectsContent({required this.accountId, super.key});

  final String accountId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = privateProjectsProvider(accountId);
    final future = ref.watch(provider.future);
    void retry() => ref.invalidate(provider);

    return SafeArea(
      top: false,
      child: PageGutter(
        maxWidth: AppSize.listWidth,
        child: FutureBuilder<DatabasePage<ProjectRecord>>(
          future: future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return projectStatus(
                AsyncContent.loading(message: 'Loading your projects'),
              );
            }
            if (snapshot.hasError) {
              return projectStatus(
                AsyncContent.error(
                  title: 'Could not load your projects',
                  message: projectFailureMessage(snapshot.error!),
                  onRetry: retry,
                ),
              );
            }
            final page = snapshot.requireData;
            if (!page.metadata.isServerConfirmed) {
              return projectStatus(
                AsyncContent.error(
                  title: 'Projects could not be confirmed',
                  message: unconfirmedProjectMessage(page.metadata),
                  onRetry: retry,
                ),
              );
            }
            if (page.records.isEmpty) {
              return projectStatus(
                AsyncContent.empty(
                  icon: Icons.folder_open_rounded,
                  title: 'No projects yet',
                  message: 'Save a private draft to start tracking your ideas.',
                  action: (
                    label: 'Create a draft',
                    onPressed: () =>
                        context.pushNamed(AppRoute.createProject.name),
                  ),
                ),
              );
            }
            return _ProjectPageList(
              key: ObjectKey(future),
              accountId: accountId,
              firstPage: page,
              onRefresh: retry,
            );
          },
        ),
      ),
    );
  }
}

class _ProjectPageList extends ConsumerStatefulWidget {
  const _ProjectPageList({
    required this.accountId,
    required this.firstPage,
    required this.onRefresh,
    super.key,
  });

  final String accountId;
  final DatabasePage<ProjectRecord> firstPage;
  final VoidCallback onRefresh;

  @override
  ConsumerState<_ProjectPageList> createState() => _ProjectPageListState();
}

class _ProjectPageListState extends ConsumerState<_ProjectPageList> {
  late final _projects = {
    for (final project in widget.firstPage.records) project.key.id: project,
  };
  late DatabaseCursor? _next = widget.firstPage.nextCursor;
  bool _loadingMore = false;
  String? _pageError;

  Future<void> _loadMore() async {
    final cursor = _next;
    if (_loadingMore || cursor == null) return;
    setState(() {
      _loadingMore = true;
      _pageError = null;
    });
    try {
      final repository = await ref.read(
        privateProjectRepositoryProvider(widget.accountId).future,
      );
      final page = await readProjectPage(repository, after: cursor);
      if (!mounted) return;
      if (!page.metadata.isServerConfirmed) {
        setState(() => _pageError = unconfirmedProjectMessage(page.metadata));
        return;
      }
      setState(() {
        for (final project in page.records) {
          _projects[project.key.id] = project;
        }
        _next = page.nextCursor;
      });
    } on Object catch (error) {
      if (mounted) setState(() => _pageError = projectFailureMessage(error));
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final projects = _projects.values.toList();
    return ListView.builder(
      primary: false,
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      itemCount: projects.length + 2,
      itemBuilder: (context, index) {
        if (index == 0) {
          return ListTile(
            title: Text(
              'Your private projects',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            subtitle: const Text(
              publicDemo
                  ? 'Demo projects in this browser'
                  : 'Confirmed by the database',
            ),
            trailing: IconButton(
              onPressed: widget.onRefresh,
              icon: const Icon(Icons.refresh_rounded),
              tooltip: 'Refresh projects',
            ),
          );
        }
        if (index > projects.length) {
          return Column(
            children: [
              if (_pageError case final message?)
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Text(message),
                ),
              if (_next != null)
                TextButton(
                  onPressed: _loadingMore ? null : _loadMore,
                  child: Text(
                    _loadingMore
                        ? 'Loading more projects'
                        : _pageError == null
                        ? 'Load more'
                        : 'Retry loading more',
                  ),
                ),
            ],
          );
        }
        final project = projects[index - 1];
        return Card(
          key: ValueKey(project.key.id),
          child: ListTile(
            leading:
                !publicDemo && project.documentationEnabled && project.canManage
                ? PrivateProjectCover(
                    document: (
                      accountId: widget.accountId,
                      project: project.key,
                    ),
                    thumbnail: true,
                  )
                : const Icon(Icons.folder_outlined),
            title: Text(
              projectTitle(project),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (project.description.isNotEmpty)
                    Text(
                      project.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ProjectProgressSummary(project: project),
                ],
              ),
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => context.pushNamed(
              AppRoute.privateProjectDetails.name,
              pathParameters: {'projectId': project.key.id},
            ),
          ),
        );
      },
    );
  }
}
