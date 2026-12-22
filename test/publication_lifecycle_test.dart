import 'dart:async';
import 'dart:typed_data';

import 'package:dart_application/core/database/database_providers.dart';
import 'package:dart_application/core/database/database_types.dart';
import 'package:dart_application/features/community/data/firestore_publications.dart';
import 'package:dart_application/core/firebase/firebase_environment.dart';
import 'package:dart_application/features/community/application/input_providers.dart';
import 'package:dart_application/features/community/application/publication_providers.dart';
import 'package:dart_application/features/community/data/prepare_photo.dart';
import 'package:dart_application/features/community/domain/publication.dart';
import 'package:dart_application/features/community/domain/publication_inputs.dart';
import 'package:dart_application/features/community/presentation/publication_card.dart';
import 'package:dart_application/features/community/presentation/publication_controls.dart';
import 'package:dart_application/features/projects/domain/project_record.dart';
import 'package:dart_application/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import 'community_discovery_test.dart' show Repository, tutorial;

const source = (projectId: 'owner~demo', revision: 3);

class AccountRepository extends Repository
    implements PublicationInputRepository {
  int downloads = 0;
  int rev = 0;
  PhotoTicket? ticket;
  Uint8List? cover, result;
  bool fail = false;
  final actions = <PhotoAction>[];

  @override
  Future<Uint8List> photo(PhotoKey key) async {
    downloads++;
    return super.photo(key);
  }

  @override
  Future<PublicationInputs> photos(PublicationSource source) async => (
    revision: rev,
    cover: cover,
    result: result,
    pending: ticket,
    fresh: true,
  );

  @override
  Future<PublicationInputs> changePhoto(
    PublicationSource source,
    int selectionRevision,
    PhotoSlot slot,
    PhotoAction action, {
    String? ticket,
    Uint8List? jpeg,
  }) async {
    if (fail) throw const DatabaseFailure(DatabaseIssue.unavailable);
    expect(selectionRevision, rev++);
    actions.add(action);
    switch (action) {
      case PhotoAction.uploadPhoto:
        this.ticket = (id: ticket!, slot: slot, thumbnail: jpeg!);
      case PhotoAction.selectPhoto:
        expect(ticket, this.ticket!.id);
        if (slot == PhotoSlot.cover) {
          cover = this.ticket!.thumbnail;
        } else {
          result = this.ticket!.thumbnail;
        }
        this.ticket = null;
      case PhotoAction.cancelPhoto:
        this.ticket = null;
      case PhotoAction.removePhoto:
        if (slot == PhotoSlot.cover) {
          cover = null;
        } else {
          result = null;
        }
    }
    return photos(source);
  }
}

