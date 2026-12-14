import '../../../core/errors/app_failure.dart';
import '../../profile/domain/user_record.dart';
import '../../workspace/domain/workspace_access.dart';

export '../../workspace/domain/workspace_access.dart' show EducationContext;

const communityMemberLabel = 'Community member';

/// Identity and capabilities supplied by the session source.
final class AppSession {
  AppSession({
    required this.accountId,
    this.displayName = communityMemberLabel,
    this.email = '',
    this.emailVerified = false,
    this.profile,
    Set<EducationContext> educationAccess = const {},
  }) : educationAccess = Set.unmodifiable(educationAccess);

  final String accountId;
  final String displayName;
  final String email;
  final bool emailVerified;
  final UserRecord? profile;
  final Set<EducationContext> educationAccess;

  bool canAccess(EducationContext context) => educationAccess.contains(context);

  AppSession copyWith({bool? emailVerified, UserRecord? profile}) => AppSession(
    accountId: accountId,
    displayName: profile?.displayName ?? displayName,
    email: email,
    emailVerified: emailVerified ?? this.emailVerified,
    profile: profile ?? this.profile,
    educationAccess: educationAccess,
  );
}

enum AuthIssue {
  invalidEmail,
  invalidCredentials,
  weakPassword,
  emailInUse,
  deletedDemoAccount,
  unavailable,
  tooManyRequests,
  sessionChanged,
  identityUnavailable,
  unexpected,
}

final class AuthFailure extends AppFailure {
  const AuthFailure(this.issue);

  final AuthIssue issue;

  String get message => switch (issue) {
    AuthIssue.invalidEmail => 'Enter a valid email address.',
    AuthIssue.invalidCredentials => 'The email or password is incorrect.',
    AuthIssue.weakPassword => 'Use at least 6 characters.',
    AuthIssue.emailInUse =>
      'This email is already registered. Sign in or reset your password.',
    AuthIssue.deletedDemoAccount =>
      'This account was deleted. Register to create a new one.',
    AuthIssue.unavailable =>
      'Authentication is unavailable. Check your connection and try again.',
    AuthIssue.tooManyRequests =>
      'Too many attempts. Wait a moment and try again.',
    AuthIssue.sessionChanged => 'Your session changed. Sign in again.',
    AuthIssue.identityUnavailable =>
      'Your account details could not be loaded. Try again.',
    AuthIssue.unexpected =>
      'The authentication request could not be completed. Try again.',
  };
}

abstract interface class SessionRepository {
  Stream<String?> watchAccountId();

  Future<AppSession> restore(String accountId);

  Future<void> signIn({required String email, required String password});

  Future<void> register({
    required String name,
    required String email,
    required String password,
  });

  Future<void> signOut();

  Future<void> sendPasswordReset(String email);

  Future<void> sendAccountPasswordReset(String accountId, String password);

  Future<void> sendVerification(String accountId);

  Future<bool> checkEmailVerified(String accountId);
}
