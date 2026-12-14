import '../../../core/database/database_helper.dart';
import '../../../core/database/database_providers.dart';
import '../../../core/database/database_types.dart';
import '../domain/user_record.dart';
import '../domain/user_repository.dart';

final class FirestoreUserRepository implements UserRepository {
  FirestoreUserRepository(this._database, this._scope);

  final DatabaseHelper _database;
  final DatabaseAccountScope _scope;

  DocumentKey get _key => DocumentKey(DatabaseCollection.users, _scope.uid);

  @override
  Future<DatabaseRead<UserRecord>> readMyProfile() => _scope.run(
    () async => (await _database.read(_key)).map(UserRecord.fromDocument),
  );

  /// Registration and restoration may race with another signed-in client.
  /// Keep the first server-confirmed profile and never overwrite it.
  Future<UserRecord> ensureMyProfile(String displayName) async {
    final existing = await readMyProfile();
    if (!existing.metadata.isServerConfirmed) {
      throw const DatabaseFailure(DatabaseIssue.unavailable);
    }
    if (existing.value case final profile?) return profile;

    try {
      await _scope.run(
        () => _database.create(_key, {
          'displayName': displayName,
          'lastWorkspace': WorkspacePreference.community.name,
          'accountStatus': 'active',
        }),
      );
    } on DatabaseFailure catch (failure) {
      if (failure.issue != DatabaseIssue.alreadyExists) rethrow;
    }

    final created = await readMyProfile();
    if (!created.metadata.isServerConfirmed || created.value == null) {
      throw const DatabaseFailure(DatabaseIssue.unavailable);
    }
    return created.value!;
  }

  @override
  Future<void> updateMyProfile(UserProfilePatch patch) =>
      _scope.run(() => _database.update(_key, patch.toMap()));
}