Future<void> mount(
  WidgetTester tester,
  AccountRepository repo, {
  double width = 390,
  Future<Uint8List?> Function()? picker,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 1250);
  addTearDown(tester.view.reset);
  final project = ProjectRecord.fromMap(
    DocumentKey(DatabaseCollection.projects, source.projectId),
    {
      'ownerUid': 'owner',
      'title': 'Tin planter',
      'description': 'A new home for herbs.',
      'schemaVersion': 1,
      'revision': source.revision,
      'createdAt': DateTime.utc(2026),
      'updatedAt': DateTime.utc(2026),
      'progressStatus': 'completed',
      'origin': 'original',
      'totalSteps': 1,
      'completedSteps': 1,
      'structureVersion': 2,
      'structureCount': 2,
      'structureHasChecks': true,
    },
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        localPublicationProvider.overrideWithValue(true),
        publicationRepositoryProvider.overrideWith((ref) async => repo),
        pickPublicationPhotoProvider.overrideWithValue(
          picker ?? () => repo.photo(tutorial.project.photo(PhotoSlot.cover)),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ListView(
            children: [PublicationControls(project: project, reload: () {})],
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, String action) async {
  final target = switch (action) {
    'Category' => find.byType(DropdownButtonFormField<String>).first,
    'Difficulty' => find.byType(DropdownButtonFormField<String>).last,
    _ => find.text(action).last,
  };
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  test(
    'an idle head monitor detaches immediately and a revoked account hides its version',
    () async {
      var uid = 'reader';
      final scope = DatabaseAccountScope.forCurrentUid('reader', () => uid);
      final snapshots = StreamController<int?>.broadcast();
      final subscription = authorizedVersions(
        snapshots.stream,
        scope,
      ).listen((_) {});
      expect(snapshots.hasListener, isTrue);
      await subscription.cancel();
      expect(snapshots.hasListener, isFalse);
      final revoked = authorizedVersions(snapshots.stream, scope).toList();
      uid = 'someone-else';
      snapshots.add(1);
      expect(await revoked, [null]);
      expect(snapshots.hasListener, isFalse);
      final denied = authorizedVersions(snapshots.stream, scope).toList();
      snapshots.addError(const DatabaseFailure(DatabaseIssue.permissionDenied));
      expect(await denied, [null]);
      expect(snapshots.hasListener, isFalse);
      await snapshots.close();
    },
  );

  test(
    'ordinary access requires all isolated ports and an explicit local define',
    () {
      FirebaseEmulatorConfiguration? resolve(FirebaseEnvironment env) =>
          env.resolve(isWeb: true, platform: TargetPlatform.android);
      final config = resolve(
        const FirebaseEnvironment(
          authPort: '39099',
          firestorePort: '38080',
          storagePort: '39199',
          functionsPort: '35001',
        ),
      );
      expect(isolatedPublisher(config, enabled: true), isTrue);
      expect(isolatedPublisher(config, enabled: false), isFalse);
      expect(isolatedPublisher(null, enabled: true), isFalse);
      expect(
        isolatedPublisher(resolve(const FirebaseEnvironment()), enabled: true),
        isFalse,
      );
      expect(
        () => resolve(const FirebaseEnvironment(selection: 'production')),
        throwsA(isA<FirebaseSetupFailure>()),
      );
    },
  );

  test(
    'reconstructed request key binds project, revision, operation and digest',
    () {
      final key = publicationRequestId(source, 1, 'digest');
      expect(publicationRequestId(source, 1, 'digest'), key);
      expect({
        key,
        publicationRequestId(source, 2, 'digest'),
        publicationRequestId(source, 1, null),
        publicationRequestId(source, 1, 'different'),
        publicationRequestId((projectId: 'other', revision: 3), 1, 'digest'),
      }, hasLength(5));
    },
  );

  test(
    'client rejects unknown, truncated, oversized and out-of-range input',
    () {
      for (final bytes in [
        Uint8List(8),
        Uint8List.fromList([255, 216, 255, 0]),
        Uint8List(maxPickedBytes + 1),
        img.encodePng(img.Image(width: 4097, height: 2)),
      ]) {
        expect(() => preparePhoto(bytes), throwsA(isA<PhotoFailure>()));
      }
    },
  );

  test(
    'client applies JPEG rotation before resizing, strips EXIF and flattens PNG',
    () {
      final original = img.Image(width: 1800, height: 100);
      original.exif.imageIfd.orientation = 6;
      final bytes = preparePhoto(img.encodeJpg(original));
      final photo = img.decodeJpg(bytes)!;
      expect(photo.height, 1440);
      expect(photo.width, 80);
      expect(photo.exif.imageIfd.orientation, isNull);
      expect(bytes.length, lessThanOrEqualTo(768 * 1024));
      final png = img.encodePng(
        img.Image(width: 50, height: 40, numChannels: 4),
      );
      final pixel = img.decodeJpg(preparePhoto(png))!.getPixel(0, 0);
      expect(pixel.r, greaterThan(240));
      expect(pixel.b, greaterThan(230));
    },
  );

  testWidgets(
    'mobile selection retry, cancel, confirm, replace and remove preserve the previous slot',
    (tester) async {
      final repo = AccountRepository()..fail = true;
      await mount(tester, repo);
      await tap(tester, 'Choose cover photo');
      repo.fail = false;
      await tap(tester, 'Retry upload');
      await tap(tester, 'Use cover photo');
      await tap(tester, 'Replace cover photo');
      await tap(tester, 'Cancel upload');
      expect(repo.cover, isNotNull);
      await tap(tester, 'Remove cover photo');
      expect(repo.cover, isNull);
      expect(find.text('Choose cover photo'), findsOneWidget);
      expect(find.text('Choose final photo'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('picker cancellation and failure leave both slots empty', (
    tester,
  ) async {
    final repo = AccountRepository();
    var first = true;
    await mount(
      tester,
      repo,
      picker: () async {
        if (!first) throw const PhotoFailure('Choose a JPEG or PNG photo.');
        first = false;
        return null;
      },
    );
    await tap(tester, 'Choose final photo');
    await tap(tester, 'Choose final photo');
    expect(find.text('Choose a JPEG or PNG photo.'), findsOneWidget);
    expect(repo.actions, isEmpty);
  });

  testWidgets(
    'desktop ticket recovery, permission reset, publish retry and confirmation',
    (tester) async {
      final repo = AccountRepository();
      repo.ticket = (
        id: 'restored',
        slot: PhotoSlot.cover,
        thumbnail: await repo.photo(tutorial.project.photo(PhotoSlot.cover)),
      );
      await mount(tester, repo, width: 1180);
      for (final action in [
        'Use cover photo',
        'Choose final photo',
        'Use final photo',
      ]) {
        await tap(tester, action);
      }
      for (final repeat in [false, true]) {
        for (final action in [
          'Category',
          'Garden',
          'Difficulty',
          'Easy',
          'Preview publication',
        ]) {
          await tap(tester, action);
        }
        expect(find.text('Paint the pot'), findsOneWidget);
        expect(
          tester
              .widget<FilledButton>(
                find.widgetWithText(FilledButton, 'Publish preview'),
              )
              .onPressed,
          isNull,
        );
        await tap(
          tester,
          'I have permission to share both photos and this tutorial.',
        );
        if (!repeat) await tap(tester, 'Change selection');
      }
      for (final action in [
        'Publish preview',
        'Publish',
        'Publish preview',
        'Publish',
      ]) {
        await tap(tester, action);
      }
      expect(repo.requests.toSet(), hasLength(1));
      expect(find.text('Published · Version 1'), findsOneWidget);
    },
  );

  testWidgets(
    'concurrent views deduplicate, disposal and a different account refetch',
    (tester) async {
      final a = AccountRepository(), b = AccountRepository();
      final active = ValueNotifier(a);
      addTearDown(active.dispose);
      await tester.pumpWidget(
        ValueListenableBuilder(
          valueListenable: active,
          builder: (_, repo, child) => ProviderScope(
            key: ObjectKey(repo),
            overrides: [
              publicationRepositoryProvider.overrideWith((ref) async => repo),
            ],
            child: MaterialApp(
              home: Column(
                children: [
                  for (var i = 0; i < 2; i++)
                    SizedBox(
                      height: 60,
                      child: PublicationPhoto(
                        tutorial.project,
                        PhotoSlot.cover,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(a.downloads, 1);
      active.value = b;
      await tester.pumpAndSettle();
      expect(b.downloads, 1);
      expect(a.downloads, 1);
    },
  );
}
