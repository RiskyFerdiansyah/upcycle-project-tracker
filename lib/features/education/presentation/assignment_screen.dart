import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/destinations.dart';
import '../../../layouts/page_gutter.dart';
import '../../../theme/app_tokens.dart';
import '../../../widgets/async_content.dart';
import '../application/education_providers.dart';
import '../domain/assignment.dart';
import '../domain/classroom.dart';
import 'assignment_form.dart';
import 'dashboard.dart';
import 'forms.dart';

part 'submission_panel.dart';
part 'assessment_panel.dart';

Future<bool> confirmAssignment(
  BuildContext context,
  String heading,
  String message,
  String confirm,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(heading),
        content: SingleChildScrollView(child: Text(message)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(confirm),
          ),
        ],
      ),
    ) ??
    false;

Widget assignmentState<T>(
  AsyncValue<T> result,
  VoidCallback retry,
  Widget Function(T) data,
) => result.when(
  skipLoadingOnRefresh: false,
  skipLoadingOnReload: false,
  loading: () => AsyncContent.loading(message: 'Loading assignment records'),
  error: (e, _) => AsyncContent.error(
    title: 'Record unavailable',
    message: educationError(e),
    onRetry: retry,
  ),
  data: data,
);

String assignmentInfo(AssignmentSummary s) =>
    '${s.type.name} · ${s.status.name}\nDue ${utcMinute(s.deadline)} UTC';

class AssignmentScreen extends ConsumerStatefulWidget {
  const AssignmentScreen({
    super.key,
    required this.room,
    required this.assignmentId,
  });
  final ClassKey room;
  final String? assignmentId;
  @override
  ConsumerState<AssignmentScreen> createState() => _AssignmentState();
}

class _AssignmentState extends ConsumerState<AssignmentScreen>
    with EducationAction<AssignmentScreen> {
  final cursors = <String?>[null];
  bool form = false;
  Assignment? editing;
  String? lastInput;
  String requestId = newRequestId();
  bool get teacher => widget.room.role == ClassRole.educator;
  AssignmentKey get key => (
    classId: widget.room.id,
    assignmentId: widget.assignmentId!,
    role: widget.room.role,
  );
  AppRoute get listRoute =>
      teacher ? AppRoute.teachingAssignments : AppRoute.learningAssignments;
  void open(String id) => context.pushNamed(
    (teacher ? AppRoute.teachingAssignment : AppRoute.learningAssignment).name,
    pathParameters: {'id': widget.room.id, 'aid': id},
  );
  void closeForm() => setState(() {
    form = false;
    editing = null;
    error = null;
    lastInput = null;
  });
  void refresh() {
    ref.invalidate(submissionsProvider);
    ref.invalidate(historyProvider);
    ref.invalidate(snapshotProvider);
    ref.invalidate(assignmentsProvider);
    ref.invalidate(assignmentProvider);
    ref.invalidate(candidatesProvider);
    setState(() => error = null);
  }

  void save(AssignmentBrief b) {
    final input = jsonEncode(b.toMap());
    if (lastInput != input) {
      requestId = newRequestId();
      lastInput = input;
    }
    perform(
      (repo) => repo.saveAssignment(widget.room.id, b, requestId, editing),
      (id) {
        closeForm();
        refresh();
        if (widget.assignmentId == null) open(id);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final aid = widget.assignmentId;
    final back = aid == null
        ? (teacher ? AppRoute.teachingClass : AppRoute.learningClass)
        : listRoute;
    final page = assignmentsProvider((
      id: widget.room.id,
      role: widget.room.role,
      after: cursors.last,
    ));
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(
          onPressed: () => form
              ? closeForm()
              : back.popOrGo(context, pathParameters: {'id': widget.room.id}),
        ),
        title: Text(teacher ? 'Teaching' : 'Learning'),
        actions: [
          if (!form)
            IconButton(
              tooltip: 'Refresh assignments',
              onPressed: busy ? null : refresh,
              icon: const Icon(Icons.refresh),
            ),
        ],
      ),
      body: SafeArea(
        child: PageGutter(
          maxWidth: form ? AppSize.formWidth : AppSize.listWidth,
          child: ListView(
            key: ValueKey((form, cursors.last)),
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
            children: [
              if (form)
                AssignmentForm(
                  initial: editing?.brief,
                  busy: busy,
                  save: save,
                  cancel: closeForm,
                )
              else if (aid == null)
                assignmentState(ref.watch(page), refresh, list)
              else
                assignmentState(
                  ref.watch(assignmentProvider(key)),
                  refresh,
                  details,
                ),
              feedback,
            ],
          ),
        ),
      ),
    );
  }

  Widget list(AssignmentPage page) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(page.name, style: Theme.of(context).textTheme.titleMedium),
      Text('Assignments', style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: AppSpacing.md),
      if (page.archived)
        const Text('Archived class · Read only')
      else if (teacher)
        FilledButton.icon(
          onPressed: () => setState(() => form = true),
          icon: const Icon(Icons.add),
          label: const Text('Create assignment'),
        ),
      if (page.rows.isEmpty)
        AsyncContent.empty(
          title: 'No assignments yet',
          message: teacher
              ? 'Drafts are private until you publish them.'
              : 'Published assignments will appear here.',
        ),
      for (final row in page.rows)
        Card(
          child: ListTile(
            title: Text(row.title),
            subtitle: Text(assignmentInfo(row)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => open(row.id),
          ),
        ),
      PageControls(
        previous: cursors.length > 1
            ? () => setState(() => cursors.removeLast())
            : null,
        next: page.next == null
            ? null
            : () => setState(() => cursors.add(page.next)),
      ),
    ],
  );
  Future<void> transition(Assignment a, bool publish) async {
    final yes = await confirmAssignment(
      context,
      publish ? 'Publish assignment?' : 'Close assignment?',
      publish
          ? 'Students in this class will see the brief. Published instructions and criteria are fixed.'
          : 'New links and submissions will stop. Members keep their history.',
      publish ? 'Confirm publish' : 'Confirm close',
    );
    if (!mounted || !yes) return;
    await perform(
      (repo) => publish ? repo.publishAssignment(a) : repo.closeAssignment(a),
      (_) => refresh(),
    );
  }

  Widget details(Assignment a) {
    final b = a.brief;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(a.className, style: Theme.of(context).textTheme.titleMedium),
        Text(b.title, style: Theme.of(context).textTheme.headlineSmall),
        Text(assignmentInfo(a.summary)),
        if (a.archived)
          const Text('Archived class · Read only')
        else if (!a.open && a.summary.status == AssignmentStatus.published)
          const Text('Deadline passed. Late submission is unavailable.'),
        for (final section in [
          ('Instructions', b.instructions),
          ('Objectives', b.objectives.join('\n')),
          ('Rubric criteria', b.rubric.join('\n')),
          ('Submission requirements', b.requirements),
        ]) ...[
          const SizedBox(height: AppSpacing.md),
          Text(section.$1, style: Theme.of(context).textTheme.titleMedium),
          Text(section.$2),
        ],
        const Divider(height: AppSpacing.xxl),
        if (teacher) ...[
          if (a.editable) ...[
            FilledButton(
              onPressed: busy ? null : () => transition(a, true),
              child: const Text('Publish assignment'),
            ),
            TextButton(
              onPressed: busy
                  ? null
                  : () => setState(() {
                      editing = a;
                      form = true;
                    }),
              child: const Text('Edit draft'),
            ),
          ] else if (!a.archived &&
              a.summary.status == AssignmentStatus.published)
            OutlinedButton(
              onPressed: busy ? null : () => transition(a, false),
              child: const Text('Close assignment'),
            ),
        ] else if (a.work case final p?) ...[
          Text('My project', style: Theme.of(context).textTheme.titleLarge),
          Text(
            '${p.title} · ${p.progress.replaceAll('_', ' ')} · Revision ${p.revision}',
          ),
          OutlinedButton(
            onPressed: () async {
              await context.pushNamed(
                AppRoute.privateProjectDetails.name,
                pathParameters: {'projectId': p.id},
              );
              if (mounted) refresh();
            },
            child: const Text('Open private project'),
          ),
        ] else if (a.open)
          _ProjectPicker(a, refresh)
        else
          const Text('No project linked.'),
        if (a.summary.status != AssignmentStatus.draft &&
            (teacher || a.work != null))
          _SubmissionPanel(a, refresh),
      ],
    );
  }
}

