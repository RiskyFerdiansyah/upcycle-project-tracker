import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_configuration.dart';
import '../../../core/database/database_providers.dart';
import '../../../core/database/database_types.dart';
import '../../../core/firebase/firebase_services.dart';
import '../../auth/application/session_controller.dart';
import '../../demo/demo_projects.dart';
import '../data/firestore_project_repository.dart';
import '../data/trusted_project_structure.dart';
import '../domain/project_record.dart';
import '../domain/project_repository.dart';

final demoProjectsProvider = Provider<DemoProjects>((ref) {
  final repo = DemoProjects();
  ref.onDispose(repo.persistent.dispose);
  return repo;
});

final privateProjectRepositoryProvider = FutureProvider.autoDispose
    .family<ProjectRepository, String>((ref, uid) async {
      if (publicDemo) {
        if (uid != demoUid) {
          throw const DatabaseFailure(DatabaseIssue.permissionDenied);
        }
        return ref.watch(demoProjectsProvider);
      }
      final services = ref.watch(firebaseServicesProvider).asData?.value;
      final configuration = services?.configuration;
      final auth = services?.auth;
      final DatabaseAccountScope scope;
      if (auth != null) {
        final user = auth.currentUser;
        if (user == null) {
          throw const DatabaseFailure(DatabaseIssue.unauthenticated);
        }
        if (user.uid != uid) {
          throw const DatabaseFailure(DatabaseIssue.accountChanged);
        }
        // Anchor the repository to the SDK's live session. A cached result
        // from the separate UID stream can be older than this sign-in.
        var accountActive = true;
        scope = DatabaseAccountScope.forCurrentUid(
          uid,
          () => accountActive ? auth.currentUser?.uid : null,
        );
        final changes = auth.authStateChanges().listen((user) {
          if (user?.uid != uid) accountActive = false;
        }, onError: (Object _) => accountActive = false);
        ref.onDispose(() {
          accountActive = false;
          unawaited(changes.cancel());
        });
      } else {
        final observed = ref.watch(databaseAccountScopeProvider);
        if (observed?.uid != uid) {
          throw const DatabaseFailure(DatabaseIssue.accountChanged);
        }
        scope = observed!;
      }
      final database = await ref.watch(databaseHelperProvider.future);
      return scope.run(
        () async => FirestoreProjectRepository(
          database,
          scope,
          trusted: services == null || configuration == null
              ? null
              : TrustedProjectStructure(services.auth, configuration),
        ),
      );
    }, retry: (_, _) => null);

final privateProjectsProvider = FutureProvider.autoDispose
    .family<DatabasePage<ProjectRecord>, String>(
      (ref, uid) async => readProjectPage(
        await ref.watch(privateProjectRepositoryProvider(uid).future),
      ),
      retry: (_, _) => null,
    );

final privateProjectProvider = FutureProvider.autoDispose
    .family<DatabaseRead<ProjectRecord>, ({String uid, String id})>(
      (ref, key) async => _projectRead(
        (await ref.watch(
          privateProjectRepositoryProvider(key.uid).future,
        )).readProject(key.id),
      ),
      retry: (_, _) => null,
    );

Future<DatabasePage<ProjectRecord>> readProjectPage(
  ProjectRepository repository, {
  DatabaseCursor? after,
}) => _projectRead(repository.readMyProjects(after: after));

Future<T> _projectRead<T>(Future<T> result) => result.timeout(
  const Duration(seconds: 12),
  onTimeout: () => throw const DatabaseFailure(DatabaseIssue.unavailable),
);

final privateProjectActionsProvider = Provider<PrivateProjectActions>(
  PrivateProjectActions.new,
);

final class PrivateProjectActions {
  PrivateProjectActions(this._ref);

  final Ref _ref;

  Future<String> create(
    String uid,
    ProjectDraft draft,
    String requestId,
  ) async {
    try {
      final id = await _withRepository(
        uid,
        (repository) => repository.createProject(draft, requestId: requestId),
      );
      _refresh(uid, id);
      return id;
    } on DatabaseFailure catch (failure) {
      if (failure.issue == DatabaseIssue.alreadyExists && _ref.mounted) {
        _ref.invalidate(privateProjectsProvider(uid));
      }
      rethrow;
    }
  }

  Future<void> update(
    String uid,
    ProjectRecord project,
    ProjectDraft draft, {
    bool deferRefresh = false,
  }) async {
    await _withRepository(
      uid,
      (repository) => repository.updateProject(
        project.key.id,
        draft,
        expectedRevision: project.revision,
      ),
    );
    // Refreshing the detail provider rebuilds the editor. Keep the selected
    // bytes alive until the separate private cover write has been resolved.
    if (!deferRefresh) _refresh(uid, project.key.id);
  }

  Future<void> setStepChecked(
    String uid,
    ProjectRecord project,
    String stepId,
    bool checked,
  ) => _changeProgress(
    uid,
    project,
    (repository) => repository.setStepChecked(project, stepId, checked),
  );

  Future<void> complete(String uid, ProjectRecord project) => _changeProgress(
    uid,
    project,
    (repository) => repository.completeProject(project),
  );

  Future<void> reopen(String uid, ProjectRecord project) => _changeProgress(
    uid,
    project,
    (repository) => repository.reopenProject(project),
  );

  Future<void> _changeProgress(
    String uid,
    ProjectRecord project,
    Future<void> Function(ProjectRepository) change,
  ) async {
    await _withRepository(uid, change);
    _refresh(uid, project.key.id);
  }

  Future<void> delete(String uid, ProjectRecord project) async {
    await _withRepository(
      uid,
      (repository) => repository.deleteProject(
        project.key.id,
        expectedRevision: project.revision,
      ),
    );
    _refresh(uid, project.key.id);
  }

  Future<T> _withRepository<T>(
    String uid,
    Future<T> Function(ProjectRepository) action,
  ) async {
    _checkAccount(uid);
    final future = privateProjectRepositoryProvider(uid).future;
    final subscription = _ref.listen(future, (_, _) {});
    try {
      final repository = await subscription.read();
      _checkAccount(uid);
      return await action(repository);
    } finally {
      subscription.close();
    }
  }

  void _checkAccount(String uid) {
    if (!_ref.mounted || _ref.read(activeSessionProvider)?.accountId != uid) {
      throw const DatabaseFailure(DatabaseIssue.accountChanged);
    }
  }

  void _refresh(String uid, String id) {
    if (!_ref.mounted) return;
    _ref.invalidate(privateProjectsProvider(uid));
    _ref.invalidate(privateProjectProvider((uid: uid, id: id)));
  }
}
