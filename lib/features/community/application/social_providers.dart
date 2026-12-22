import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_types.dart';
import '../../notifications/domain/preferences.dart';
import '../data/firestore_publications.dart';
import '../domain/publication.dart';
import '../domain/social.dart';
import 'publication_providers.dart';

final socialRepositoryProvider = FutureProvider.autoDispose<SocialRepository>((
  ref,
) async {
  final repo = await ref.watch(publicationRepositoryProvider.future);
  if (repo is! FirestorePublications) {
    throw const DatabaseFailure(DatabaseIssue.accountChanged);
  }
  return repo.social;
}, retry: (_, _) => null);

final sequenceProvider = StreamProvider.autoDispose.family<int?, SocialTarget>((
  ref,
  target,
) {
  final repo = ref.watch(socialRepositoryProvider).asData?.value;
  return repo == null ? const Stream.empty() : repo.changes(target);
}, retry: (_, _) => null);

final socialStateProvider = FutureProvider.autoDispose
    .family<SocialState, SocialTarget>((ref, target) async {
      final sequence = ref.watch(sequenceProvider(target));
      if (sequence.hasError) {
        throw const DatabaseFailure(DatabaseIssue.unavailable);
      }
      return (await ref.watch(socialRepositoryProvider.future)).summary(target);
    }, retry: (_, _) => null);

typedef ThreadRequest = ({SocialTarget target, String? after});
final discussionProvider = FutureProvider.autoDispose
    .family<SocialPage<CommunityComment>, ThreadRequest>((ref, key) async {
      final sequence = ref.watch(sequenceProvider(key.target));
      if (sequence.hasError || sequence.hasValue && sequence.value == null) {
        throw const DatabaseFailure(DatabaseIssue.unavailable);
      }
      return (await ref.watch(
        socialRepositoryProvider.future,
      )).discussion(key.target, key.after);
    }, retry: (_, _) => null);

typedef PortfolioRequest = ({String creatorId, DatabaseCursor? after});
final portfolioProvider = FutureProvider.autoDispose
    .family<DatabasePage<Publication>, PortfolioRequest>(
      (ref, key) async => (await ref.watch(
        socialRepositoryProvider.future,
      )).portfolio(key.creatorId, key.after),
      retry: (_, _) => null,
    );
final followingProvider = FutureProvider.autoDispose
    .family<SocialPage<FollowedCreator>, String?>(
      (ref, after) async =>
          (await ref.watch(socialRepositoryProvider.future)).following(after),
      retry: (_, _) => null,
    );
final noticePreferencesProvider =
    FutureProvider.autoDispose<NotificationPreferences>(
      (ref) async =>
          (await ref.watch(socialRepositoryProvider.future)).preferences(),
      retry: (_, _) => null,
    );

final inboxProvider = FutureProvider.autoDispose
    .family<SocialPage<CommunityEvent>, String?>(
      (ref, after) async =>
          (await ref.watch(socialRepositoryProvider.future)).inbox(after),
      retry: (_, _) => null,
    );

final reviewerProvider = FutureProvider.autoDispose<bool>(
  (ref) async => (await ref.watch(socialRepositoryProvider.future)).canReview(),
  retry: (_, _) => null,
);
typedef CaseRequest = ({bool history, String? after});
final casesProvider = FutureProvider.autoDispose
    .family<SocialPage<ReviewCase>, CaseRequest>(
      (ref, req) async => (await ref.watch(
        socialRepositoryProvider.future,
      )).cases(req.history, req.after),
      retry: (_, _) => null,
    );

String socialError(Object error) {
  if (error is DatabaseFailure) {
    if (error.issue == DatabaseIssue.conflict) {
      return 'This changed. Refresh and try again.';
    }
    if (error.issue == DatabaseIssue.permissionDenied) {
      return 'You do not have access to this action.';
    }
    if (error.issue == DatabaseIssue.notFound) {
      return 'This item is no longer available.';
    }
    return switch (error.reason) {
      'comment' =>
        'Use 1–500 characters. Leave out links, contact details and private paths.',
      'name' => 'Check your public display name before interacting.',
      'note' => 'Use 1–240 characters without links or personal details.',
      'duplicate' => 'You already posted this comment.',
      _ => 'Could not confirm the change. Refresh and try again.',
    };
  }
  return 'Could not complete the request. Try again.';
}
