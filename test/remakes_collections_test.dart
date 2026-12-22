import 'dart:async';

import 'package:dart_application/core/database/database_types.dart';
import 'package:dart_application/features/auth/application/session_controller.dart';
import 'package:dart_application/features/community/application/publication_providers.dart';
import 'package:dart_application/features/community/application/saved_providers.dart';
import 'package:dart_application/features/community/domain/publication.dart';
import 'package:dart_application/features/community/domain/saved_projects.dart';
import 'package:dart_application/features/community/presentation/recreate_button.dart';
import 'package:dart_application/features/community/presentation/save_controls.dart';
import 'package:dart_application/features/community/presentation/saved_screen.dart';
import 'package:dart_application/features/projects/domain/project_record.dart';
import 'package:dart_application/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'community_discovery_test.dart' show Repository, Cursor, confirmed, card;

final id = 'A' * 20;
final group = 'c' * 24;
final meta = {
  'schemaVersion': 1,
  'createdAt': DateTime.utc(2026),
  'updatedAt': DateTime.utc(2026),
  'revision': 1,
};
final bookmarkKey = DocumentKey.library(
  DatabaseCollection.bookmarks,
  id,
  LibraryPath('a'),
);
Bookmark bookmark([List<String> ids = const []]) => Bookmark.fromDocument(
  DatabaseDocument(bookmarkKey, {
    ...meta,
    'publicationId': id,
    'saveId': 'b' * 24,
    'collectionIds': ids,
  }, confirmed),
);

class Books extends Fake implements SavedProjectsRepository {
  final pages = <Completer<DatabasePage<String>>>[];
  final requests = <SavedPageRequest>[];
  Bookmark? saved;
  final groups = <SavedCollection>[];
  int calls = 0;
  @override
  Future<List<SavedCollection>> collections() async => groups;
  @override
  Future<Bookmark?> bookmark(String id) async => saved;
  @override
  Future<Publication?> activeCard(String id) async => card('Window garden');
  @override
  Future<DatabasePage<String>> page(SavedPageRequest request) {
    requests.add(request);
    pages.add(Completer());
    return pages.last.future;
  }

  void complete(List<String> ids, [DatabaseCursor? cursor]) =>
      pages.last.complete(
        DatabasePage(records: ids, metadata: confirmed, nextCursor: cursor),
      );
  @override
  Future<void> save(Publication project) async {
    calls++;
    saved = makeBookmark();
  }

  @override
  Future<void> unsave(Bookmark record) async {
    calls++;
    saved = null;
  }

  @override
  Future<void> create(String id, String name) async {
    groups.add(
      SavedCollection.fromDocument(
        DatabaseDocument(
          DocumentKey.library(
            DatabaseCollection.collections,
            id,
            LibraryPath('a'),
          ),
          {...meta, 'name': name, 'count': 0},
          confirmed,
        ),
      ),
    );
  }
}

Bookmark makeBookmark() => bookmark();

Future<Books> mount(
  WidgetTester t, {
  Widget? content,
  double width = 390,
  int? version = 1,
}) async {
  final books = Books();
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = Size(width, 1100);
  addTearDown(t.view.reset);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        activeSessionProvider.overrideWithValue(null),
        publicationRepositoryProvider.overrideWith((ref) async => Repository()),
        savedRepositoryProvider.overrideWith((ref) async => books),
        activeVersionProvider.overrideWith((ref, id) => Stream.value(version)),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: content == null ? const SavedScreen() : Scaffold(body: content),
      ),
    ),
  );
  await t.pump();
  await t.pump();
  return books;
}

