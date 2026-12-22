import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dart_application/core/database/database_types.dart';
import 'package:dart_application/features/auth/application/session_controller.dart';
import 'package:dart_application/features/community/application/publication_providers.dart';
import 'package:dart_application/features/community/data/firestore_publications.dart';
import 'package:dart_application/features/community/domain/publication.dart';
import 'package:dart_application/features/community/presentation/discovery.dart';
import 'package:dart_application/features/community/presentation/publication_card.dart';
import 'package:dart_application/features/community/presentation/tutorial_body.dart';
import 'package:dart_application/features/community/presentation/publication_controls.dart';
import 'package:dart_application/features/projects/domain/project_record.dart';
import 'package:dart_application/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const confirmed = DatabaseMetadata(isFromCache: false, hasPendingWrites: false);

class Cursor implements DatabaseCursor {}

Publication card(String title) => Publication.fromMap(title, {
  'title': title,
  'creatorDisplayName': 'Maya Tan',
  'creatorId': 'synthetic-id',
  'categoryId': 'Garden',
  'difficulty': 'Easy',
  'status': 'published',
  'origin': 'original',
  'schemaVersion': 1,
  'synthetic': true,
  'stepCount': 1,
  'version': 1,
});
final tutorial = PublishedTutorial.fromMap(card('Tin planter'), {
  'description': 'A new home for herbs.',
  'rows': [
    {'kind': 'material', 'name': 'Tin', 'quantity': 1, 'unit': 'piece'},
    {'kind': 'tool', 'name': 'Brush'},
    {
      'kind': 'step',
      'title': 'Paint the pot',
      'instruction': 'Let it dry.',
      'isRequired': true,
    },
  ],
});

class Repository extends Fake implements PublicationRepository {
  PublicationStatus current = (status: 'draft', version: 0, revision: 0);
  final requests = <String>[];
  @override
  Future<PublicationStatus> status(PublicationSource source) async => current;

  @override
  Future<PublicationPreview> preview(
    PublicationSource source,
    PublicationSelection selection,
  ) async => (
    tutorial: tutorial,
    cover: await photo(tutorial.project.photo(PhotoSlot.cover)),
    result: await photo(tutorial.project.photo(PhotoSlot.result)),
    digest: 'synthetic',
    revision: 0,
    selection: selection,
  );

  @override
  Future<PublicationStatus> publish(
    PublicationSource source,
    PublicationPreview preview,
    String requestId,
  ) async {
    requests.add(requestId);
    if (requests.length == 1) {
      throw const DatabaseFailure(DatabaseIssue.unavailable);
    }
    return current = (status: 'published', version: 1, revision: 1);
  }

  @override
  Future<PublicationStatus> archive(
    PublicationSource source,
    int revision,
    String requestId,
  ) async {
    requests.add(requestId);
    return current = (status: 'archived', version: 1, revision: 2);
  }

  final pages = <Completer<DatabasePage<Publication>>>[];
  final details = <Completer<PublishedTutorial?>>[];
  final queries = <DiscoveryQuery>[];
  final cursors = <DatabaseCursor?>[];
  int photoAttempts = 0;
  bool interruptPhoto = false;
  @override
  Future<DatabasePage<Publication>> page({
    DiscoveryQuery query = recentProjects,
    DatabaseCursor? after,
  }) {
    queries.add(query);
    cursors.add(after);
    final result = Completer<DatabasePage<Publication>>();
    pages.add(result);
    return result.future;
  }

  @override
  Future<PublishedTutorial?> detail(String id) {
    final result = Completer<PublishedTutorial?>();
    details.add(result);
    return result.future;
  }

  @override
  Future<Uint8List> photo(PhotoKey key) async {
    photoAttempts++;
    if (interruptPhoto) {
      interruptPhoto = false;
      throw const DatabaseFailure(DatabaseIssue.unavailable);
    }
    return base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
    );
  }

  void complete(List<String> titles, {DatabaseCursor? next}) =>
      pages.last.complete(
        DatabasePage(
          records: titles.map(card).toList(),
          metadata: confirmed,
          nextCursor: next,
        ),
      );
}

