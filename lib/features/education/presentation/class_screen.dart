import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/destinations.dart';
import '../../../layouts/page_gutter.dart';
import '../../../theme/app_tokens.dart';
import '../../../widgets/async_content.dart';
import '../application/education_providers.dart';
import '../domain/classroom.dart';
import '../domain/learning.dart';
import 'dashboard.dart';
import 'forms.dart';

String _time(BuildContext context, DateTime date) {
  final local = MaterialLocalizations.of(context);
  return '${local.formatMediumDate(date)} at ${local.formatTimeOfDay(TimeOfDay.fromDateTime(date))}';
}

class ClassScreen extends ConsumerStatefulWidget {
  const ClassScreen(this.query, {super.key, this.viewId});
  final String? viewId;
  final ClassKey query;
  @override
  ConsumerState<ClassScreen> createState() => _ClassState();
}

class _ClassState extends ConsumerState<ClassScreen>
    with EducationAction<ClassScreen> {
  Panel panel = Panel.roster;
  bool observed = false;

  void afterRender(Classroom room) {
    final id = widget.viewId;
    if (observed ||
        id == null ||
        room.role != ClassRole.student ||
        room.archived) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted ||
          observed ||
          ModalRoute.of(context)?.isCurrent != true ||
          ref.read(classDetailProvider(widget.query)).asData?.value != room) {
        return;
      }
      observed = true;
      try {
        await ref
            .read(educationRepositoryProvider)
            .requireValue
            .confirmView(room, id);
      } on Object {
        // Never infer a successful observation from a failed acknowledgement.
      }
    });
  }

  final pages = <String?>[null];
  Classroom? editing;
  IssuedToken? issued;
  final days = TextEditingController(text: '7');
  final uses = TextEditingController(text: '30');
  final recipient = TextEditingController();
  AppRoute get home => widget.query.role == ClassRole.educator
      ? AppRoute.teaching
      : AppRoute.learning;

  @override
  void dispose() {
    days.dispose();
    uses.dispose();
    recipient.dispose();
    super.dispose();
  }

  void changePanel(Panel target) => setState(() {
    panel = target;
    issued = null;
    error = null;
    pages.removeRange(1, pages.length);
    recipient.clear();
  });

  Future<void> confirm(
    String action,
    String message,
    Future<void> Function(EducationRepository) request, {
    bool leave = false,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('$action?'),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text('Confirm ${action.toLowerCase()}'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    issued = null;
    await perform(request, (_) {
      if (leave) {
        context.goNamed(home.name);
      } else {
        changePanel(panel);
      }
    });
  }

  void issue() {
    final single = panel == Panel.invitation;
    final duration = int.tryParse(days.text) ?? 0,
        cap = int.tryParse(uses.text) ?? 0;
    final address = recipient.text.trim();
    if (single
        ? !RegExp(r'^[a-f0-9]{16}$').hasMatch(address)
        : duration < 1 || duration > 90 || cap < 2 || cap > 200) {
      setState(
        () => error = single
            ? 'Check the 16-character learner reference.'
            : 'Use 1–90 days and 2–200 students.',
      );
      return;
    }
    final id = widget.query.id, requestId = newRequestId();
    perform(
      (repo) => single
          ? repo.invite(id, address, requestId)
          : repo.issueCode(id, duration, cap, requestId),
      (result) => setState(() {
        issued = result;
        recipient.clear();
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = classDetailProvider(widget.query);
    final detail = ref.watch(provider);
    final room = detail.isLoading ? null : detail.asData?.value;
    if (room != null) afterRender(room);
    final editor = editing;
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(
          onPressed: () => editor != null
              ? setState(() => editing = null)
              : home.popOrGo(context),
        ),
        title: Text(
          editor != null
              ? 'Edit class'
              : widget.query.role == ClassRole.educator
              ? 'Teaching'
              : 'Learning',
        ),
        actions: [
          if (editor == null && room != null && room.manages)
            IconButton(
              tooltip: 'Class analytics',
              icon: const Icon(Icons.insights_outlined),
              onPressed: busy
                  ? null
                  : () => context.pushNamed(
                      AppRoute.teachingAnalytics.name,
                      pathParameters: {'id': room.id},
                    ),
            ),
          if (editor == null)
            IconButton(
              tooltip: 'Refresh class',
              onPressed: busy
                  ? null
                  : () {
                      setState(() {
                        issued = null;
                        error = null;
                      });
                      ref.invalidate(provider);
                      ref.invalidate(managementProvider);
                    },
              icon: const Icon(Icons.refresh),
            ),
        ],
      ),
      body: SafeArea(
        child: PageGutter(
          maxWidth: editor == null ? AppSize.listWidth : AppSize.formWidth,
          child: ListView(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
            children: [
              if (detail.isLoading)
                AsyncContent.loading(message: 'Checking class membership')
              else if (room == null)
                AsyncContent.error(
                  title: 'Class unavailable',
                  message: educationError(detail.error!),
                  onRetry: () => ref.invalidate(provider),
                )
              else if (editor != null && room.manages)
                ClassForm(
                  room: editor,
                  onSaved: (_) => setState(() => editing = null),
                  onCancel: () => setState(() => editing = null),
                )
              else ...[
                ClipRRect(
                  borderRadius: AppRadius.card,
                  child: Image.asset(
                    'assets/images/demo/${room.fields.coverPath}-cover.jpg',
                    height: 128,
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  room.fields.name,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                Text(
                  '${room.fields.institution} · ${room.fields.academicPeriod}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(room.fields.description),
                const SizedBox(height: AppSpacing.sm),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.tonalIcon(
                    icon: const Icon(Icons.assignment_outlined),
                    onPressed: busy
                        ? null
                        : () => context.pushNamed(
                            (room.role == ClassRole.student
                                    ? AppRoute.learningAssignments
                                    : AppRoute.teachingAssignments)
                                .name,
                            pathParameters: {'id': room.id},
                          ),
                    label: const Text('Assignments'),
                  ),
                ),
                Wrap(
                  spacing: AppSpacing.sm,
                  children: [
                    for (final kind in ActivityKind.values)
                      if (kind != ActivityKind.progress ||
                          room.role == ClassRole.student)
                        OutlinedButton(
                          onPressed: busy
                              ? null
                              : () => context.pushNamed(
                                  (room.role == ClassRole.student
                                          ? AppRoute.learningActivity
                                          : AppRoute.teachingActivity)
                                      .name,
                                  pathParameters: {
                                    'id': room.id,
                                    'section': kind.name,
                                  },
                                ),
                          child: Text(kind.label),
                        ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                if (room.archived)
                  const Text('Archived class · Read only')
                else if (room.role == ClassRole.student)
                  const Text('You are enrolled as a student.'),
                if (room.manages)
                  Wrap(
                    spacing: AppSpacing.sm,
                    children: [
                      OutlinedButton(
                        onPressed: busy
                            ? null
                            : () => setState(() {
                                editing = room;
                                issued = null;
                              }),
                        child: const Text('Edit class'),
                      ),
                      TextButton(
                        onPressed: busy
                            ? null
                            : () => confirm(
                                'Archive class',
                                'Enrollment and changes will stop. Current members keep read-only access.',
                                (repo) => repo.archive(room),
                              ),
                        child: const Text('Archive class'),
                      ),
                      if (room.canDelete)
                        TextButton(
                          onPressed: busy
                              ? null
                              : () => confirm(
                                  'Delete class',
                                  'This unused class will be permanently deleted.',
                                  (repo) => repo.delete(room),
                                  leave: true,
                                ),
                          child: const Text('Delete class'),
                        ),
                    ],
                  ),
                if (room.role == ClassRole.educator) ...[
                  const Divider(height: AppSpacing.xxl),
                  Text(
                    '${room.studentCount} enrolled',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Wrap(
                    spacing: AppSpacing.sm,
                    children: [
                      for (final p in Panel.values)
                        ChoiceChip(
                          label: Text(switch (p) {
                            Panel.roster => 'Students',
                            Panel.code => 'Class codes',
                            Panel.invitation => 'Invitations',
                          }),
                          selected: p == panel,
                          onSelected: busy ? null : (_) => changePanel(p),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (room.manages && panel != Panel.roster) _issueForm(),
                  feedback,
                  const SizedBox(height: AppSpacing.sm),
                  _records(room),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _issueForm() {
    final secret = issued;
    final single = panel == Panel.invitation;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              single ? 'Individual Invitation' : 'Class Join Code',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            if (secret != null) ...[
              const Text('Shown once. Share privately, then dismiss.'),
              SelectionArea(
                child: Text(
                  secret.token,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              Text('Expires ${_time(context, secret.expiresAt)}'),
              TextButton(
                onPressed: () => setState(() => issued = null),
                child: const Text('Dismiss credential'),
              ),
            ] else ...[
              if (single) ...[
                const Text(
                  'One use within seven days. Ask the learner for the reference on Education access.',
                ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: recipient,
                  enabled: !busy,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: const InputDecoration(
                    labelText: 'Learner reference',
                  ),
                ),
              ] else ...[
                TextField(
                  controller: days,
                  enabled: !busy,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Expires in days (1–90)',
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: uses,
                  enabled: !busy,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Use limit (2–200)',
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              FilledButton(
                onPressed: busy ? null : issue,
                child: Text(single ? 'Create invitation' : 'Generate code'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _records(Classroom room) {
    final provider = managementProvider((
      id: room.id,
      panel: panel,
      after: pages.last,
    ));
    final roster = panel == Panel.roster;
    return ref
        .watch(provider)
        .when(
          skipLoadingOnRefresh: false,
          skipLoadingOnReload: false,
          loading: () => AsyncContent.loading(message: 'Checking records'),
          error: (e, _) => AsyncContent.error(
            message: educationError(e),
            onRetry: () => ref.invalidate(provider),
          ),
          data: (page) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (page.rows.isEmpty)
                Text(
                  roster
                      ? 'No students on this page.'
                      : 'No credentials on this page.',
                ),
              for (final row in page.rows)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          row.name ?? 'Class Join Code',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          roster
                              ? 'Joined ${_time(context, row.date)}'
                              : '${row.status} · ${row.uses} of ${row.maxUses} uses\nCreated ${_time(context, row.date)}\nExpires ${_time(context, row.expiresAt!)}',
                        ),
                        if (room.manages && row.status == 'active')
                          TextButton(
                            onPressed: busy
                                ? null
                                : () => roster
                                      ? confirm(
                                          'Remove student',
                                          'This student will lose access and cannot rejoin with a code.',
                                          (repo) =>
                                              repo.remove(room.id, row.id),
                                        )
                                      : confirm(
                                          'Revoke access link',
                                          'This credential will stop working. Existing members keep their access.',
                                          (repo) => repo.revoke(
                                            room.id,
                                            panel,
                                            row.id,
                                          ),
                                        ),
                            child: Text(roster ? 'Remove student' : 'Revoke'),
                          ),
                      ],
                    ),
                  ),
                ),
              PageControls(
                previous: pages.length > 1
                    ? () => setState(() => pages.removeLast())
                    : null,
                next: page.next == null
                    ? null
                    : () => setState(() => pages.add(page.next)),
              ),
            ],
          ),
        );
  }
}
