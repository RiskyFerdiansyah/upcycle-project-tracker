import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_providers.dart';
import '../../../core/database/database_types.dart';
import '../../auth/application/session_controller.dart';
import '../../auth/domain/auth_validation.dart';
import '../data/firestore_user_repository.dart';
import '../domain/user_repository.dart';

final accountUserRepositoryProvider = FutureProvider.autoDispose
    .family<UserRepository, String>((ref, uid) async {
      final currentUid = await ref.watch(databaseUidProvider.future);
      if (!ref.mounted || currentUid != uid) {
        throw const DatabaseFailure(DatabaseIssue.accountChanged);
      }
      final scope = ref.watch(databaseAccountScopeProvider);
      if (scope?.uid != uid) {
        throw const DatabaseFailure(DatabaseIssue.accountChanged);
      }
      final database = await ref.watch(databaseHelperProvider.future);
      return scope!.run(() async => FirestoreUserRepository(database, scope));
    }, retry: (_, _) => null);

final accountProfileControllerProvider =
    NotifierProvider<AccountProfileController, bool>(
      AccountProfileController.new,
    );

/// Keeps the session's profile snapshot in sync with confirmed owner writes.
class AccountProfileController extends Notifier<bool> {
  Object? _operation;

  @override
  bool build() {
    ref.watch(activeSessionProvider.select((session) => session?.accountId));
    _operation = null;
    return false;
  }

  Future<void> save(String uid, UserProfilePatch patch) async {
    if (ref.read(activeSessionProvider)?.accountId != uid) {
      throw const DatabaseFailure(DatabaseIssue.accountChanged);
    }
    if (state) throw const DatabaseFailure(DatabaseIssue.conflict);
    if ((patch.displayName != null &&
            AuthValidation.name(patch.displayName) != null) ||
        (patch.bio?.runes.length ?? 0) > 1000) {
      throw const DatabaseFailure(DatabaseIssue.invalidArgument);
    }
    final operation = _operation = Object();
    state = true;
    final repository = ref.listen(
      accountUserRepositoryProvider(uid).future,
      (_, _) {},
    );
    try {
      final source = await _withDeadline(repository.read());
      _checkAccount(uid, operation);
      await source.updateMyProfile(patch);
      _checkAccount(uid, operation);
      final result = await _withDeadline(source.readMyProfile());
      final profile = result.value;
      if (!result.metadata.isServerConfirmed || profile == null) {
        throw const DatabaseFailure(DatabaseIssue.unavailable);
      }
      _checkAccount(uid, operation);
      ref.read(sessionControllerProvider.notifier).acceptProfile(profile);
    } finally {
      repository.close();
      if (ref.mounted && identical(operation, _operation)) {
        _operation = null;
        state = false;
      }
    }
  }

  Future<T> _withDeadline<T>(Future<T> result) => result.timeout(
    const Duration(seconds: 15),
    onTimeout: () => throw const DatabaseFailure(DatabaseIssue.unavailable),
  );

  void _checkAccount(String uid, Object operation) {
    if (!ref.mounted ||
        !identical(operation, _operation) ||
        ref.read(activeSessionProvider)?.accountId != uid) {
      throw const DatabaseFailure(DatabaseIssue.accountChanged);
    }
  }
}
