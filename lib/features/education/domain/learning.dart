import 'classroom.dart';

enum ActivityKind {
  resources('Resources'),
  attendance('Attendance'),
  discussion('Discussion'),
  quizzes('Quizzes'),
  progress('My progress');

  const ActivityKind(this.label);
  final String label;
}

typedef LearningScope = ({String id, ClassRole role});
typedef ItemKey = ({String id, int revision});
typedef Sheet = ({String title, String description, String content});
typedef Mark = ({String? status, int revision});
typedef RosterRow = ({String id, String name, Mark mark});
typedef Reply = ({String id, String? name, String body, bool mine});
typedef Topic = ({
  ItemKey key,
  String title,
  String body,
  String name,
  String status,
  bool mine,
  ClassPage<Reply> replies,
});

enum ActivityChange {
  removeResource,
  closeAttendance,
  lockThread,
  hideThread,
  hideReply,
}

class LearningItem {
  const LearningItem(
    this.key,
    this.title,
    this.status, {
    this.description,
    this.bytes,
    this.author,
    this.opened,
    this.closed,
    this.mark,
  });
  final ItemKey key;
  final String title, status;
  final String? description, author;
  final int? bytes;
  final DateTime? opened, closed;
  final Mark? mark;
}

typedef Question = ({
  String prompt,
  List<String> options,
  int points,
  int? correct,
});
typedef QuizAttempt = ({
  String? name,
  String status,
  int revision,
  int? score,
  List<int?> answers,
  DateTime started,
  DateTime? completed,
});
typedef Quiz = ({
  ItemKey key,
  String status,
  String title,
  String instructions,
  int count,
  int maximum,
  List<Question> questions,
  QuizAttempt? attempt,
  ClassPage<QuizAttempt> results,
});

enum QuizAction { publishQuiz, closeQuiz, startQuiz, saveQuiz, finishQuiz }

enum LearningSignal {
  login('Account logins', 'login'),
  view('Class views', 'class_view'),
  attendance('Attendance records', 'attendance_recorded'),
  download('Resource downloads', 'resource_download'),
  submission('Submitted versions', 'assignment_submitted'),
  forum('Discussions started', 'forum_created'),
  attempt('Quizzes started', 'quiz_attempted'),
  completion('Quizzes completed', 'quiz_completed');

  const LearningSignal(this.label, this.wire);
  final String label, wire;
}

typedef PersonalProgress = ({
  DateTime? since,
  Map<LearningSignal, int?> counts,
});

abstract interface class LearningRepository {
  Future<void> confirmView(Classroom room, String requestId);
  Future<PersonalProgress> personalProgress(LearningScope room);
  Future<Quiz> quiz(LearningScope room, String id, String? after);
  Future<void> saveQuizDraft(
    LearningScope room,
    String requestId,
    ItemKey? edit,
    String title,
    String instructions,
    List<Question> questions,
  );
  Future<void> quizAction(
    LearningScope room,
    Quiz quiz,
    QuizAction action, {
    List<int?>? answers,
  });
  Future<ClassPage<LearningItem>> activities(
    LearningScope room,
    ActivityKind kind,
    String? after,
  );
  Future<void> saveSheet(
    LearningScope room,
    Sheet sheet,
    String requestId,
    ItemKey? edit,
  );
  Future<String> resourceText(
    LearningScope room,
    ItemKey key, {
    String? transfer,
  });
  Future<void> changeActivity(
    LearningScope room,
    ItemKey key,
    ActivityChange action, {
    String? replyId,
  });
  Future<void> openSession(LearningScope room, String title, String requestId);
  Future<ClassPage<RosterRow>> attendanceRoster(
    LearningScope room,
    String id,
    String? after,
  );
  Future<void> recordMark(
    LearningScope room,
    ItemKey key,
    RosterRow student,
    String mark,
  );
  Future<void> postMessage(
    LearningScope room,
    String title,
    String body,
    String requestId,
    ItemKey? thread,
  );
  Future<Topic> thread(LearningScope room, String id, String? after);
}