void main() {
  test('private remake round trips pinned attribution and stays managed', () {
    final source = {
      'publicationId': id,
      'version': 2,
      'creatorName': 'Aina',
      'creatorId': 'a' * 64,
      'title': 'Old name',
    };
    final fields = {
      ...meta,
      'title': 'My changes',
      'description': 'A project',
      'ownerUid': 'a',
      'origin': 'remake',
      'progressStatus': 'not_started',
      'totalSteps': 2,
      'completedSteps': 0,
      'documentationEnabled': true,
      'structureVersion': 2,
      'structureCount': 4,
      'structureHasChecks': false,
      'source': source,
    };
    final key = DocumentKey(DatabaseCollection.projects, 'a~remake-abc');
    final project = ProjectRecord.fromMap(key, fields);
    expect(project.source!.version, 2);
    expect(project.source!.title, 'Old name');
    expect(project.canEdit, isTrue);
    expect(project.isStandaloneDraft, isFalse);
    expect(project.toMap(), fields);
    expect(
      () => RemakeSource.fromMap({...source, 'version': 0}),
      throwsA(isA<DatabaseFailure>()),
    );
    expect(
      () => RemakeSource.fromMap({...source, 'ownerUid': 'x'}),
      throwsA(isA<DatabaseFailure>()),
    );
    expect(
      ProjectRecord.fromMap(key, {...fields, 'source': null}).canManage,
      isFalse,
    );
  });
  test(
    'saved paths and continuation shapes isolate owners and collections',
    () {
      DatabaseQuery listing(String uid, String collection) => DatabaseQuery(
        DatabaseCollection.items,
        libraryPath: LibraryPath(uid, collectionId: collection),
        limit: 12,
      );
      final a = listing('a', group);
      expect(a.keyFor(id).path, 'users/a/collections/$group/items/$id');
      expect(a.sameShape(listing('b', group)), isFalse);
      expect(a.sameShape(listing('a', 'd' * 24)), isFalse);
      expect(a.sameShape(listing('a', group)), isTrue);
      expect(bookmarkKey.path, 'users/a/bookmarks/$id');
      expect(
        () => DatabaseQuery(DatabaseCollection.bookmarks, limit: 1),
        throwsA(isA<DatabaseFailure>()),
      );
      expect(
        () => DatabaseQuery(
          DatabaseCollection.bookmarks,
          limit: 13,
          libraryPath: LibraryPath('b'),
        ),
        throwsA(isA<DatabaseFailure>()),
      );
      expect(
        () => DatabaseQuery(
          DatabaseCollection.collections,
          limit: 31,
          libraryPath: LibraryPath('b'),
        ),
        throwsA(isA<DatabaseFailure>()),
      );
      expect(
        () => LibraryPath('a', collectionId: '../../b'),
        throwsA(isA<DatabaseFailure>()),
      );
    },
  );
  test('duplicate membership and invalid ids fail typed decoding', () {
    expect(bookmark([group]).collectionIds, {group});
    expect(() => bookmark([group, group]), throwsA(isA<DatabaseFailure>()));
    expect(() => bookmark(['other']), throwsA(isA<DatabaseFailure>()));
  });
  testWidgets('saved loading, failed read, refresh and empty state', (t) async {
    final books = await mount(t);
    expect(find.text('Loading saved projects'), findsOneWidget);
    books.pages.last.completeError(
      const DatabaseFailure(DatabaseIssue.unavailable),
    );
    await t.pumpAndSettle();
    expect(find.text('Could not load saved projects.'), findsOneWidget);
    await t.tap(find.byTooltip('Refresh saved projects'));
    await t.pump();
    await t.pump();
    books.complete([]);
    await t.pumpAndSettle();
    expect(find.text('No saved projects yet'), findsOneWidget);
  });
  for (final width in [360.0, 1280.0]) {
    testWidgets(
      'saved card at $width with bounded forward and back navigation',
      (t) async {
        final books = await mount(t, width: width);
        books.saved = bookmark();
        final cursor = Cursor();
        books.complete([id], cursor);
        await t.pumpAndSettle();
        expect(find.text('Window garden'), findsOneWidget);
        await t.tap(find.text('Next page'));
        await t.pump();
        expect(books.requests.last.after, same(cursor));
        books.complete([]);
        await t.pumpAndSettle();
        await t.tap(find.text('Previous page'));
        await t.pump();
        expect(books.requests.last.after, isNull);
        books.complete([id]);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      },
    );
  }
  testWidgets('revocation removes title, preserves private removal action', (
    t,
  ) async {
    final books = await mount(t, version: null);
    books.saved = bookmark();
    books.complete([id]);
    await t.pumpAndSettle();
    expect(find.text('Publication unavailable'), findsOneWidget);
    expect(find.text('Window garden'), findsNothing);
    await t.tap(find.text('Unsave'));
    await t.pump();
    expect(books.saved, isNull);
  });
  testWidgets('Save and Unsave reflect confirmed repository changes', (
    t,
  ) async {
    final books = await mount(t, content: SaveButton(card(id)));
    await t.pumpAndSettle();
    await t.tap(find.text('Save'));
    await t.pumpAndSettle();
    expect(find.text('Unsave'), findsOneWidget);
    await t.tap(find.text('Unsave'));
    await t.pumpAndSettle();
    expect(books.calls, 2);
    expect(find.text('Save'), findsOneWidget);
  });
  testWidgets('private copy requires confirmation and states progress reset', (
    t,
  ) async {
    await mount(t, content: RecreateButton(card('Window garden')));
    await t.tap(find.text('Recreate'));
    await t.pumpAndSettle();
    expect(find.textContaining('Maya Tan (version 1)'), findsOneWidget);
    expect(find.textContaining('progress starts at zero'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    expect(find.text('Continue'), findsNothing);
  });
}
