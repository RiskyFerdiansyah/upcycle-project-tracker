part of 'activity_screen.dart';

String _points(int value) => value == 1 ? '1 point' : '$value points';

class _QuizPanel extends ConsumerStatefulWidget {
  const _QuizPanel(this.room, this.info);
  final LearningScope room;
  final Classroom info;
  @override
  ConsumerState<_QuizPanel> createState() => _QuizPanelState();
}

class _QuizPanelState extends ConsumerState<_QuizPanel>
    with EducationAction<_QuizPanel> {
  LearningScope get room => widget.room;
  bool get educator => room.role == ClassRole.educator;
  bool get active => !widget.info.archived;
  final pages = <String?>[null], reviews = <String?>[null];
  String? selected;
  bool editing = false;
  Quiz? draft;
  String requestId = newRequestId();
  String? lastDraft;
  ActivityQuery get query =>
      (room: room, kind: ActivityKind.quizzes, after: pages.last);
  ActivityDetail get key => (room: room, id: selected!, after: reviews.last);
  void back() {
    setState(() {
      selected = null;
      editing = false;
      draft = null;
      error = null;
      reviews.removeRange(1, reviews.length);
      lastDraft = null;
    });
    ref.invalidate(activityListProvider(query));
  }

  void save(String title, String instructions, List<Question> questions) {
    final payload = jsonEncode([
      title,
      instructions,
      for (final q in questions) [q.prompt, q.points, q.options, q.correct],
    ]);
    if (payload != lastDraft) {
      requestId = newRequestId();
      lastDraft = payload;
    }
    perform(
      (repo) => repo.saveQuizDraft(
        room,
        requestId,
        draft?.key,
        title,
        instructions,
        questions,
      ),
      (_) => back(),
    );
  }

  Future<void> action(Quiz quiz, QuizAction op, {List<int?>? answers}) async {
    final message = switch (op) {
      QuizAction.publishQuiz =>
        'Class members will see the quiz. Questions and scoring will be locked.',
      QuizAction.closeQuiz =>
        'This stops new attempts and submissions, including unfinished attempts.',
      QuizAction.finishQuiz =>
        'Your answers are final. There is one attempt per learner.',
      _ => null,
    };
    if (message != null) {
      final yes = await confirmAssignment(
        context,
        'Confirm quiz action',
        message,
        'Confirm',
      );
      if (!yes || !mounted) return;
    }
    await perform((repo) => repo.quizAction(room, quiz, op, answers: answers), (
      _,
    ) {
      ref.invalidate(quizProvider(key));
      ref.invalidate(activityListProvider(query));
    });
  }

  Widget pager(List<String?> stack, String? next) => PageControls(
    previous: stack.length < 2 || busy
        ? null
        : () => setState(() => stack.removeLast()),
    next: next == null || busy ? null : () => setState(() => stack.add(next)),
  );
  Widget staffView(Quiz quiz) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (active && quiz.status == 'draft') ...[
        OutlinedButton(
          onPressed: busy
              ? null
              : () => setState(() {
                  draft = quiz;
                  editing = true;
                }),
          child: const Text('Edit questions'),
        ),
        FilledButton(
          onPressed: busy ? null : () => action(quiz, QuizAction.publishQuiz),
          child: const Text('Publish quiz'),
        ),
      ] else if (active && quiz.status == 'published')
        OutlinedButton(
          onPressed: busy ? null : () => action(quiz, QuizAction.closeQuiz),
          child: const Text('Close quiz'),
        ),
      for (final (i, q) in quiz.questions.indexed)
        ListTile(
          title: Text('${i + 1}. ${q.prompt}'),
          subtitle: Text(
            '${q.options.join(" · ")}\nAnswer · ${q.options[q.correct!]} · ${_points(q.points)}',
          ),
        ),
      const Divider(),
      Text('Attempts', style: Theme.of(context).textTheme.titleMedium),
      if (quiz.results.rows.isEmpty) const Text('No attempts yet.'),
      for (final a in quiz.results.rows)
        ExpansionTile(
          title: Text(a.name!),
          subtitle: Text(
            a.score == null
                ? 'In progress'
                : 'Score · ${a.score} / ${quiz.maximum}',
          ),
          children: [
            Text('Started ${utcMinute(a.started)} UTC'),
            if (a.completed != null)
              Text('Completed ${utcMinute(a.completed!)} UTC'),
            for (final (i, answer) in a.answers.indexed)
              ListTile(
                title: Text(quiz.questions[i].prompt),
                subtitle: Text(
                  answer == null
                      ? 'Unanswered'
                      : quiz.questions[i].options[answer],
                ),
              ),
          ],
        ),
      pager(reviews, quiz.results.next),
    ],
  );
  Widget studentView(Quiz quiz) {
    final a = quiz.attempt;
    if (a?.score != null) {
      return Text(
        'Score · ${a!.score} / ${quiz.maximum}\nCompleted ${utcMinute(a.completed!)} UTC',
        style: Theme.of(context).textTheme.titleMedium,
      );
    }
    if (!active || quiz.status != 'published') {
      return Text(
        a == null ? 'Closed · No attempt' : 'Closed · Incomplete attempt',
      );
    }
    if (a == null) {
      return FilledButton(
        onPressed: busy ? null : () => action(quiz, QuizAction.startQuiz),
        child: const Text('Start quiz'),
      );
    }
    return _Answers(
      quiz,
      busy,
      (answers, finish) => action(
        quiz,
        finish ? QuizAction.finishQuiz : QuizAction.saveQuiz,
        answers: answers,
      ),
      key: ValueKey((quiz.key, a.revision)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = activityListProvider(query);
    return ListView(
      key: ValueKey((selected, editing, pages.last, reviews.last)),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      children: [
        Text(
          widget.info.fields.name,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        if (!active) const Text('Archived class · Read only'),
        const Text(
          'Local trial · One attempt. Save to resume before the educator closes the quiz.',
        ),
        const SizedBox(height: AppSpacing.md),
        if (editing || selected != null)
          TextButton(
            onPressed: busy ? null : back,
            child: Text(editing ? 'Cancel' : 'Back to quizzes'),
          ),
        if (editing)
          _QuizEditor(draft, busy, save)
        else if (selected == null) ...[
          if (educator && active)
            FilledButton(
              onPressed: busy ? null : () => setState(() => editing = true),
              child: const Text('New quiz'),
            ),
          assignmentState(
            ref.watch(list),
            () => ref.invalidate(list),
            (p) => Column(
              children: [
                if (p.rows.isEmpty) const Text('No quizzes on this page.'),
                for (final r in p.rows)
                  Card(
                    child: ListTile(
                      title: Text(r.title),
                      subtitle: Text(r.status),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: busy
                          ? null
                          : () => setState(() => selected = r.key.id),
                    ),
                  ),
                pager(pages, p.next),
              ],
            ),
          ),
        ] else
          assignmentState(
            ref.watch(quizProvider(key)),
            () => ref.invalidate(quizProvider(key)),
            (q) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.md,
              children: [
                Text(q.title, style: Theme.of(context).textTheme.titleLarge),
                Text(q.instructions),
                Text(
                  '${q.status} · ${q.count == 1 ? "1 question" : "${q.count} questions"} · ${_points(q.maximum)}',
                ),
                educator ? staffView(q) : studentView(q),
              ],
            ),
          ),
        feedback,
      ],
    );
  }
}

class _Answers extends StatefulWidget {
  const _Answers(this.quiz, this.busy, this.save, {super.key});
  final Quiz quiz;
  final bool busy;
  final void Function(List<int?>, bool) save;
  @override
  State<_Answers> createState() => _AnswerState();
}

class _AnswerState extends State<_Answers> {
  late final choices = List<int?>.of(widget.quiz.attempt!.answers);
  int index = 0;
  @override
  Widget build(BuildContext context) {
    final q = widget.quiz.questions[index];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Question ${index + 1} of ${choices.length} · ${_points(q.points)}',
        ),
        Text(q.prompt, style: Theme.of(context).textTheme.titleMedium),
        for (final (i, option) in q.options.indexed)
          ListTile(
            title: Text(option),
            selected: choices[index] == i,
            leading: Icon(
              choices[index] == i
                  ? Icons.radio_button_checked
                  : Icons.radio_button_off,
            ),
            onTap: widget.busy
                ? null
                : () => setState(() => choices[index] = i),
          ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          children: [
            if (index > 0)
              TextButton(
                onPressed: () => setState(() => index--),
                child: const Text('Previous question'),
              ),
            if (index < choices.length - 1)
              TextButton(
                onPressed: () => setState(() => index++),
                child: const Text('Next question'),
              ),
          ],
        ),
        if (widget.quiz.attempt!.revision > 1)
          const Text('Saved attempt · Save any new changes before leaving.'),
        OutlinedButton(
          onPressed: widget.busy ? null : () => widget.save(choices, false),
          child: const Text('Save answers'),
        ),
        if (choices.contains(null))
          const Text('Answer every question to submit.'),
        FilledButton(
          onPressed: widget.busy || choices.contains(null)
              ? null
              : () => widget.save(choices, true),
          child: const Text('Submit quiz'),
        ),
      ],
    );
  }
}

