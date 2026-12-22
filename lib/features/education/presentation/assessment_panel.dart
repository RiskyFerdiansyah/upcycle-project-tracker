part of 'assignment_screen.dart';

class _AssessmentPanel extends ConsumerStatefulWidget {
  const _AssessmentPanel({
    super.key,
    required this.a,
    required this.target,
    required this.saved,
    required this.reload,
  });
  final Assignment a;
  final String? target;
  final Snapshot saved;
  final VoidCallback reload;
  @override
  ConsumerState<_AssessmentPanel> createState() => _AssessmentState();
}

class _AssessmentState extends ConsumerState<_AssessmentPanel>
    with EducationAction<_AssessmentPanel> {
  final notes = TextEditingController();
  late final marks = [
    for (final _ in widget.a.brief.rubric)
      (TextEditingController(), TextEditingController()),
  ];
  @override
  void dispose() {
    notes.dispose();
    for (final (p, m) in marks) {
      p.dispose();
      m.dispose();
    }
    super.dispose();
  }

  Future<void> release(bool revise) async {
    final text = notes.text.trim();
    if (text.isEmpty || text.runes.length > 2000) {
      setState(() => error = 'Add feedback of up to 2,000 characters.');
      return;
    }
    final scores = <RubricScore>[];
    if (!revise) {
      for (final (earned, possible) in marks) {
        final p = int.tryParse(earned.text, radix: 10),
            m = int.tryParse(possible.text, radix: 10);
        if (p == null || m == null || m < 1 || m > 100 || p < 0 || p > m) {
          setState(
            () => error =
                'Enter whole numbers for each criterion. Use a maximum from 1 to 100 and award 0 to that maximum.',
          );
          return;
        }
        scores.add((points: p, maximum: m));
      }
    }
    final r = widget.saved.receipt;
    final label = revise ? 'Send request' : 'Release result';
    if (!await confirmAssignment(
          context,
          '$label for version ${r.version}?',
          revise
              ? 'The student will see your feedback and can submit a newer project revision before the deadline. No grade will be released.'
              : 'The student will see these scores and your feedback. You cannot change this result after release.',
          label,
        ) ||
        !mounted) {
      return;
    }
    await perform(
      (repo) => repo.release(
        widget.a,
        widget.target!,
        r,
        text,
        revise ? null : scores,
      ),
      (_) => widget.reload(),
    );
  }

  Future<void> decide(PublicationDecision action, String label) async {
    final r = widget.saved.receipt;
    final explanation = switch (action) {
      PublicationDecision.approvePublication =>
        'The student can choose to share this completed project. Grades and feedback stay private.',
      PublicationDecision.consentPublication =>
        'Sharing is optional. A separate preview and confirmation are required before Community members can see your name, tutorial and selected photos. You may withdraw later.',
      _ =>
        'Any active Community copy will be archived. Protected history stays saved. Screenshots and copies cannot be recalled.',
    };
    final yes = await confirmAssignment(
      context,
      '$label for version ${r.version}?',
      'Project revision ${r.projectRevision}. $explanation',
      'Confirm decision',
    );
    if (!yes || !mounted) return;
    await perform(
      (repo) => repo.decide(widget.a, widget.target, widget.saved, action),
      (_) => widget.reload(),
    );
  }

  Widget choice(PublicationDecision action, String label) => OutlinedButton(
    onPressed: busy ? null : () => decide(action, label),
    child: Text(label),
  );

  Widget number(String label, TextEditingController control) => Expanded(
    child: TextField(
      controller: control,
      enabled: !busy,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(labelText: label),
      textInputAction: TextInputAction.next,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final a = widget.a;
    final result = widget.saved.assessment;
    final p = widget.saved.permission;
    final educator = widget.target != null;
    final unchanged = a.work?.revision == widget.saved.receipt.projectRevision;
    final style = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpacing.lg),
        Text('Grades and feedback', style: style.titleLarge),
        if (result != null) ...[
          if (result.grade case final grade?) ...[
            Text(
              'Grade · ${grade.points} / ${grade.maximum}',
              style: style.titleMedium,
            ),
            for (final (i, s) in result.scores.indexed)
              Text('${a.brief.rubric[i]} · ${s.points} / ${s.maximum}'),
          ] else
            Text('Revision requested', style: style.titleMedium),
          Text(result.feedback),
          Text(
            'Released ${utcMinute(result.releasedAt)} UTC',
            style: style.bodySmall,
          ),
        ] else if (widget.target != null && widget.saved.canAssess) ...[
          const Text(
            'Enter points and a maximum for each criterion. Requesting a revision sends feedback only.',
          ),
          for (final (i, controllers) in marks.indexed) ...[
            const SizedBox(height: AppSpacing.md),
            Text(a.brief.rubric[i], style: style.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                number('Points ${i + 1}', controllers.$1),
                const SizedBox(width: AppSpacing.sm),
                number('Maximum ${i + 1}', controllers.$2),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: notes,
            enabled: !busy,
            minLines: 2,
            maxLines: 6,
            maxLength: 2000,
            decoration: const InputDecoration(labelText: 'Feedback'),
          ),
          FilledButton(
            onPressed: busy ? null : () => release(false),
            child: const Text('Review grade'),
          ),
          if (a.open)
            OutlinedButton(
              onPressed: busy ? null : () => release(true),
              child: const Text('Request revision'),
            ),
        ] else
          const Text('No result released for this version.'),
        if (result?.grade != null) ...[
          const Divider(height: AppSpacing.xxl),
          Text('Community sharing', style: style.titleLarge),
          Text(
            'Submission ${widget.saved.receipt.version} · Project revision ${widget.saved.receipt.projectRevision}',
          ),
          if (p.approved) const Text('Educator approval granted.'),
          if (!p.eligible)
            const Text(
              'New sharing is limited to the latest completed original in an active class.',
            ),
          if (educator) ...[
            if (p.approved)
              choice(PublicationDecision.revokeApproval, 'Revoke approval')
            else if (p.eligible)
              choice(PublicationDecision.approvePublication, 'Approve sharing'),
          ] else if (p.consented) ...[
            const Text('Consent recorded. You can withdraw it at any time.'),
            if (p.eligible && unchanged)
              const Text(
                'Open your private project to choose photos and confirm publication.',
              ),
            choice(PublicationDecision.withdrawConsent, 'Withdraw consent'),
          ] else if (p.eligible && p.approved && unchanged)
            choice(PublicationDecision.consentPublication, 'Allow sharing')
          else if (p.eligible && !p.approved)
            const Text('Educator approval is required before you can share.'),
          if (!educator && !unchanged)
            const Text(
              'Your working project has changed. This version cannot be published.',
            ),
        ],
        feedback,
      ],
    );
  }
}
