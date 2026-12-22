import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/destinations.dart';
import '../../../layouts/page_gutter.dart';
import '../../../theme/app_tokens.dart';
import '../../../widgets/async_content.dart';
import '../application/education_providers.dart';
import '../data/sheet_file.dart'
    if (dart.library.js_interop) '../data/sheet_file_web.dart';
import '../domain/learning.dart';
import '../domain/classroom.dart';
import 'assignment_screen.dart';
import 'assignment_form.dart';
import 'dashboard.dart';
import 'forms.dart';
part 'quiz_panel.dart';

class ActivityScreen extends ConsumerWidget {
  const ActivityScreen(this.room, this.kind, {super.key});
  final LearningScope room;
  final ActivityKind kind;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = classDetailProvider(room);
    final access = ref.watch(educationAccessProvider);
    final teacher = room.role == ClassRole.educator;
    return Scaffold(
      appBar: AppBar(
        leading: BackButton(
          onPressed: () =>
              (teacher ? AppRoute.teachingClass : AppRoute.learningClass)
                  .popOrGo(context, pathParameters: {'id': room.id}),
        ),
        title: Text(kind.label),
        actions: [
          IconButton(
            tooltip: 'Refresh activities',
            icon: const Icon(Icons.refresh),
            onPressed: () {
              ref.invalidate(provider);
              ref.invalidate(activityListProvider);
              ref.invalidate(rosterProvider);
              ref.invalidate(topicProvider);
              ref.invalidate(quizProvider);
              ref.invalidate(personalProgressProvider);
            },
          ),
        ],
      ),
      body: SafeArea(
        child: PageGutter(
          maxWidth: AppSize.listWidth,
          child: assignmentState(
            ref.watch(provider),
            () => ref.invalidate(provider),
            (c) => _Activities(
              room,
              kind,
              c,
              key: ValueKey((room, kind, access.asData?.value)),
            ),
          ),
        ),
      ),
    );
  }
}

class _Activities extends ConsumerStatefulWidget {
  const _Activities(this.room, this.kind, this.info, {super.key});
  final LearningScope room;
  final ActivityKind kind;
  final Classroom info;
  @override
  ConsumerState<_Activities> createState() => _ActivitiesState();
}