class _QuestionFields {
  _QuestionFields([Question? q])
    : prompt = TextEditingController(text: q?.prompt),
      options = [
        for (final text in q?.options ?? ['', ''])
          TextEditingController(text: text),
      ],
      points = TextEditingController(text: (q?.points ?? 1).toString()),
      correct = q?.correct;
  final TextEditingController prompt, points;
  final List<TextEditingController> options;
  int? correct;
  void dispose() {
    prompt.dispose();
    points.dispose();
    for (final c in options) {
      c.dispose();
    }
  }

  Question? get value {
    final text = prompt.text.trim(),
        answers = options.map((c) => c.text.trim()).toList();
    final n = int.tryParse(points.text) ?? 0;
    if (text.isEmpty ||
        answers.contains('') ||
        answers.toSet().length != answers.length ||
        correct == null ||
        n < 1 ||
        n > 100) {
      return null;
    }
    return (prompt: text, options: answers, correct: correct, points: n);
  }
}

class _QuizEditor extends StatefulWidget {
  const _QuizEditor(this.draft, this.busy, this.save);
  final Quiz? draft;
  final bool busy;
  final void Function(String, String, List<Question>) save;
  @override
  State<_QuizEditor> createState() => _EditorState();
}

class _EditorState extends State<_QuizEditor> {
  late final title = TextEditingController(text: widget.draft?.title),
      instructions = TextEditingController(text: widget.draft?.instructions);
  late final questions = [
    if (widget.draft == null)
      _QuestionFields()
    else
      for (final q in widget.draft!.questions) _QuestionFields(q),
  ];
  String? error;
  @override
  void dispose() {
    title.dispose();
    instructions.dispose();
    for (final q in questions) {
      q.dispose();
    }
    super.dispose();
  }

