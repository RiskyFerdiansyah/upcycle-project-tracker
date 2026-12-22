import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/firebase/firebase_environment.dart';
import '../../../core/firebase/firebase_services.dart';
import '../data/prepare_photo.dart';
import '../domain/publication.dart';
import '../domain/publication_inputs.dart';
import 'publication_providers.dart';

bool isolatedPublisher(
  FirebaseEmulatorConfiguration? config, {
  required bool enabled,
}) =>
    enabled &&
    config != null &&
    config.host == '127.0.0.1' &&
    config.authPort == 39099 &&
    config.firestorePort == 38080 &&
    config.storagePort == 39199 &&
    config.functionsPort == 35001;

final localPublicationProvider = Provider<bool>((ref) {
  const enabled = bool.fromEnvironment('UPCYCLE_LOCAL_PUBLICATION');
  if (!enabled) return false;
  return isolatedPublisher(
    ref.watch(firebaseServicesProvider).asData?.value?.configuration,
    enabled: enabled,
  );
});

final publicationInputsProvider = FutureProvider.autoDispose
    .family<PublicationInputs, PublicationSource>((ref, source) async {
      final repo = await ref.watch(publicationRepositoryProvider.future);
      return (repo as PublicationInputRepository).photos(source);
    }, retry: (_, _) => null);

final pickPublicationPhotoProvider = Provider<Future<Uint8List?> Function()>(
  (ref) => () async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      requestFullMetadata: false,
    );
    if (picked == null) return null;
    if (await picked.length() > maxPickedBytes) {
      throw const PhotoFailure(
        'Choose a photo up to 20 MB before compression.',
      );
    }
    return compute(preparePhoto, await picked.readAsBytes());
  },
);

/// Reconstruct the same operation after a lost response, without persisting
/// credentials, consent, projection data, or images in browser storage.
String publicationRequestId(
  PublicationSource source,
  int revision,
  String? digest,
) => sha256
    .convert(
      utf8.encode(
        jsonEncode([
          source.projectId,
          source.revision,
          revision,
          digest ?? 'archive',
        ]),
      ),
    )
    .toString();
