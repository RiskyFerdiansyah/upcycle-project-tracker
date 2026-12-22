import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/app_configuration.dart';
import '../../app/destinations.dart';
import '../../core/database/database_types.dart';
import '../../features/community/presentation/publication_controls.dart';
import '../../features/education/application/education_providers.dart';
import '../../features/education/presentation/assignment_screen.dart'
    show confirmAssignment;
import '../../features/projects/application/private_project_providers.dart';
import '../../features/projects/application/project_documentation_providers.dart';
import '../../features/projects/domain/project_documentation.dart';
import '../../features/projects/domain/project_media_store.dart';
import '../../features/projects/domain/project_record.dart';
import '../../features/projects/domain/project_repository.dart';
import '../../features/projects/domain/project_structure.dart';
import '../../layouts/page_gutter.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/async_content.dart';
import 'private_project_feedback.dart';
import 'project_structure_editor.dart';
import 'project_documentation_section.dart';

class PrivateProjectScreen extends ConsumerWidget {
  const PrivateProjectScreen({
    required this.accountId,
    required this.projectId,
    this.editing = false,
    super.key,
  });

  final String accountId;
  final String projectId;
  final bool editing;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = privateProjectProvider((uid: accountId, id: projectId));
    final future = ref.watch(provider.future);
    void reload() => ref.invalidate(provider);

    return FutureBuilder<DatabaseRead<ProjectRecord>>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return _ProjectScaffold(
            title: 'Private project',
            body: projectStatus(
              AsyncContent.loading(message: 'Loading project'),
            ),
          );
        }
        if (snapshot.hasError) {
          return _ProjectScaffold(
            title: 'Private project',
            body: projectStatus(
              AsyncContent.error(
                title: 'Could not open this project',
                message: projectFailureMessage(snapshot.error!),
                onRetry: reload,
              ),
            ),
          );
        }
        final result = snapshot.requireData;
        if (!result.metadata.isServerConfirmed) {
          return _ProjectScaffold(
            title: 'Private project',
            body: projectStatus(
              AsyncContent.error(
                title: 'Project could not be confirmed',
                message: unconfirmedProjectMessage(result.metadata),
                onRetry: reload,
              ),
            ),
          );
        }
        final project = result.value;
        if (project == null || (editing && !project.canEdit)) {
          return _ProjectScaffold(
            title: 'Private project',
            body: projectStatus(
              AsyncContent.empty(
                title: project == null
                    ? 'Project not found'
                    : 'Editing is unavailable',
                message: project == null
                    ? 'This project is unavailable in your account.'
                    : 'Completed projects must be reopened before editing. Managed projects are read-only here.',
                action: (
                  label: 'My Projects',
                  onPressed: () => context.goNamed(AppRoute.projects.name),
                ),
              ),
            ),
          );
        }
        return editing
            ? PrivateProjectForm(
                key: ObjectKey(future),
                accountId: accountId,
                project: project,
                onReload: reload,
              )
            : _PrivateProjectDetails(
                key: ObjectKey(future),
                accountId: accountId,
                project: project,
                onReload: reload,
              );
      },
    );
  }
}

class _PrivateProjectDetails extends ConsumerStatefulWidget {
  const _PrivateProjectDetails({
    required this.accountId,
    required this.project,
    required this.onReload,
    super.key,
  });

  final String accountId;
  final ProjectRecord project;
  final VoidCallback onReload;

  @override
  ConsumerState<_PrivateProjectDetails> createState() =>
      _PrivateProjectDetailsState();
}

