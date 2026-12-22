import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/database/database_providers.dart';
import '../../../core/database/database_types.dart';
import '../../../core/firebase/firebase_services.dart';
import '../data/firebase_project_media_store.dart';
import '../data/firestore_project_documentation_repository.dart';
import '../domain/project_documentation.dart';
import '../domain/project_media_store.dart';
import 'private_project_providers.dart';

typedef PickProjectImage = Future<ProjectImage?> Function();

final pickProjectImageProvider = Provider<PickProjectImage>((_) => _pickImage);

Future<ProjectImage?> _pickImage() async {
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    requestFullMetadata: false,
  );
  if (file == null) return null;
  if (await file.length() > ProjectImage.maxBytes) {
    throw const ProjectMediaFailure(ProjectMediaIssue.invalidSize);
  }
  final image = ProjectImage.fromBytes(await file.readAsBytes());
  try {
    final codec = await ui.instantiateImageCodecWithSize(
      await ui.ImmutableBuffer.fromUint8List(image.bytes),
      getTargetSize: (width, height) {
        if (width > ProjectImage.maxDimension ||
            height > ProjectImage.maxDimension) {
          throw const ProjectMediaFailure(ProjectMediaIssue.invalidSize);
        }
        return const ui.TargetImageSize(width: 1, height: 1);
      },
    );
    try {
      final frame = await codec.getNextFrame();
      frame.image.dispose();
    } finally {
      codec.dispose();
    }
  } on ProjectMediaFailure {
    rethrow;
  } on Object {
    throw const ProjectMediaFailure(ProjectMediaIssue.unsupportedImage);
  }
  return image;
}

final projectDocumentationRepositoryProvider = FutureProvider.autoDispose
    .family<FirestoreProjectDocumentationRepository, String>((ref, uid) async {
      await ref.watch(privateProjectRepositoryProvider(uid).future);
      if (!ref.mounted) {
        throw const DatabaseFailure(DatabaseIssue.accountChanged);
      }
      final scope = ref.watch(databaseAccountScopeProvider);
      final helper = await ref.watch(databaseHelperProvider.future);
      if (!ref.mounted || scope == null || scope.uid != uid) {
        throw const DatabaseFailure(DatabaseIssue.accountChanged);
      }
      final services = ref.watch(firebaseServicesProvider).asData?.value;
      final storage = services?.storage;
      final configuration = services?.configuration;
      return FirestoreProjectDocumentationRepository(
        helper,
        scope,
        storage == null || configuration == null
            ? null
            : FirebaseProjectMediaStore(storage, scope, configuration),
      );
    }, retry: (_, _) => null);

typedef DocumentationKey = ({String accountId, DocumentKey project});
typedef DocumentationSnapshot = ({
  ProjectDocumentation? cover,
  DatabasePage<ProjectDocumentation> history,
});

// List items and editors need only the private cover, never the progress log.
final projectCoverProvider = FutureProvider.autoDispose
    .family<ProjectDocumentation?, DocumentationKey>((ref, key) async {
      final repository = await ref.watch(
        projectDocumentationRepositoryProvider(key.accountId).future,
      );
      final cover = await repository.readCover(key.project);
      if (!cover.metadata.isServerConfirmed) {
        throw const DatabaseFailure(DatabaseIssue.unavailable);
      }
      return cover.value;
    }, retry: (_, _) => null);

final projectDocumentationProvider = FutureProvider.autoDispose
    .family<DocumentationSnapshot, DocumentationKey>((ref, key) async {
      final repository = await ref.watch(
        projectDocumentationRepositoryProvider(key.accountId).future,
      );
      if (!ref.mounted) {
        throw const DatabaseFailure(DatabaseIssue.accountChanged);
      }
      final cover = ref.watch(projectCoverProvider(key).future);
      final history = repository.readHistory(key.project);
      final (image, logs) = await (cover, history).wait;
      if (!logs.metadata.isServerConfirmed) {
        throw const DatabaseFailure(DatabaseIssue.unavailable);
      }
      return (cover: image, history: logs);
    }, retry: (_, _) => null);

final projectDocumentImageProvider = FutureProvider.autoDispose
    .family<Uint8List, ({DocumentationKey key, String mediaId})>((
      ref,
      input,
    ) async {
      final media = await ref.watch(
        projectDocumentationRepositoryProvider(input.key.accountId).future,
      );
      return media.readImage(input.key.project, input.mediaId);
    }, retry: (_, _) => null);

// Bound both axes, even for tall photos. Keep the original bytes for upload.
// Evict only this decoded size once the last authorized view releases it.
final privateImageProvider = Provider.autoDispose
    .family<ResizeImage, ({Uint8List bytes, bool thumbnail})>((ref, input) {
      final image = ResizeImage(
        MemoryImage(input.bytes),
        width: input.thumbnail ? 160 : 1280,
        height: input.thumbnail ? 160 : 680,
        policy: ResizeImagePolicy.fit,
      );
      ref.onDispose(image.evict);
      return image;
    });