class _ProjectPicker extends ConsumerStatefulWidget {
  const _ProjectPicker(this.item, this.reload);
  final Assignment item;
  final VoidCallback reload;
  @override
  ConsumerState<_ProjectPicker> createState() => _PickerState();
}

class _PickerState extends ConsumerState<_ProjectPicker>
    with EducationAction<_ProjectPicker> {
  final cursors = <String?>[null];
  Future<void> link(ProjectChoice project) async {
    final yes = await confirmAssignment(
      context,
      'Link this project?',
      '${project.title} will be reserved for this assignment. You can edit it privately. You cannot delete or relink it. Educators see only confirmed submissions. Sharing requires approval and your consent.',
      'Confirm link',
    );
    if (!mounted || !yes) return;
    await perform(
      (repo) => repo.linkProject(widget.item, project),
      (_) => widget.reload(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = candidatesProvider((
      key: widget.item.key,
      after: cursors.last,
    ));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Link a private project',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const Text(
          'Not started. Choose a matching original or remake that has never been published.',
        ),
        assignmentState(
          ref.watch(query),
          () => ref.invalidate(query),
          (page) => Column(
            children: [
              if (page.rows.isEmpty)
                const Text('No eligible projects on this page.'),
              for (final p in page.rows)
                Card(
                  child: ListTile(
                    title: Text(p.title),
                    subtitle: Text('${p.origin} · Revision ${p.revision}'),
                    trailing: const Icon(Icons.link),
                    onTap: busy ? null : () => link(p),
                  ),
                ),
              PageControls(
                previous: cursors.length > 1
                    ? () => setState(() => cursors.removeLast())
                    : null,
                next: page.next == null
                    ? null
                    : () => setState(() => cursors.add(page.next)),
              ),
            ],
          ),
        ),
        feedback,
        TextButton(
          onPressed: () => context.pushNamed(
            widget.item.summary.type == AssignmentType.remake
                ? AppRoute.explore.name
                : AppRoute.createProject.name,
          ),
          child: Text(
            widget.item.summary.type == AssignmentType.remake
                ? 'Find a project to remake'
                : 'Create a private project',
          ),
        ),
      ],
    );
  }
}