class _PrivateProjectDetailsState
    extends ConsumerState<_PrivateProjectDetails> {
  bool _busy = false;
  DatabaseIssue? _failure;

  Future<void> _runMutation(Future<void> Function() operation) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failure = null;
    });
    try {
      await operation();
    } on Object catch (error) {
      if (mounted) setState(() => _failure = _issue(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() => _runMutation(() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete private draft?'),
        content: Text(
          '“${projectTitle(widget.project)}” will be permanently removed from My Projects.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete draft'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    await ref
        .read(privateProjectActionsProvider)
        .delete(widget.accountId, widget.project);
    if (!mounted) return;
    _notice(context, 'Private draft deleted.');
    context.goNamed(AppRoute.projects.name);
  });

  @override
  Widget build(BuildContext context) {
    final project = widget.project;
    final failure = _failure;
    final isolated = !publicDemo && ref.watch(isolatedEducationProvider);
    final signal = isolated ? ref.watch(educationAccessProvider) : null;
    final state = signal?.asData?.value != null
        ? ref.watch(projectLinkProvider(project.key.id)).asData?.value
        : null;
    final linked =
        signal == null ||
            (signal.hasValue && !signal.isLoading && signal.value == null)
        ? false
        : state?.linked;
    final permission = state?.permission;
    final stale =
        failure == DatabaseIssue.conflict || failure == DatabaseIssue.notFound;
    final theme = Theme.of(context);
    final canChange = !_busy && !stale;
    final structure = project.structure ?? ProjectStructure.empty;
    final actions = ref.read(privateProjectActionsProvider);
    return _ProjectScaffold(
      title: 'Private project',
      body: _ProjectBody(
        children: [
          Text(projectTitle(project), style: theme.textTheme.headlineSmall),
          if (!publicDemo && project.canManage && project.documentationEnabled)
            PrivateProjectCover(
              document: (accountId: widget.accountId, project: project.key),
            ),
          if (linked == true)
            const Text(
              'Linked to an assignment. Your working project stays private.',
            )
          else if (project.isStandaloneDraft)
            const Text('Private draft'),
          if (project.source case final source?)
            Text(
              'Private remake of “${source.title}” by ${source.creatorName} · Version ${source.version}',
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ProjectProgressSummary(project: project),
          if (project.description.isNotEmpty)
            Text(project.description, style: theme.textTheme.bodyLarge),
          if (failure != null)
            _MutationError(
              issue: failure,
              onRecover: stale ? widget.onReload : null,
              recoveryLabel: 'Reload project',
            ),
          if (project.canEdit)
            Wrap(
              spacing: AppSpacing.md,
              runSpacing: AppSpacing.sm,
              children: [
                FilledButton.icon(
                  onPressed: canChange
                      ? () => context.pushNamed(
                          AppRoute.privateProjectEdit.name,
                          pathParameters: {'projectId': project.key.id},
                        )
                      : null,
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit project'),
                ),
                if (project.isStandaloneDraft && linked == false)
                  OutlinedButton.icon(
                    onPressed: canChange ? _delete : null,
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: Text(_busy ? 'Working…' : 'Delete draft'),
                  ),
              ],
            ),
          Text('Materials', style: theme.textTheme.titleLarge),
          if (structure.materials.isEmpty) const Text('No materials yet.'),
          for (final material in structure.materials)
            Text('${material.quantity} ${material.unit} · ${material.name}'),
          Text('Tools', style: theme.textTheme.titleLarge),
          if (structure.tools.isEmpty) const Text('No tools yet.'),
          for (final tool in structure.tools) Text(tool.name),
          Text('Tutorial checklist', style: theme.textTheme.titleLarge),
          if (structure.steps.isEmpty)
            const Text('Add a required tutorial step to start the checklist.'),
          for (final (index, step) in structure.steps.indexed)
            CheckboxListTile(
              key: ValueKey(step.id),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(
                '${index + 1}. ${step.title}',
                style: TextStyle(color: theme.colorScheme.onSurface),
              ),
              subtitle: Text(
                '${step.isRequired ? 'Required' : 'Optional'}\n${step.instruction}',
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
              ),
              value: step.isChecked,
              onChanged: canChange && project.canEdit
                  ? (checked) => _runMutation(
                      () => actions.setStepChecked(
                        widget.accountId,
                        project,
                        step.id,
                        checked!,
                      ),
                    )
                  : null,
            ),
          if (project.canManage)
            FilledButton.tonal(
              onPressed: !canChange
                  ? null
                  : () => _runMutation(
                      () => project.progress == ProjectProgress.completed
                          ? actions.reopen(widget.accountId, project)
                          : actions.complete(widget.accountId, project),
                    ),
              child: Text(
                project.progress == ProjectProgress.completed
                    ? 'Reopen project'
                    : 'Complete project',
              ),
            ),
          if (_busy)
            const LinearProgressIndicator(
              semanticsLabel: 'Saving project change',
            ),
          if (project.canManage && !publicDemo)
            ProjectDocumentationSection(
              project: project,
              accountId: widget.accountId,
            ),
          if (!publicDemo && permission != null) ...[
            Text(
              'Sharing consent · Submission ${permission.version} · Project revision ${permission.projectRevision}',
            ),
            OutlinedButton(
              onPressed: _busy
                  ? null
                  : () => _runMutation(() async {
                      final yes = await confirmAssignment(
                        context,
                        'Withdraw consent?',
                        'This removes any active Community copy. Protected history stays saved.',
                        'Confirm withdrawal',
                      );
                      if (!yes || !mounted) return;
                      await ref
                          .read(educationRepositoryProvider)
                          .requireValue
                          .withdrawProjectConsent(project.key.id, permission);
                      if (mounted) {
                        ref.invalidate(projectLinkProvider(project.key.id));
                      }
                    }),
              child: const Text('Withdraw sharing consent'),
            ),
            if (permission.projectRevision != project.revision)
              const Text(
                'This revision differs from the approved version. Sharing is unavailable.',
              ),
          ],
          if (project.isStandalone &&
              !publicDemo &&
              (linked == false ||
                  permission?.projectRevision == project.revision))
            PublicationControls(
              key: ValueKey((
                widget.accountId,
                project.key.id,
                project.revision,
              )),
              project: project,
              reload: widget.onReload,
            ),
        ],
      ),
    );
  }
}

class PrivateProjectForm extends ConsumerStatefulWidget {
  const PrivateProjectForm({
    required this.accountId,
    this.project,
    this.onReload,
    super.key,
  });

  final String accountId;
  final ProjectRecord? project;
  final VoidCallback? onReload;

  @override
  ConsumerState<PrivateProjectForm> createState() => _PrivateProjectFormState();
}

class _PrivateProjectFormState extends ConsumerState<PrivateProjectForm> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.project?.title);
  late final _description = TextEditingController(
    text: widget.project?.description,
  );
  late ProjectStructure _structure =
      widget.project?.structure ?? ProjectStructure.empty;
  late final String _requestId = newProjectRequestId();
  bool _saving = false;
  bool _choosing = false;
  bool _removing = false;
  ProjectImage? _selection;
  ProjectDocumentation? _original;
  DocumentKey? _savedKey;
  double? _progress;
  String? _pickerMessage;
  String? _uploadError;
  DatabaseIssue? _failure;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _choose(ProjectDocumentation? current) async {
    if (_saving || _choosing) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _choosing = true;
      _pickerMessage = null;
    });
    try {
      final image = await ref.read(pickProjectImageProvider)();
      if (!mounted) return;
      setState(() {
        if (image == null) {
          _pickerMessage = 'Selection cancelled. Your draft is unchanged.';
        } else {
          _original = current;
          _selection = image;
          _removing = false;
        }
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _pickerMessage = error is ProjectMediaFailure
              ? documentationFailureMessage(error)
              : 'Could not open that image. Check gallery access or try another photo.';
        });
      }
    } finally {
      if (mounted) setState(() => _choosing = false);
    }
  }

  void _refreshSaved() {
    final key = _savedKey;
    if (key == null) return;
    final uid = widget.accountId;
    ref.invalidate(projectCoverProvider((accountId: uid, project: key)));
    ref.invalidate(privateProjectsProvider(uid));
    ref.invalidate(privateProjectProvider((uid: uid, id: key.id)));
  }

  Future<void> _save() async {
    if (_saving ||
        _choosing ||
        (_savedKey == null && !_formKey.currentState!.validate())) {
      return;
    }
    final draft = ProjectDraft(
      title: _title.text,
      description: _description.text,
      structure: _structure.isEmpty && widget.project?.structure == null
          ? null
          : _structure,
    );
    final project = widget.project;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _failure = null;
      _uploadError = null;
      _pickerMessage = null;
    });
    try {
      final actions = ref.read(privateProjectActionsProvider);
      final changeCover = _selection != null || _removing;
      if (_savedKey == null) {
        final DocumentKey key;
        if (project == null) {
          final id = await actions.create(widget.accountId, draft, _requestId);
          key = DocumentKey(DatabaseCollection.projects, id);
        } else {
          await actions.update(
            widget.accountId,
            project,
            draft,
            deferRefresh: changeCover,
          );
          key = project.key;
        }
        if (!mounted) return;
        if (changeCover) _savedKey = key;
      }
      var cleaned = true;
      if (_savedKey case final key?) {
        setState(() => _progress = 0);
        final repository = await ref.read(
          projectDocumentationRepositoryProvider(widget.accountId).future,
        );
        if (!mounted) return;
        cleaned = await repository.saveEditorCover(
          key: key,
          image: _selection,
          previous: _original,
          onProgress: (value) {
            if (mounted) setState(() => _progress = value);
          },
        );
        if (!mounted) return;
        _refreshSaved();
      }
      if (!mounted) return;
      _notice(
        context,
        !cleaned
            ? 'Saved. Image cleanup can be retried.'
            : project == null
            ? 'Private draft created.'
            : 'Private draft updated.',
      );
      if (project == null) {
        context.goNamed(AppRoute.projects.name);
      } else {
        AppRoute.privateProjectDetails.popOrGo(
          context,
          pathParameters: {'projectId': project.key.id},
        );
      }
    } on Object catch (error) {
      if (mounted) {
        setState(() {
          if (_savedKey == null) {
            _failure = _issue(error);
          } else {
            _uploadError =
                error is DatabaseFailure &&
                    [
                      DatabaseIssue.alreadyExists,
                      DatabaseIssue.conflict,
                      DatabaseIssue.notFound,
                    ].contains(error.issue)
                ? 'The cover changed. Open the saved project to check it.'
                : documentationFailureMessage(error);
          }
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
          _progress = null;
        });
      }
    }
  }

  Widget _coverEditor(bool enabled) {
    final project = widget.project;
    final key = project == null
        ? null
        : (accountId: widget.accountId, project: project.key);
    final repository = ref.watch(
      projectDocumentationRepositoryProvider(widget.accountId),
    );
    final cover = key != null && project?.documentationEnabled == true
        ? ref.watch(projectCoverProvider(key))
        : null;
    final saved = cover?.asData?.value;
    final ready = enabled && !_choosing && _savedKey == null;
    final busy = repository.isLoading || cover?.isLoading == true;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        Text(
          'Private cover image',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        if (_selection case final selected?)
          ProjectImagePreview(
            bytes: selected.bytes,
            label: 'Selected image preview',
          )
        else if (_removing)
          const Text('The saved cover will be removed when you save changes.')
        else if (saved != null)
          PrivateProjectCover(document: key!),
        if (busy)
          const LinearProgressIndicator(semanticsLabel: 'Checking cover')
        else if (repository.hasError || cover?.hasError == true)
          TextButton.icon(
            onPressed: !ready
                ? null
                : () {
                    ref.invalidate(
                      projectDocumentationRepositoryProvider(widget.accountId),
                    );
                  },
            icon: const Icon(Icons.refresh),
            label: const Text('Retry loading cover'),
          )
        else if (repository.asData?.value.supportsImages == true) ...[
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              OutlinedButton.icon(
                onPressed: ready ? () => _choose(saved) : null,
                icon: const Icon(Icons.photo_library_outlined),
                label: Text(
                  _choosing
                      ? 'Opening gallery…'
                      : _selection != null || saved != null
                      ? 'Replace image'
                      : 'Choose image',
                ),
              ),
              if (_selection != null || saved != null)
                TextButton(
                  onPressed: ready
                      ? () => setState(() {
                          _pickerMessage = null;
                          if (_selection != null) {
                            _selection = null;
                          } else {
                            _original = saved;
                            _removing = !_removing;
                          }
                        })
                      : null,
                  child: Text(
                    _selection != null
                        ? 'Remove selected image'
                        : _removing
                        ? 'Undo removal'
                        : 'Remove saved image',
                  ),
                ),
            ],
          ),
          if (_pickerMessage case final message?)
            Semantics(liveRegion: true, child: Text(message)),
          Text(
            'JPEG or PNG, up to 5 MB and 4096 pixels per side. Saving a photo keeps it private and requires managed project deletion.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ] else
          const Text('Photo storage is unavailable on this device.'),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final project = widget.project;
    final failure = _failure;
    final stale =
        failure == DatabaseIssue.conflict || failure == DatabaseIssue.notFound;
    final duplicate = failure == DatabaseIssue.alreadyExists;
    final enabled =
        !_saving && !_choosing && !stale && !duplicate && _savedKey == null;
    final theme = Theme.of(context);
    final basics = Card.outlined(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.lg,
          children: [
            Text('Project details', style: theme.textTheme.titleMedium),
            TextFormField(
              controller: _title,
              enabled: enabled,
              decoration: const InputDecoration(labelText: 'Project title'),
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.sentences,
              validator: ProjectDraft.validateTitle,
            ),
            TextFormField(
              controller: _description,
              enabled: enabled,
              decoration: const InputDecoration(
                labelText: 'Description (optional)',
              ),
              textCapitalization: TextCapitalization.sentences,
              minLines: 3,
              maxLines: 6,
              validator: ProjectDraft.validateDescription,
            ),
            if (!publicDemo) _coverEditor(enabled),
          ],
        ),
      ),
    );
    final structureEditor = ProjectStructureEditor(
      content: _structure,
      enabled: enabled,
      onChanged: (structure) => setState(() => _structure = structure),
    );
    return PopScope(
      canPop: !_saving && !_choosing,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && mounted && _uploadError != null) _refreshSaved();
      },
      child: _ProjectScaffold(
        title: project == null ? 'New private draft' : 'Edit private draft',
        body: PageGutter(
          maxWidth: AppSize.workspaceWidth,
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
            children: [
              Form(
                key: _formKey,
                child: LayoutBuilder(
                  builder: (context, constraints) =>
                      constraints.maxWidth >= AppBreakpoints.expanded
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: AppSpacing.xl,
                          children: [
                            Expanded(flex: 2, child: basics),
                            Expanded(flex: 3, child: structureEditor),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: AppSpacing.lg,
                          children: [basics, structureEditor],
                        ),
                ),
              ),
            ],
          ),
        ),
        footer: Material(
          color: theme.colorScheme.surface,
          child: SafeArea(
            top: false,
            child: PageGutter(
              maxWidth: AppSize.workspaceWidth,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.sm,
                  children: [
                    if (failure != null)
                      _MutationError(
                        issue: failure,
                        onRecover: duplicate
                            ? () => context.goNamed(AppRoute.projects.name)
                            : stale
                            ? widget.onReload
                            : null,
                        recoveryLabel: duplicate
                            ? 'Open My Projects'
                            : 'Reload and discard edits',
                      ),
                    if (_progress != null)
                      LinearProgressIndicator(
                        value: _progress,
                        semanticsLabel: 'Saving private image',
                      ),
                    if (_uploadError case final message?)
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          'Draft saved. Cover change unconfirmed. $message',
                        ),
                      ),
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: AppSpacing.sm,
                      children: [
                        if (_uploadError != null)
                          TextButton(
                            onPressed: () {
                              _refreshSaved();
                              context.goNamed(
                                AppRoute.privateProjectDetails.name,
                                pathParameters: {'projectId': _savedKey!.id},
                              );
                            },
                            child: const Text('Open saved project'),
                          ),
                        FilledButton(
                          onPressed: enabled || _uploadError != null
                              ? _save
                              : null,
                          child: Text(
                            _saving
                                ? _progress != null
                                      ? 'Saving image'
                                      : 'Saving draft'
                                : _uploadError != null
                                ? 'Retry image'
                                : project == null
                                ? 'Save private draft'
                                : 'Save changes',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProjectScaffold extends StatelessWidget {
  const _ProjectScaffold({
    required this.title,
    required this.body,
    this.footer,
  });

  final String title;
  final Widget body;
  final Widget? footer;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: BackButton(onPressed: () => AppRoute.projects.popOrGo(context)),
      title: Text(title),
    ),
    body: SafeArea(child: body),
    bottomNavigationBar: footer,
  );
}

class _ProjectBody extends StatelessWidget {
  const _ProjectBody({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.md,
      children: children,
    );
    return PageGutter(
      maxWidth: AppSize.formWidth,
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
        children: [content],
      ),
    );
  }
}

class _MutationError extends StatelessWidget {
  const _MutationError({
    required this.issue,
    required this.onRecover,
    required this.recoveryLabel,
  });

  final DatabaseIssue issue;
  final VoidCallback? onRecover;
  final String recoveryLabel;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Semantics(
        liveRegion: true,
        child: Text(
          projectFailureMessage(DatabaseFailure(issue)),
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      ),
      if (onRecover != null)
        TextButton(onPressed: onRecover, child: Text(recoveryLabel)),
    ],
  );
}

DatabaseIssue _issue(Object error) =>
    error is DatabaseFailure ? error.issue : DatabaseIssue.unexpected;

void _notice(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
