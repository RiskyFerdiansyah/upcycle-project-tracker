part of 'education_providers.dart';

typedef AssignmentQuery = ({ClassRole role, String id, String? after});
final assignmentsProvider = FutureProvider.autoDispose
    .family<AssignmentPage, AssignmentQuery>(
      (ref, q) => _authorizedRepository(ref).assignments(q.id, q.role, q.after),
      retry: (_, _) => null,
    );
final assignmentProvider = FutureProvider.autoDispose
    .family<Assignment, AssignmentKey>(
      (ref, key) => _authorizedRepository(ref).assignment(key),
      retry: (_, _) => null,
    );
final candidatesProvider = FutureProvider.autoDispose
    .family<ClassPage<ProjectChoice>, ({AssignmentKey key, String? after})>(
      (ref, q) => _authorizedRepository(ref).candidates(q.key, q.after),
      retry: (_, _) => null,
    );
final projectLinkProvider = FutureProvider.autoDispose
    .family<ProjectLink, String>(
      (ref, id) => _authorizedRepository(ref).projectState(id),
      retry: (_, _) => null,
    );

final submissionsProvider = FutureProvider.autoDispose
    .family<ClassPage<SubmissionRow>, ({AssignmentKey key, String? after})>(
      (ref, q) => _authorizedRepository(ref).submissions(q.key, q.after),
      retry: (_, _) => null,
    );
final historyProvider = FutureProvider.autoDispose
    .family<HistoryPage, ({AssignmentKey key, String? target, int? before})>(
      (ref, q) => _authorizedRepository(ref).history(q.key, q.target, q.before),
      retry: (_, _) => null,
    );
final snapshotProvider = FutureProvider.autoDispose
    .family<Snapshot, ({AssignmentKey key, String? target, int version})>(
      (ref, q) =>
          _authorizedRepository(ref).snapshot(q.key, q.target, q.version),
      retry: (_, _) => null,
    );
