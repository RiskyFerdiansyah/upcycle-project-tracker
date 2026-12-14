import '../../../core/database/database_types.dart';
import '../../workspace/domain/workspace_access.dart';

import 'user_record.dart';

abstract interface class UserRepository {
  Future<DatabaseRead<UserRecord>> readMyProfile();

  Future<void> updateMyProfile(UserProfilePatch patch);
}

/// Profile changes omit identity, account status and server timestamps.
final class UserProfilePatch {
  const UserProfilePatch({
    this.displayName,
    this.bio,
    this.lastWorkspace,
    this.lastEducationContext,
  });

  final String? displayName;
  final String? bio;
  final WorkspacePreference? lastWorkspace;
  final EducationContext? lastEducationContext;

  Map<String, Object?> toMap() => {
    if (displayName != null) 'displayName': displayName,
    if (bio != null) 'bio': bio,
    if (lastWorkspace != null) 'lastWorkspace': lastWorkspace!.name,
    if (lastEducationContext != null)
      'lastEducationContext': lastEducationContext!.name,
  };
}
