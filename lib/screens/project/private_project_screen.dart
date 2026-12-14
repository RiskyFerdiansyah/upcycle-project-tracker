import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/destinations.dart';
import '../../core/database/database_types.dart';
import '../../features/projects/application/private_project_providers.dart';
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
          if (project.isStandaloneDraft) const Text('Private draft'),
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
                if (project.isStandaloneDraft)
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
          if (project.isStandalone)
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
          if (project.isStandalone)
            ProjectDocumentationSection(
              project: project,
              accountId: widget.accountId,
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
  DatabaseIssue? _failure;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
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
    });
    try {
      final actions = ref.read(privateProjectActionsProvider);
      if (project == null) {
        await actions.create(widget.accountId, draft, _requestId);
      } else {
        await actions.update(widget.accountId, project, draft);
      }
      if (!mounted) return;
      _notice(
        context,
        project == null ? 'Private draft created.' : 'Private draft updated.',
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
      if (mounted) setState(() => _failure = _issue(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final project = widget.project;
    final failure = _failure;
    final stale =
        failure == DatabaseIssue.conflict || failure == DatabaseIssue.notFound;
    final duplicate = failure == DatabaseIssue.alreadyExists;
    final enabled = !_saving && !stale && !duplicate;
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
          ],
        ),
      ),
    );
    final structureEditor = ProjectStructureEditor(
      content: _structure,
      enabled: enabled,
      onChanged: (structure) => setState(() => _structure = structure),
    );
    return _ProjectScaffold(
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
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton(
                      onPressed: enabled ? _save : null,
                      child: Text(
                        _saving
                            ? 'Saving draft'
                            : project == null
                            ? 'Save private draft'
                            : 'Save changes',
                      ),
                    ),
                  ),
                ],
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
