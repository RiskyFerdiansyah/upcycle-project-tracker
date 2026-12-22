part of 'education_providers.dart';

final personalProgressProvider = FutureProvider.autoDispose
    .family<PersonalProgress, LearningScope>(
      (ref, room) => _authorizedRepository(ref).personalProgress(room),
      retry: (_, _) => null,
    );

final quizProvider = FutureProvider.autoDispose.family<Quiz, ActivityDetail>(
  (ref, q) => _authorizedRepository(ref).quiz(q.room, q.id, q.after),
  retry: (_, _) => null,
);

typedef ActivityQuery = ({
  LearningScope room,
  ActivityKind kind,
  String? after,
});
typedef ActivityDetail = ({LearningScope room, String id, String? after});
final activityListProvider = FutureProvider.autoDispose
    .family<ClassPage<LearningItem>, ActivityQuery>(
      (ref, q) =>
          _authorizedRepository(ref).activities(q.room, q.kind, q.after),
      retry: (_, _) => null,
    );
final rosterProvider = FutureProvider.autoDispose
    .family<ClassPage<RosterRow>, ActivityDetail>(
      (ref, q) =>
          _authorizedRepository(ref).attendanceRoster(q.room, q.id, q.after),
      retry: (_, _) => null,
    );
final topicProvider = FutureProvider.autoDispose.family<Topic, ActivityDetail>(
  (ref, q) => _authorizedRepository(ref).thread(q.room, q.id, q.after),
  retry: (_, _) => null,
);