class _ActivitiesState extends ConsumerState<_Activities>
    with EducationAction<_Activities> {
  final pages = <String?>[null], subpages = <String?>[null];
  final title = TextEditingController(),
      description = TextEditingController(),
      body = TextEditingController();
  LearningScope get room => widget.room;
  ActivityKind get kind => widget.kind;
  bool get teacher => room.role == ClassRole.educator;
  bool get active => !widget.info.archived;
  ActivityQuery get query => (room: room, kind: kind, after: pages.last);
  ActivityDetail get detail =>
      (room: room, id: selected!.key.id, after: subpages.last);
  LearningItem? selected;
  bool composing = false, downloaded = false;
  String? content;
  String requestId = newRequestId();
  String? payload;
  String requestFor(String input) {
    if (payload != input) {
      payload = input;
      requestId = newRequestId();
    }
    return requestId;
  }

  @override
  void dispose() {
    title.dispose();
    description.dispose();
    body.dispose();
    super.dispose();
  }

  void reset() {
    setState(() {
      selected = null;
      composing = false;
      downloaded = false;
      error = null;
      content = null;
      subpages.removeRange(1, subpages.length);
      title.clear();
      description.clear();
      body.clear();
      payload = null;
    });
    ref.invalidate(activityListProvider(query));
  }

  Widget action(String label, VoidCallback onTap, {bool primary = false}) =>
      primary
      ? FilledButton(onPressed: busy ? null : onTap, child: Text(label))
      : OutlinedButton(onPressed: busy ? null : onTap, child: Text(label));
  Future<void> change(
    String label,
    ItemKey key,
    ActivityChange op, {
    String? replyId,
  }) async {
    if (!await confirmAssignment(
          context,
          '$label?',
          'This changes access for the whole class. Protected history will be retained.',
          'Confirm change',
        ) ||
        !mounted) {
      return;
    }
    await perform(
      (repo) => repo.changeActivity(room, key, op, replyId: replyId),
      (_) {
        if (replyId == null) {
          reset();
        } else {
          ref.invalidate(topicProvider(detail));
        }
      },
    );
  }

  Widget field(
    String label,
    TextEditingController ctrl,
    int limit, {
    bool multiline = false,
  }) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.md),
    child: TextField(
      controller: ctrl,
      enabled: !busy,
      minLines: multiline ? 3 : 1,
      maxLines: multiline ? 7 : 1,
      maxLength: limit,
      decoration: InputDecoration(labelText: label),
    ),
  );
  void save({Topic? reply}) {
    final t = title.text.trim(),
        d = description.text.trim(),
        b = body.text.trim();
    if ((reply == null && t.isEmpty) ||
        (kind != ActivityKind.attendance && b.isEmpty) ||
        (kind == ActivityKind.resources &&
            (d.isEmpty || utf8.encode(b).length > 65536))) {
      setState(
        () => error = 'Fill in all fields. Text files are limited to 64 KiB.',
      );
      return;
    }
    final id = requestFor(jsonEncode([t, d, b, reply?.key.id]));
    perform<void>(
      (repo) => switch (kind) {
        ActivityKind.resources => repo.saveSheet(
          room,
          (title: t, description: d, content: b),
          id,
          selected?.key,
        ),
        ActivityKind.attendance => repo.openSession(room, t, id),
        ActivityKind.discussion => repo.postMessage(room, t, b, id, reply?.key),
        _ => throw StateError('Unexpected editor'),
      },
      (_) {
        if (reply == null) {
          reset();
        } else {
          body.clear();
          payload = null;
          subpages.removeRange(1, subpages.length);
          ref.invalidate(topicProvider(detail));
        }
      },
    );
  }

  Widget editor() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      field('Title', title, 120),
      if (kind == ActivityKind.resources) ...[
        field('Description', description, 600),
        if (supportsFiles)
          action('Upload text file', () async {
            try {
              final text = await pickSheet();
              if (mounted && text != null) body.text = text;
            } catch (_) {
              if (mounted) {
                setState(
                  () => error = 'Choose a UTF-8 .txt file up to 64 KiB.',
                );
              }
            }
          }),
        field('Lesson text', body, 65536, multiline: true),
        const Text(
          'Plain text · Up to 64 KiB. Publishing shares this file with class members.',
        ),
      ] else if (kind == ActivityKind.discussion)
        field('Message', body, 2400, multiline: true)
      else
        const Text(
          'The session starts now. Close it to lock the attendance records.',
        ),
      const SizedBox(height: AppSpacing.md),
      action(
        switch (kind) {
          ActivityKind.resources =>
            selected == null ? 'Publish resource' : 'Save changes',
          ActivityKind.attendance => 'Start session',
          ActivityKind.discussion => 'Post discussion',
          _ => throw StateError('Unexpected editor'),
        },
        () => save(),
        primary: true,
      ),
    ],
  );
  Widget pager(String? next, List<String?> cursors) => PageControls(
    previous: busy || cursors.length == 1
        ? null
        : () => setState(() => cursors.removeLast()),
    next: busy || next == null ? null : () => setState(() => cursors.add(next)),
  );
  Widget card(List<Widget> children) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.sm,
        children: children,
      ),
    ),
  );
  Widget item(LearningItem row) {
    final k = row.key;
    final status = row.status;
    void open() => setState(() => selected = row);
    void read({bool edit = false, bool transfer = false}) => perform(
      (repo) => repo.resourceText(
        room,
        k,
        transfer: transfer
            ? requestFor('download ${k.id} ${k.revision}')
            : null,
      ),
      (text) {
        setState(() {
          selected = row;
          content = text;
          downloaded = transfer;
          composing = edit;
          if (edit) {
            title.text = row.title;
            description.text = row.description!;
            body.text = text;
          }
        });
      },
    );
    return card([
      Text(row.title, style: Theme.of(context).textTheme.titleMedium),
      if (kind == ActivityKind.resources) ...[
        Text(row.description!),
        Text('Text file · ${row.bytes} bytes · Revision ${k.revision}'),
        Wrap(
          spacing: 8,
          children: [
            action('Preview', () => read()),
            if (!teacher && active)
              action('Download', () => read(transfer: true), primary: true),
            if (teacher && active) ...[
              action('Edit resource', () => read(edit: true)),
              action(
                'Remove resource',
                () =>
                    change('Remove resource', k, ActivityChange.removeResource),
              ),
            ],
          ],
        ),
      ] else if (kind == ActivityKind.attendance) ...[
        Text('$status · ${utcMinute(row.opened!)} UTC'),
        if (row.closed != null) Text('Closed ${utcMinute(row.closed!)} UTC'),
        if (!teacher)
          Text('My attendance · ${row.mark?.status ?? "Not marked"}')
        else
          Wrap(
            spacing: 8,
            children: [
              action('View roster', open),
              if (active && status == 'open')
                action(
                  'Close session',
                  () => change(
                    'Close session',
                    k,
                    ActivityChange.closeAttendance,
                  ),
                ),
            ],
          ),
      ] else if (status != 'hidden') ...[
        Text('${row.author} · $status'),
        action('Open discussion', open),
      ],
    ]);
  }

  Widget roster() {
    final provider = rosterProvider(detail);
    return assignmentState(
      ref.watch(provider),
      () => ref.invalidate(provider),
      (page) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(selected!.title, style: Theme.of(context).textTheme.titleLarge),
          if (page.rows.isEmpty) const Text('No students on this page.'),
          for (final r in page.rows)
            card([
              Text('${r.name} · ${r.mark.status ?? "Not marked"}'),
              if (active && selected!.status == 'open')
                Wrap(
                  spacing: 8,
                  children: [
                    for (final m in ['present', 'absent', 'excused'])
                      if (m != r.mark.status)
                        action(
                          'Mark $m',
                          () => perform(
                            (repo) =>
                                repo.recordMark(room, selected!.key, r, m),
                            (_) => ref.invalidate(provider),
                          ),
                        ),
                  ],
                ),
            ]),
          pager(page.next, subpages),
        ],
      ),
    );
  }

  Widget thread() {
    final provider = topicProvider(detail);
    return assignmentState(
      ref.watch(provider),
      () => ref.invalidate(provider),
      (topic) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(topic.title, style: Theme.of(context).textTheme.titleLarge),
          Text('${topic.name} · ${topic.status}'),
          SelectableText(topic.body),
          if (active)
            Wrap(
              spacing: 8,
              children: [
                if (teacher && topic.status == 'open')
                  action(
                    'Lock discussion',
                    () => change(
                      'Lock discussion',
                      topic.key,
                      ActivityChange.lockThread,
                    ),
                  ),
                if (teacher || topic.mine)
                  action(
                    'Remove discussion',
                    () => change(
                      'Remove discussion',
                      topic.key,
                      ActivityChange.hideThread,
                    ),
                  ),
              ],
            ),
          const Divider(),
          if (topic.replies.rows.isEmpty) const Text('No replies yet.'),
          for (final r in topic.replies.rows)
            card([
              if (r.name != null)
                Text(r.name!, style: Theme.of(context).textTheme.titleMedium),
              Text(r.body),
              if (active && r.name != null && (teacher || r.mine))
                action(
                  'Remove reply',
                  () => change(
                    'Remove reply',
                    topic.key,
                    ActivityChange.hideReply,
                    replyId: r.id,
                  ),
                ),
            ]),
          pager(topic.replies.next, subpages),
          if (active && topic.status == 'open') ...[
            field('Reply', body, 2400, multiline: true),
            action('Post reply', () => save(reply: topic), primary: true),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (kind == ActivityKind.quizzes) return _QuizPanel(room, widget.info);
    if (kind == ActivityKind.progress) {
      final progress = personalProgressProvider(room);
      return assignmentState(
        ref.watch(progress),
        () => ref.invalidate(progress),
        (p) => ListView(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          children: [
            Text(
              widget.info.fields.name,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(
              p.since == null
                  ? 'Class coverage unavailable'
                  : 'Synthetic records since ${utcMinute(p.since!)} UTC',
            ),
            const Text(
              'Counts show recorded actions only. Views and downloads require a confirmed transfer or screen opening.',
            ),
            if (p.counts[LearningSignal.attempt] case final int attempts)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Text(
                    attempts == 0
                        ? 'No quiz attempts recorded'
                        : 'Quizzes completed · ${p.counts[LearningSignal.completion]} of $attempts',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
              ),
            for (final signal in LearningSignal.values)
              ListTile(
                title: Text(signal.label),
                subtitle: switch (signal) {
                  LearningSignal.login => const Text('Across the account'),
                  LearningSignal.attendance => const Text(
                    'Includes absent and excused marks',
                  ),
                  _ => null,
                },
                trailing: Text(p.counts[signal]?.toString() ?? 'Unavailable'),
              ),
            const Divider(),
            const Text(
              'Zero means no recorded events in this class. Unknown, incomplete or unsupported coverage is unavailable. Project milestones and remakes are outside this event set.',
            ),
          ],
        ),
      );
    }
    final provider = activityListProvider(query);
    return ListView(
      key: ValueKey((selected?.key, composing, pages.last, subpages.last)),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      children: [
        Text(
          widget.info.fields.name,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        if (!active) const Text('Archived class · Read only'),
        const SizedBox(height: AppSpacing.md),
        if (composing || selected != null)
          action(composing ? 'Cancel' : 'Back to list', reset),
        if (composing)
          editor()
        else if (selected != null) ...[
          if (kind == ActivityKind.resources) ...[
            Text(
              selected!.title,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(
              downloaded
                  ? 'Download complete · Text received in the app'
                  : 'Resource preview',
            ),
            if (downloaded && supportsFiles)
              action('Save text file', () => saveFile(content!)),
            SelectableText(content!),
          ] else if (kind == ActivityKind.attendance)
            roster()
          else
            thread(),
        ] else ...[
          if (active && (teacher || kind == ActivityKind.discussion))
            action(
              switch (kind) {
                ActivityKind.resources => 'New resource',
                ActivityKind.attendance => 'New session',
                ActivityKind.discussion => 'New discussion',
                _ => throw StateError('Unexpected editor'),
              },
              () => setState(() => composing = true),
              primary: true,
            ),
          assignmentState(
            ref.watch(provider),
            () => ref.invalidate(provider),
            (page) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (page.rows.isEmpty)
                  AsyncContent.empty(
                    title: 'Nothing on this page',
                    message: 'Check again later or refresh this class.',
                  ),
                for (final row in page.rows) item(row),
                pager(page.next, pages),
              ],
            ),
          ),
        ],
        feedback,
      ],
    );
  }
}
