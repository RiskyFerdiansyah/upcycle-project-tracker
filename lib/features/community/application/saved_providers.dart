import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/database_types.dart';
import '../data/firestore_publications.dart';
import '../domain/publication.dart';
import '../domain/saved_projects.dart';
import 'publication_providers.dart';

final savedRepositoryProvider =
    FutureProvider.autoDispose<SavedProjectsRepository>((ref) async {
      final repo = await ref.watch(publicationRepositoryProvider.future);
      if (repo is! FirestorePublications) {
        throw const DatabaseFailure(DatabaseIssue.permissionDenied);
      }
      return repo.savedProjects;
    }, retry: (_, _) => null);

final bookmarkProvider = FutureProvider.autoDispose.family<Bookmark?, String>(
  (ref, id) async =>
      (await ref.watch(savedRepositoryProvider.future)).bookmark(id),
  retry: (_, _) => null,
);

final collectionsProvider = FutureProvider.autoDispose<List<SavedCollection>>(
  (ref) async =>
      (await ref.watch(savedRepositoryProvider.future)).collections(),
  retry: (_, _) => null,
);

final savedPageProvider = FutureProvider.autoDispose
    .family<DatabasePage<String>, SavedPageRequest>(
      (ref, request) async =>
          (await ref.watch(savedRepositoryProvider.future)).page(request),
      retry: (_, _) => null,
    );

final savedCardProvider = FutureProvider.autoDispose
    .family<Publication?, String>((ref, id) async {
      final live = ref.watch(activeVersionProvider(id));
      if (live.hasError || (live.hasValue && (live.value ?? 0) == 0)) {
        return null;
      }
      final card = await (await ref.watch(
        savedRepositoryProvider.future,
      )).activeCard(id);
      return live.hasValue && live.value != card?.version ? null : card;
    }, retry: (_, _) => null);

final libraryActionsProvider = Provider.autoDispose(
  (ref) => LibraryActions(ref, ref.watch(savedRepositoryProvider.future)),
);

final class LibraryActions {
  LibraryActions(this._ref, this._repository);
  final Ref _ref;
  final Future<SavedProjectsRepository> _repository;

  Future<void> run(
    Future<void> Function(SavedProjectsRepository) operation, {
    String? id,
  }) async {
    try {
      final repository = await _repository;
      if (!_ref.mounted) {
        throw const DatabaseFailure(DatabaseIssue.accountChanged);
      }
      await operation(repository);
    } finally {
      if (_ref.mounted) {
        _ref.invalidate(collectionsProvider);
        _ref.invalidate(savedPageProvider);
        if (id != null) {
          _ref.invalidate(bookmarkProvider(id));
        } else {
          _ref.invalidate(bookmarkProvider);
        }
      }
    }
  }
}

String libraryError(Object error) {
  if (error is DatabaseFailure) {
    if (error.issue == DatabaseIssue.conflict) {
      return 'Your saved projects changed. Review them and try again.';
    }
    return switch (error.reason) {
      'unavailable' => 'This version is no longer available.',
      'name-taken' => 'You already have a collection with this name.',
      'name' => 'Enter a collection name of 1 to 60 characters.',
      'collection-limit' => 'You can have up to 30 collections.',
      'item-limit' => 'This collection has reached 200 projects.',
      _ => 'Could not confirm the change. Refresh and try again.',
    };
  }
  return 'Could not update your saved projects. Try again.';
}
