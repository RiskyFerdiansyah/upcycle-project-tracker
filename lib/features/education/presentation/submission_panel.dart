part of 'assignment_screen.dart';

class _SubmissionPanel extends ConsumerStatefulWidget {
  const _SubmissionPanel(this.item, this.reload);
  final Assignment item;
  final VoidCallback reload;
  @override
  ConsumerState<_SubmissionPanel> createState() => _SubmissionState();
}

class _SubmissionState extends ConsumerState<_SubmissionPanel>
    with EducationAction<_SubmissionPanel> {
  final pages = <String?>[null];
  final versions = <int?>[null];
  SubmissionRow? selected;
  int? viewing;
  Preview? preview;
  Assignment get a => widget.item;
  bool get staff => a.key.role == ClassRole.educator;
  Future<void> submit(Preview pending) async {
    final yes = await confirmAssignment(
      context,
      'Submit version ${pending.version}?',
      'This saves a permanent copy of the preview for your class educator. Later changes to your private project will not change this copy.',
      'Confirm submission',
    );
    if (!yes || !mounted) return;
    await perform(
      (repo) => repo.submit(a, pending.digest),
      (_) => widget.reload(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pending = preview;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: AppSpacing.xxl),
        Text(
          staff ? 'Submissions' : 'My submission',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        if (staff)
          queue()
        else ...[
          Text(switch (a.submissionStatus) {
            'revision_required' =>
              'Revision requested. Update the private project before resubmitting.',
            'submitted' => 'Submitted · Version ${a.latestVersion}',
            'graded' =>
              'Graded · Open version ${a.latestVersion} for feedback.',
            _ => 'No submission yet.',
          }),
          if (a.open &&
              (a.latestVersion == 0 ||
                  a.submissionStatus == 'revision_required'))
            if (pending == null)
              FilledButton(
                onPressed: busy
                    ? null
                    : () => perform(
                        (repo) => repo.previewSubmission(a),
                        (p) => setState(() => preview = p),
                      ),
                child: const Text('Preview submission'),
              )
            else ...[
              Text(
                'Preview · Version ${pending.version} · Project revision ${pending.projectRevision}',
              ),
              const Text(
                'Only the project details below are shared. Private logs and photos stay private.',
              ),
              evidence(pending.evidence),
              FilledButton(
                onPressed: busy ? null : () => submit(pending),
                child: const Text('Submit snapshot'),
              ),
              TextButton(
                onPressed: busy ? null : () => setState(() => preview = null),
                child: const Text('Cancel preview'),
              ),
            ],
          feedback,
        ],
        if (staff ? selected != null : a.latestVersion > 0) ...[
          const SizedBox(height: AppSpacing.md),
          Text(
            staff ? 'History for ${selected!.name}' : 'Version history',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          history(),
          if (viewing != null) snapshot(viewing!),
        ],
      ],
    );
  }

  Widget queue() {
    final query = submissionsProvider((key: a.key, after: pages.last));
    return assignmentState(
      ref.watch(query),
      () => ref.invalidate(query),
      (page) => Column(
        children: [
          if (page.rows.isEmpty) const Text('No submissions yet.'),
          for (final row in page.rows)
            Card(
              child: ListTile(
                title: Text(row.name),
                subtitle: Text(
                  'Version ${row.version} · ${row.status.replaceAll('_', ' ')}',
                ),
                trailing: const Icon(Icons.history),
                selected: selected?.id == row.id,
                onTap: () => setState(() {
                  selected = row;
                  viewing = null;
                  versions.removeRange(1, versions.length);
                }),
              ),
            ),
          PageControls(
            previous: pages.length > 1
                ? () => setState(() {
                    pages.removeLast();
                    selected = null;
                  })
                : null,
            next: page.next == null
                ? null
                : () => setState(() {
                    pages.add(page.next);
                    selected = null;
                  }),
          ),
        ],
      ),
    );
  }

  Widget history() {
    final query = historyProvider((
      key: a.key,
      target: selected?.id,
      before: versions.last,
    ));
    return assignmentState(
      ref.watch(query),
      () => ref.invalidate(query),
      (page) => Column(
        children: [
          for (final r in page.rows)
            Card(
              child: ListTile(
                title: Text('View version ${r.version}'),
                subtitle: Text(
                  'Project revision ${r.projectRevision}\n${utcMinute(r.submittedAt)} UTC',
                ),
                trailing: const Icon(Icons.description_outlined),
                onTap: () => setState(() => viewing = r.version),
              ),
            ),
          PageControls(
            previous: versions.length > 1
                ? () => setState(() {
                    versions.removeLast();
                    viewing = null;
                  })
                : null,
            next: page.next == null
                ? null
                : () => setState(() {
                    versions.add(page.next);
                    viewing = null;
                  }),
          ),
        ],
      ),
    );
  }

  Widget snapshot(int version) {
    final query = snapshotProvider((
      key: a.key,
      target: selected?.id,
      version: version,
    ));
    return assignmentState(
      ref.watch(query),
      () => ref.invalidate(query),
      (saved) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Saved version ${saved.receipt.version}',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          evidence(saved.evidence),
          _AssessmentPanel(
            key: ValueKey((selected?.id, version)),
            a: a,
            target: selected?.id,
            saved: saved,
            reload: widget.reload,
          ),
        ],
      ),
    );
  }

  Widget evidence(Evidence e) => Card(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(e.title, style: Theme.of(context).textTheme.titleMedium),
          Text('${e.origin} · ${e.progress.replaceAll('_', ' ')}'),
          if (e.attribution != null) Text('Remade from ${e.attribution}'),
          Text(e.description),
          for (final section in [
            ('Materials', e.materials),
            ('Tools', e.tools),
            ('Steps', e.steps),
          ]) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(section.$1, style: Theme.of(context).textTheme.titleMedium),
            if (section.$2.isEmpty) const Text('None'),
            for (final (i, line) in section.$2.indexed) Text('${i + 1}. $line'),
          ],
        ],
      ),
    ),
  );
}