Future<Repository> mount(
  WidgetTester tester,
  Widget widget, {
  double width = 390,
  double scale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 1050);
  addTearDown(tester.view.reset);
  final repo = Repository();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        activeSessionProvider.overrideWithValue(null),
        publicationRepositoryProvider.overrideWith((ref) async => repo),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: Scaffold(body: widget),
      ),
    ),
  );
  await tester.pump();
  return repo;
}

void main() {
  const synthetic = bool.fromEnvironment('UPCYCLE_PUBLICATION_FIXTURES');
  testWidgets(
    synthetic
        ? 'Synthetic preview, confirmations, retry identity and archive'
        : 'Default publication controls stay disabled',
    (tester) async {
      final project = ProjectRecord.fromMap(
        DocumentKey(DatabaseCollection.projects, 'owner~demo'),
        {
          'ownerUid': 'owner',
          'title': 'Tin planter',
          'description': 'A new home for herbs.',
          'schemaVersion': 1,
          'revision': 1,
          'createdAt': DateTime.utc(2026),
          'updatedAt': DateTime.utc(2026),
          'progressStatus': 'completed',
          'origin': 'original',
          'totalSteps': 1,
          'completedSteps': 1,
          'structureVersion': 2,
          'structureCount': 2,
          'structureHasChecks': true,
          'documentationEnabled': true,
        },
      );
      final repo = await mount(
        tester,
        ListView(
          children: [PublicationControls(project: project, reload: () {})],
        ),
      );
      await tester.pumpAndSettle();
      if (!synthetic) {
        expect(
          find.textContaining('Community publishing is unavailable'),
          findsOneWidget,
        );
        expect(find.text('Preview publication'), findsNothing);
        return;
      }
      Future<void> tap(String label) async {
        final target = switch (label) {
          'Category' => find.byType(DropdownButtonFormField<String>).first,
          'Difficulty' => find.byType(DropdownButtonFormField<String>).last,
          _ => find.text(label).last,
        };
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      for (final label in [
        'Category',
        'Garden',
        'Difficulty',
        'Easy',
        'Include the project cover',
        'Include the final-result photo',
        'Preview publication',
      ]) {
        await tap(label);
      }
      expect(find.text('Paint the pot'), findsOneWidget);
      expect(find.byType(Image), findsNWidgets(2));
      await tap('Publish preview');
      await tap('Cancel');
      expect(repo.requests, isEmpty);
      await tap('Publish preview');
      await tap('Publish');
      expect(find.textContaining('Could not confirm'), findsOneWidget);
      await tap('Publish preview');
      await tap('Publish');
      expect(repo.requests, hasLength(2));
      expect(repo.requests.toSet(), hasLength(1));
      await tap('Archive publication');
      await tap('Archive');
      expect(repo.requests.toSet(), hasLength(2));
      expect(find.textContaining('archived'), findsOneWidget);
    },
  );
  test(
    'Only active bounded queries, normalized prefix and supported sort combinations',
    () {
      expect(
        () => DatabaseQuery(DatabaseCollection.publications),
        throwsA(isA<DatabaseFailure>()),
      );
      final recent = publicationQuery(recentProjects);
      expect(recent.limit, 12);
      expect(recent.filters.single.value, 'published');
      expect(recent.orderBy.single, (
        field: DatabaseField.publishedAt,
        descending: true,
      ));
      expect(
        () => DatabaseQuery(
          DatabaseCollection.publications,
          filters: recent.filters,
          limit: 25,
        ),
        throwsA(isA<DatabaseFailure>()),
      );
      final query = publicationQuery((
        prefix: ' TIN 🌱 ',
        category: 'Garden',
        difficulty: 'Easy',
        alphabetical: false,
      ));
      expect(query.filters.map((f) => f.value), [
        'published',
        'Garden',
        'Easy',
        'tin 🌱',
        'tin 🌲',
      ]);
      expect(query.orderBy.single, (
        field: DatabaseField.titleKey,
        descending: false,
      ));
      expect(
        () => publicationQuery((
          prefix: 'a' * 81,
          category: null,
          difficulty: null,
          alphabetical: false,
        )),
        throwsA(isA<DatabaseFailure>()),
      );
      expect(
        () => publicationQuery((
          prefix: '',
          category: 'bad',
          difficulty: null,
          alphabetical: false,
        )),
        throwsA(isA<DatabaseFailure>()),
      );
    },
  );

  testWidgets(
    'Debounced search, stale responses, clear, sort, category and difficulty reset',
    (tester) async {
      final repo = await mount(tester, const DiscoveryView(), width: 1200);
      await tester.enterText(find.byType(TextField), 'TIN');
      await tester.pump(const Duration(milliseconds: 250));
      expect(repo.pages, hasLength(1));
      await tester.pump(const Duration(milliseconds: 150));
      await tester.pump();
      expect(repo.queries.last.prefix, 'TIN');
      expect(find.text('Loading community projects'), findsOneWidget);
      repo.complete([]);
      repo.pages.first.complete(
        DatabasePage(records: [card('Outdated')], metadata: confirmed),
      );
      await tester.pumpAndSettle();
      expect(find.text('No projects found'), findsOneWidget);
      expect(find.text('Outdated'), findsNothing);
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pump();
      expect(repo.queries.last, recentProjects);
      repo.complete(['Planter']);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Garden'));
      await tester.pump();
      expect(repo.queries.last.category, 'Garden');
      repo.complete(['Planter']);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Any level'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Easy').last);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(repo.queries.last.difficulty, 'Easy');
      repo.complete(['Planter']);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Newest'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Title A–Z'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump();
      expect(repo.queries.last.alphabetical, isTrue);
      repo.complete([]);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clear filters'));
      await tester.pump();
      expect(repo.queries.last, recentProjects);
      expect(repo.cursors.every((c) => c == null), isTrue);
      repo.complete(['Planter']);
      await tester.pumpAndSettle();
    },
  );
  testWidgets('retrying a failed thumbnail leaves the confirmed page intact', (
    tester,
  ) async {
    final repo = await mount(tester, const DiscoveryView());
    repo.interruptPhoto = true;
    repo.complete(['Planter']);
    await tester.pumpAndSettle();
    final retry = find.byTooltip('Retry Project cover for Planter');
    expect(tester.getSize(retry).shortestSide, greaterThanOrEqualTo(48));
    await tester.tap(retry);
    await tester.pumpAndSettle();
    expect(retry, findsNothing);
    expect(repo.photoAttempts, 2);
    expect(repo.pages, hasLength(1));
    expect(
      find.bySemanticsLabel(RegExp('Project cover for Planter')),
      findsWidgets,
    );
  });
  testWidgets('denied next page clears prior cards and cursor before retry', (
    tester,
  ) async {
    final repo = await mount(tester, const DiscoveryView());
    repo.complete(['Planter'], next: Cursor());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Load more'));
    await tester.pump();
    repo.pages.last.completeError(
      const DatabaseFailure(DatabaseIssue.permissionDenied),
    );
    await tester.pumpAndSettle();
    expect(find.text('Planter'), findsNothing);
    expect(find.textContaining('Access has changed'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.pump();
    expect(repo.cursors.last, isNull);
    repo.complete([]);
    await tester.pumpAndSettle();
    expect(find.text('No published projects yet'), findsOneWidget);
  });
  for (final home in [true, false]) {
    testWidgets(
      'Discovery home=$home loading, failure, empty, retry, pagination and refreshed first page',
      (tester) async {
        final repo = await mount(tester, DiscoveryView(home: home));
        expect(find.text('Loading community projects'), findsOneWidget);
        repo.pages.last.completeError(Exception());
        await tester.pumpAndSettle();
        await tester.tap(find.text('Retry'));
        await tester.pump();
        repo.complete([]);
        await tester.pumpAndSettle();
        expect(find.text('No published projects yet'), findsOneWidget);
        await tester.tap(find.byTooltip('Refresh projects'));
        await tester.pump();
        final cursor = Cursor();
        repo.complete(['Planter'], next: cursor);
        await tester.pumpAndSettle();
        expect(find.text('By Maya Tan'), findsOneWidget);
        expect(
          find.bySemanticsLabel(RegExp('Project cover for Planter')),
          findsWidgets,
        );
        await tester.tap(find.text('Load more'));
        await tester.pump();
        expect(repo.cursors.last, same(cursor));
        expect(find.text('Loading more projects'), findsOneWidget);
        repo.pages.last.completeError(Exception());
        await tester.pumpAndSettle();
        expect(find.textContaining('Could not load more'), findsOneWidget);
        expect(find.text('Planter'), findsOneWidget);
        await tester.tap(find.text('Retry loading more'));
        await tester.pump();
        expect(repo.cursors.last, same(cursor));
        repo.complete(['Planter', 'Vase']);
        await tester.pumpAndSettle();
        expect(find.text('Planter'), findsOneWidget);
        expect(find.text('Vase'), findsOneWidget);
        expect(find.text('Load more'), findsNothing);
        await tester.tap(find.byTooltip('Refresh projects'));
        await tester.pump();
        expect(repo.cursors.last, isNull);
        repo.complete([]);
        await tester.pumpAndSettle();
        expect(find.text('Planter'), findsNothing);
      },
    );
  }
  for (final (width, scale, count) in [
    (320.0, 2.0, 1),
    (700.0, 1.0, 2),
    (1280.0, 1.0, 3),
  ]) {
    testWidgets('Responsive cards $width at $scale', (tester) async {
      final repo = await mount(
        tester,
        const DiscoveryView(),
        width: width,
        scale: scale,
      );
      repo.complete(['Tin planter ' * 10, 'Tote', 'Desk tray']);
      await tester.pumpAndSettle();
      final cards = find.byType(PublicationCard);
      final y = tester.getTopLeft(cards.first).dy;
      expect(
        cards.evaluate().where(
          (el) => tester.getTopLeft(find.byWidget(el.widget)).dy == y,
        ),
        hasLength(count),
      );
      expect(tester.takeException(), isNull);
    });
  }
  for (final (width, scale, columns) in [
    (390.0, 1.0, false),
    (768.0, 1.0, false),
    (1200.0, 1.0, true),
    (1200.0, 2.0, false),
  ]) {
    testWidgets('tutorial heading order and reflow at $width x $scale', (
      tester,
    ) async {
      await mount(
        tester,
        SingleChildScrollView(child: TutorialBody(tutorial: tutorial)),
        width: width,
        scale: scale,
      );
      await tester.pumpAndSettle();
      final left = tester.getTopLeft(find.text('Tin planter'));
      final supplies = tester.getTopLeft(find.text('Materials'));
      expect(supplies.dx > left.dx + width / 3, columns);
      if (!columns) {
        expect(
          tester.getTopLeft(find.text('Final result')).dy,
          greaterThan(tester.getTopLeft(find.text('Paint the pot')).dy),
        );
      }
      expect(
        find.bySemanticsLabel('Step 1 of 1. Paint the pot'),
        findsOneWidget,
      );
      expect(
        tester.getSemantics(find.text('Materials')).flagsCollection.isHeader,
        isTrue,
      );
      expect(tester.takeException(), isNull);
    });
  }
  for (final width in [320.0, 1200.0]) {
    testWidgets(
      'Detail states, real image widgets and ordered instructions at $width',
      (tester) async {
        final repo = await mount(
          tester,
          const PublicationScreen('item'),
          width: width,
          scale: width < 500 ? 2 : 1,
        );
        expect(find.text('Loading tutorial'), findsOneWidget);
        repo.details.last.completeError(Exception());
        await tester.pumpAndSettle();
        await tester.tap(find.text('Retry'));
        await tester.pump();
        repo.details.last.complete(null);
        await tester.pumpAndSettle();
        expect(find.text('Tutorial unavailable'), findsOneWidget);
        await tester.tap(find.byTooltip('Refresh tutorial'));
        await tester.pump();
        repo.details.last.complete(tutorial);
        await tester.pumpAndSettle();
        expect(find.byType(Image), findsNWidgets(2));
        for (final label in [
          'By Maya Tan',
          'Final result',
          'Materials',
          'Brush',
          'Paint the pot',
        ]) {
          expect(find.text(label), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
}