  Widget field(String label, TextEditingController c, int n) => TextField(
    enabled: !widget.busy,
    controller: c,
    maxLength: n,
    decoration: InputDecoration(labelText: label),
  );
  void save() {
    final qs = questions.map((q) => q.value).whereType<Question>().toList();
    if (title.text.trim().isEmpty ||
        instructions.text.trim().isEmpty ||
        qs.length != questions.length) {
      setState(
        () => error =
            'Fill every field, enter 1–100 points and choose one correct answer per question. Use distinct options.',
      );
      return;
    }
    widget.save(title.text.trim(), instructions.text.trim(), qs);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSpacing.sm,
    children: [
      field('Quiz title', title, 120),
      field('Instructions', instructions, 1000),
      for (final (i, q) in questions.indexed)
        Card(
          key: ObjectKey(q),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                field('Question ${i + 1}', q.prompt, 400),
                field('Points ${i + 1}', q.points, 3),
                for (final (j, c) in q.options.indexed)
                  field('Option ${j + 1}', c, 200),
                const Text('Choose the correct answer'),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final (j, _) in q.options.indexed)
                      ChoiceChip(
                        label: Text('Answer ${j + 1}'),
                        selected: q.correct == j,
                        onSelected: widget.busy
                            ? null
                            : (_) => setState(() => q.correct = j),
                      ),
                  ],
                ),
                Wrap(
                  children: [
                    if (q.options.length < 4)
                      TextButton(
                        onPressed: widget.busy
                            ? null
                            : () => setState(
                                () => q.options.add(TextEditingController()),
                              ),
                        child: const Text('Add option'),
                      ),
                    if (q.options.length > 2)
                      TextButton(
                        onPressed: widget.busy
                            ? null
                            : () => setState(() {
                                q.options.removeLast().dispose();
                                q.correct = null;
                              }),
                        child: const Text('Remove last option'),
                      ),
                    if (questions.length > 1)
                      TextButton(
                        onPressed: widget.busy
                            ? null
                            : () => setState(() {
                                questions.remove(q);
                                q.dispose();
                              }),
                        child: const Text('Remove question'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      if (questions.length < 10)
        OutlinedButton(
          onPressed: widget.busy
              ? null
              : () => setState(() => questions.add(_QuestionFields())),
          child: const Text('Add question'),
        ),
      if (error != null) Text(error!),
      FilledButton(
        onPressed: widget.busy ? null : save,
        child: const Text('Save quiz draft'),
      ),
    ],
  );
}
