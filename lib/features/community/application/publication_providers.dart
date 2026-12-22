import 'dart:typed_data';

import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_configuration.dart';
import '../../../core/database/database_providers.dart';
import '../../../core/database/database_types.dart';
import '../../../core/firebase/firebase_services.dart';
import '../../../core/firebase/trusted_callable.dart';
import '../../auth/application/session_controller.dart';
import '../../demo/demo_publications.dart';
import '../../projects/application/private_project_providers.dart';
import '../data/firestore_publications.dart';
import '../domain/publication.dart';

final publicationRepositoryProvider =
    FutureProvider.autoDispose<PublicationRepository>((ref) async {
      if (publicDemo) return DemoPublications();
      final uid = ref.watch(activeSessionProvider)?.accountId;
      final scope = ref.watch(databaseAccountScopeProvider);
      final services = ref.watch(firebaseServicesProvider).asData?.value;
      final config = services?.configuration;
      if (services == null ||
          config == null ||
          scope == null ||
          scope.uid != uid) {
        throw const DatabaseFailure(DatabaseIssue.accountChanged);
      }
      final database = await ref.watch(databaseHelperProvider.future);
      return FirestorePublications(
        database,
        scope,
        TrustedCallable(
          services.auth,
          config,
          LocalCommand.communityPublication,
        ),
      );
    }, retry: (_, _) => null);

/// One listener per visible publication, shared across card and detail.
/// An empty server result revokes the entire version, including its images.
final activeVersionProvider = StreamProvider.autoDispose.family<int?, String>((
  ref,
  id,
) {
  if (publicDemo) return const Stream.empty();
  final repo = ref.watch(publicationRepositoryProvider).asData?.value;
  if (repo is! FirestorePublications) return const Stream.empty();
  if (ref.watch(authActionsProvider)) return Stream.value(null);
  return repo.activeVersion(id);
}, retry: (_, _) => null);

bool visiblePublication(WidgetRef ref, Publication project) {
  final live = activeVersionProvider(project.id);
  ref.listen(live, (before, next) {
    final version = next.asData?.value;
    if (version == null || version == project.version) return;
    ref.invalidate(publicationDetailProvider(project.id));
    ref.invalidate(discoveryProvider);
  });
  final version = ref.watch(live);
  if (version.hasError) return false;
  return !version.hasValue || version.asData?.value == project.version;
}

final recreateProvider = Provider.autoDispose((ref) {
  final uid = ref.watch(activeSessionProvider)?.accountId;
  return (Publication publication) async {
    final repository = await ref.read(publicationRepositoryProvider.future);
    if (uid == null || !ref.mounted || repository is! RemakeRepository) {
      throw const DatabaseFailure(DatabaseIssue.accountChanged);
    }
    final id = await (repository as RemakeRepository).recreate(publication);
    if (!ref.mounted) throw const DatabaseFailure(DatabaseIssue.accountChanged);
    ref.invalidate(privateProjectsProvider(uid));
    ref.invalidate(privateProjectProvider((uid: uid, id: id)));
    return id;
  };
});

final publicationDetailProvider = FutureProvider.autoDispose
    .family<PublishedTutorial?, String>((ref, id) async {
      final repository = await ref.watch(publicationRepositoryProvider.future);
      return repository.detail(id).timeout(const Duration(seconds: 20));
    }, retry: (_, _) => null);

final publicationPhotoProvider = FutureProvider.autoDispose
    .family<Uint8List, PhotoKey>((ref, key) async {
      final repository = await ref.watch(publicationRepositoryProvider.future);
      return repository.photo(key).timeout(const Duration(seconds: 20));
    }, retry: (_, _) => null);

// No bytes survive in the shared decoded-image cache after the last
// authorized widget releases them, including previews and private inputs.
final scopedImageProvider = Provider.autoDispose.family<MemoryImage, Uint8List>(
  (ref, bytes) {
    final image = MemoryImage(bytes);
    ref.onDispose(image.evict);
    return image;
  },
);

final publicationStatusProvider = FutureProvider.autoDispose
    .family<PublicationStatus, PublicationSource>((ref, source) async {
      final repository = await ref.watch(publicationRepositoryProvider.future);
      return repository.status(source);
    }, retry: (_, _) => null);

final discoveryProvider = AsyncNotifierProvider.autoDispose
    .family<Discovery, DiscoveryPage, ({bool home, DiscoveryQuery query})>(
      Discovery.new,
      retry: (_, _) => null,
    );

bool discoveryAccessLost(Object error) =>
    error is DatabaseFailure &&
    const {
      DatabaseIssue.permissionDenied,
      DatabaseIssue.unauthenticated,
      DatabaseIssue.accountChanged,
    }.contains(error.issue);

class DiscoveryPage {
  const DiscoveryPage(
    this.cards,
    this.cursor, {
    this.loading = false,
    this.failed = false,
  });
  final List<Publication> cards;
  final DatabaseCursor? cursor;
  final bool loading, failed;
}

class Discovery extends AsyncNotifier<DiscoveryPage> {
  Discovery(this.request);
  final ({bool home, DiscoveryQuery query}) request;

  @override
  Future<DiscoveryPage> build() async {
    final repository = await ref.watch(publicationRepositoryProvider.future);
    final page = await repository
        .page(query: request.query)
        .timeout(const Duration(seconds: 15));
    return DiscoveryPage(page.records, page.nextCursor);
  }

  Future<void> more() async {
    final previous = state.asData?.value;
    if (previous == null || previous.cursor == null || previous.loading) return;
    final pending = DiscoveryPage(
      previous.cards,
      previous.cursor,
      loading: true,
    );
    state = AsyncData(pending);
    try {
      final repository = await ref.read(publicationRepositoryProvider.future);
      final page = await repository
          .page(query: request.query, after: previous.cursor)
          .timeout(const Duration(seconds: 15));
      if (!ref.mounted || !identical(state.asData?.value, pending)) return;
      final unique = {
        for (final item in [...previous.cards, ...page.records]) item.id: item,
      };
      state = AsyncData(DiscoveryPage(unique.values.toList(), page.nextCursor));
    } on Object catch (error, stack) {
      if (ref.mounted && identical(state.asData?.value, pending)) {
        // A retryable transport error may keep the confirmed page. A denial
        // must remove prior results and any outstanding cursor immediately.
        if (discoveryAccessLost(error)) {
          state = AsyncError(error, stack);
          return;
        }
        state = AsyncData(
          DiscoveryPage(previous.cards, previous.cursor, failed: true),
        );
      }
    }
  }
}
