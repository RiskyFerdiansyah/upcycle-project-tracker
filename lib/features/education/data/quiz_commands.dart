part of 'local_education.dart';

QuizAttempt _attemptRow(Json d) => (
  name: d['name'] as String?,
  status: d['status'] as String,
  revision: d['revision'] as int,
  score: d['score'] as int?,
  answers: (d['answers'] as List).cast<int?>(),
  started: DateTime.fromMillisecondsSinceEpoch(d['startedAt'] as int),
  completed: d['completedAt'] == null
      ? null
      : DateTime.fromMillisecondsSinceEpoch(d['completedAt'] as int),
);

mixin _QuizCommands implements LearningRepository {
  Future<Json> _run(String op, Json fields);
  ClassPage<T> _page<T>(Json data, T Function(Json) parse);
  @override
  Future<Quiz> quiz(LearningScope room, String id, String? after) async {
    final d = await _run('quizDetail', {
      ..._scopeOf(room),
      'id': id,
      'after': after,
    });
    return (
      key: (id: id, revision: d['revision'] as int),
      status: d['status'] as String,
      title: d['title'] as String,
      instructions: d['instructions'] as String,
      count: d['count'] as int,
      maximum: d['maximum'] as int,
      questions: [
        for (final q in (d['questions'] as List).cast<Json>())
          (
            prompt: q['prompt'] as String,
            options: (q['options'] as List).cast<String>(),
            points: q['points'] as int,
            correct: q['correct'] as int?,
          ),
      ],
      attempt: d['attempt'] == null ? null : _attemptRow(d['attempt'] as Json),
      results: room.role == ClassRole.educator
          ? _page(d, _attemptRow)
          : (rows: <QuizAttempt>[], next: null),
    );
  }

  @override
  Future<void> saveQuizDraft(
    LearningScope room,
    String requestId,
    ItemKey? edit,
    String title,
    String instructions,
    List<Question> questions,
  ) => _run(edit == null ? 'createQuiz' : 'editQuiz', {
    if (edit == null) ...{
      ..._scopeOf(room),
      'requestId': requestId,
    } else
      ..._itemOf(room, edit),
    'title': title,
    'instructions': instructions,
    'questions': [
      for (final q in questions)
        {
          'prompt': q.prompt,
          'options': q.options,
          'points': q.points,
          'correct': q.correct,
        },
    ],
  });
  @override
  Future<void> quizAction(
    LearningScope room,
    Quiz quiz,
    QuizAction action, {
    List<int?>? answers,
  }) => _run(action.name, {
    ..._itemOf(room, quiz.key),
    if (answers != null) ...{
      'attemptRevision': quiz.attempt!.revision,
      'answers': answers,
    },
  });
}
