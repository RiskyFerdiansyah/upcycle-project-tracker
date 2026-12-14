import '../../../core/database/database_record.dart';
import '../../../core/database/database_types.dart';
import '../../workspace/domain/workspace_access.dart';

enum WorkspacePreference { community, education }

/// P2-04 profile document contract. Identity is carried by the document path.
final class UserRecord {
  const UserRecord._({
    required this.key,
    required this.displayName,
    required this.lastWorkspace,
    required this.accountStatus,
    required this.metadata,
    this.avatarPath,
    this.bio,
    this.lastEducationContext,
  });

  factory UserRecord.fromDocument(DatabaseDocument document) =>
      UserRecord.fromMap(
        document.key,
        document.fields,
        hasPendingWrites: document.metadata.hasPendingWrites,
      );

  factory UserRecord.fromMap(
    DocumentKey key,
    Map<String, Object?> fields, {
    bool hasPendingWrites = false,
  }) {
    if (key.collection != DatabaseCollection.users) malformedDatabaseRecord();
    final avatar = fields['avatarPath'];
    final bio = fields['bio'];
    if ((avatar != null && avatar is! String) ||
        (bio != null && bio is! String)) {
      malformedDatabaseRecord();
    }
    return UserRecord._(
      key: key,
      displayName: databaseString(fields, 'displayName'),
      lastWorkspace: databaseEnum(fields, 'lastWorkspace', const {
        'community': WorkspacePreference.community,
        'education': WorkspacePreference.education,
      }),
      accountStatus: databaseString(fields, 'accountStatus'),
      lastEducationContext: fields.containsKey('lastEducationContext')
          ? databaseEnum(fields, 'lastEducationContext', const {
              'learning': EducationContext.learning,
              'teaching': EducationContext.teaching,
            })
          : null,
      avatarPath: avatar as String?,
      bio: bio as String?,
      metadata: RecordMetadata.fromMap(
        fields,
        hasPendingWrites: hasPendingWrites,
      ),
    );
  }

  final DocumentKey key;
  final String displayName;
  final WorkspacePreference lastWorkspace;
  final EducationContext? lastEducationContext;
  final String accountStatus;
  final String? avatarPath;
  final String? bio;
  final RecordMetadata metadata;

  Map<String, Object?> toMap() => {
    ...metadata.toMap(),
    'displayName': displayName,
    'lastWorkspace': lastWorkspace.name,
    if (lastEducationContext != null)
      'lastEducationContext': lastEducationContext!.name,
    'accountStatus': accountStatus,
    if (avatarPath != null) 'avatarPath': avatarPath,
    if (bio != null) 'bio': bio,
  };
}
