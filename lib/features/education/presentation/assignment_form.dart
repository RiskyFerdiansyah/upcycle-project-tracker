import 'package:flutter/material.dart';
import '../../../theme/app_tokens.dart';
import '../domain/assignment.dart';

String utcMinute(DateTime value) =>
    value.toUtc().toIso8601String().substring(0, 16).replaceFirst('T', ' ');
DateTime? parseDeadline(String raw) {
  final text = raw.trim();
  if (!RegExp(r'^\d{4}-\d\d-\d\d \d\d:\d\d$').hasMatch(text)) return null;
  final date = DateTime.tryParse('${text}Z');
  return date != null && utcMinute(date) == text ? date : null;
}

class AssignmentForm extends StatefulWidget {
  const AssignmentForm({
    super.key,
    required this.initial,
    required this.busy,
    required this.save,
    required this.cancel,
  });
  final AssignmentBrief? initial;
  final bool busy;
  final ValueChanged<AssignmentBrief> save;
  final VoidCallback cancel;
  @override
  State<AssignmentForm> createState() => _BriefForm();
}

class _BriefForm extends State<AssignmentForm> {
  final form = GlobalKey<FormState>();
  final fields = <String, String>{};
  late AssignmentType type = widget.initial?.type ?? AssignmentType.original;
  late final due = utcMinute(
    widget.initial?.deadline ?? DateTime.now().add(const Duration(days: 7)),
  );
  List<String> split(String s) =>
      s.split('\n').map((line) => line.trim()).toList();
  void submit() {
    if (!form.currentState!.validate()) return;
    form.currentState!.save();
    widget.save(
      AssignmentBrief(
        title: fields['Title']!,
        type: type,
        deadline: parseDeadline(fields['Deadline (UTC)']!)!,
        instructions: fields['Instructions']!,
        objectives: split(fields['Objectives']!),
        rubric: split(fields['Rubric criteria']!),
        requirements: fields['Submission requirements']!,
      ),
    );
  }

  Widget input(
    String label,
    String? initial,
    int limit, {
    bool list = false,
    bool date = false,
    bool single = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: TextFormField(
      initialValue: initial,
      enabled: !widget.busy,
      maxLength: limit,
      minLines: 1,
      maxLines: single || date ? 1 : 5,
      decoration: InputDecoration(
        labelText: label,
        counterText: '',
        helperText: date
            ? 'YYYY-MM-DD HH:mm in UTC'
            : list
            ? 'One per line, up to 8 entries of 200 characters'
            : null,
        helperMaxLines: 2,
        errorMaxLines: 3,
      ),
      onSaved: (s) => fields[label] = s!.trim(),
      validator: (s) {
        final v = s?.trim() ?? '';
        if (v.isEmpty) return 'Enter ${label.toLowerCase()}.';
        if (date && parseDeadline(v)?.isAfter(DateTime.now()) != true) {
          return 'Enter a valid future time in UTC.';
        }
        if (list) {
          final parts = split(v);
          if (parts.length > 8 ||
              parts.toSet().length != parts.length ||
              parts.any((p) => p.isEmpty || p.runes.length > 200)) {
            return 'Use 1–8 distinct, nonempty lines of up to 200 characters each.';
          }
        }
        return null;
      },
    ),
  );
  @override
  Widget build(BuildContext context) {
    final b = widget.initial;
    return Form(
      key: form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            b == null ? 'New assignment' : 'Edit draft',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: AppSpacing.md),
          input('Title', b?.title, 100, single: true),
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              for (final t in AssignmentType.values)
                ChoiceChip(
                  label: Text(switch (t) {
                    AssignmentType.original => 'Original',
                    AssignmentType.remake => 'Remake',
                    AssignmentType.open => 'Open',
                  }),
                  selected: type == t,
                  onSelected: widget.busy
                      ? null
                      : (_) => setState(() => type = t),
                ),
            ],
          ),
          Text(switch (type) {
            AssignmentType.original => 'Link an original private project.',
            AssignmentType.remake =>
              'Link a remake with its original attribution.',
            AssignmentType.open => 'Accept an original or attributed remake.',
          }),
          const SizedBox(height: AppSpacing.md),
          input('Instructions', b?.instructions, 2400),
          input('Objectives', b?.objectives.join('\n'), 1607, list: true),
          input('Deadline (UTC)', due, 16, date: true),
          input('Rubric criteria', b?.rubric.join('\n'), 1607, list: true),
          input('Submission requirements', b?.requirements, 800),
          FilledButton(
            onPressed: widget.busy ? null : submit,
            child: const Text('Save draft'),
          ),
          TextButton(
            onPressed: widget.busy ? null : widget.cancel,
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }
}
