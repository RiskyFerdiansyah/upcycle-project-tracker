import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/destinations.dart';
import '../../../core/database/database_types.dart';
import '../../../theme/app_tokens.dart';
import '../../auth/application/session_controller.dart';
import '../application/education_providers.dart';
import '../domain/classroom.dart';

String educationError(Object error) {
  if (error is DatabaseFailure) {
    if (error.reason == 'assignment-closed') {
      return 'This assignment is closed or the deadline has passed. Refresh to check its status.';
    }
    if (error.reason == 'submission-unavailable') {
      return 'Check the project and revision status. Refresh before trying again.';
    }
    if (error.reason == 'join-limit') {
      return 'Too many attempts. Try again in a minute.';
    }
    if (error.reason == 'invalid-enrollment') {
      return 'Invalid, expired or unavailable. Check the details with your class.';
    }
    switch (error.issue) {
      case DatabaseIssue.invalidArgument:
        return 'Check all fields and try again.';
      case DatabaseIssue.alreadyExists:
        return 'You already belong to this class.';
      case DatabaseIssue.conflict:
        return 'This request has changed or was already processed. Refresh the class.';
      case DatabaseIssue.permissionDenied:
      case DatabaseIssue.accountChanged:
      case DatabaseIssue.failedPrecondition:
        return 'This class or action is unavailable to your account.';
      default:
        break;
    }
  }
  return 'Could not confirm your request. Check your connection and refresh.';
}

mixin EducationAction<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  bool busy = false;
  String? error;
  Future<void> perform<R>(
    Future<R> Function(EducationRepository) request,
    void Function(R) success,
  ) async {
    if (busy) return;
    final uid = ref.read(activeSessionProvider)?.accountId;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await request(
        ref.read(educationRepositoryProvider).requireValue,
      );
      if (mounted &&
          uid != null &&
          uid == ref.read(activeSessionProvider)?.accountId) {
        success(result);
      }
    } catch (e) {
      if (mounted) setState(() => error = educationError(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget get feedback => Semantics(
    liveRegion: true,
    child: busy
        ? const LinearProgressIndicator()
        : error == null
        ? const SizedBox.shrink()
        : Text(error!, style: const TextStyle(color: AppColors.error)),
  );
}

class JoinClass extends ConsumerStatefulWidget {
  const JoinClass(this.recipient, {super.key});
  final String recipient;
  @override
  ConsumerState<JoinClass> createState() => _JoinState();
}

class _JoinState extends ConsumerState<JoinClass>
    with EducationAction<JoinClass> {
  final input = TextEditingController();
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  void submit() {
    final token = input.text.trim();
    if (token.isEmpty) {
      setState(() => error = 'Enter a code or invitation.');
      return;
    }
    input.clear();
    perform((repo) => repo.redeem(token), (id) {
      setState(() => joined = true);
    });
  }

  bool joined = false;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Text(
        'Use a Class Join Code or an Individual Invitation from your educator.',
      ),
      const SizedBox(height: AppSpacing.md),
      if (joined) ...[
        const Text('Enrollment confirmed.'),
        FilledButton(
          onPressed:
              (ref
                          .watch(educationAccessProvider)
                          .asData
                          ?.value
                          ?.learningCount ??
                      0) >
                  0
              ? () => context.goNamed(AppRoute.learning.name)
              : null,
          child: const Text('Open Learning'),
        ),
      ] else ...[
        TextField(
          controller: input,
          obscureText: true,
          enableSuggestions: false,
          autocorrect: false,
          maxLength: 80,
          enabled: !busy,
          decoration: const InputDecoration(
            labelText: 'Code or invitation',
            counterText: '',
          ),
          onSubmitted: (_) => submit(),
        ),
        feedback,
        const SizedBox(height: AppSpacing.sm),
        FilledButton(
          onPressed: busy ? null : submit,
          child: const Text('Join class'),
        ),
      ],
      const SizedBox(height: AppSpacing.md),
      const Text(
        'For an individual invitation, share this reference privately with your educator.',
      ),
      SelectionArea(
        child: Text(
          widget.recipient,
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
    ],
  );
}

class ClassForm extends ConsumerStatefulWidget {
  const ClassForm({
    required this.onSaved,
    required this.onCancel,
    this.room,
    super.key,
  });
  final Classroom? room;
  final ValueChanged<String> onSaved;
  final VoidCallback onCancel;
  @override
  ConsumerState<ClassForm> createState() => _FormState();
}

class _FormState extends ConsumerState<ClassForm>
    with EducationAction<ClassForm> {
  final form = GlobalKey<FormState>();
  final values = <String, String>{};
  String? requestId;
  late String cover = widget.room?.fields.coverPath ?? 'garden';

  void save() {
    if (!form.currentState!.validate()) return;
    form.currentState!.save();
    final fields = ClassFields(
      values['name']!,
      values['description']!,
      values['institution']!,
      values['academicPeriod']!,
      cover,
    );
    final room = widget.room;
    perform((repo) async {
      if (room == null) {
        return repo.create(fields, requestId ??= newRequestId());
      }
      await repo.edit(room, fields);
      return room.id;
    }, widget.onSaved);
  }

  @override
  Widget build(BuildContext context) => Form(
    key: form,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (key, label, max) in [
          ('name', 'Class name', 80),
          ('description', 'Description', 600),
          ('institution', 'Institution', 100),
          ('academicPeriod', 'Academic period', 60),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: TextFormField(
              initialValue: widget.room?.fields.toMap()[key] as String?,
              enabled: !busy,
              decoration: InputDecoration(labelText: label, counterText: ''),
              maxLength: max,
              textInputAction: TextInputAction.next,
              onChanged: (_) => requestId = null,
              validator: (v) => (v ?? '').trim().isEmpty
                  ? 'Enter the ${label.toLowerCase()}.'
                  : null,
              onSaved: (v) => values[key] = v!.trim(),
            ),
          ),
        Text('Cover image', style: Theme.of(context).textTheme.titleMedium),
        Wrap(
          spacing: AppSpacing.sm,
          children: [
            for (final entry in ClassFields.covers.entries)
              ChoiceChip(
                avatar: CircleAvatar(
                  backgroundImage: AssetImage(
                    'assets/images/demo/${entry.key}-cover.jpg',
                  ),
                ),
                label: Text(entry.value),
                selected: cover == entry.key,
                onSelected: busy
                    ? null
                    : (_) => setState(() {
                        cover = entry.key;
                        requestId = null;
                      }),
              ),
          ],
        ),
        feedback,
        const SizedBox(height: AppSpacing.lg),
        FilledButton(
          onPressed: busy ? null : save,
          child: const Text('Save class'),
        ),
        TextButton(
          onPressed: busy ? null : widget.onCancel,
          child: const Text('Cancel'),
        ),
      ],
    ),
  );
}
