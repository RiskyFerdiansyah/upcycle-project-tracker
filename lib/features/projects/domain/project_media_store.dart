import 'dart:typed_data';

import '../../../core/errors/app_failure.dart';

enum ProjectMediaIssue {
  unsupportedImage,
  invalidSize,
  unavailable,
  interrupted,
}

final class ProjectMediaFailure extends AppFailure {
  const ProjectMediaFailure(this.issue);

  final ProjectMediaIssue issue;
}

final class ProjectImage {
  ProjectImage._(this.bytes, this.contentType);

  factory ProjectImage.fromBytes(Uint8List source) {
    final type = _typeOf(source);
    return ProjectImage._(
      Uint8List.fromList(source).asUnmodifiableView(),
      type,
    );
  }

  static const maxBytes = 5 * 1024 * 1024;
  static const maxDimension = 4096;

  final Uint8List bytes;
  final String contentType;

  static String _typeOf(Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > maxBytes) {
      throw const ProjectMediaFailure(ProjectMediaIssue.invalidSize);
    }
    const png = [137, 80, 78, 71, 13, 10, 26, 10];
    if (bytes.length >= png.length &&
        png.indexed.every((entry) => bytes[entry.$1] == entry.$2)) {
      return 'image/png';
    }
    if (bytes.length >= 3 &&
        bytes[0] == 255 &&
        bytes[1] == 216 &&
        bytes[2] == 255) {
      return 'image/jpeg';
    }
    throw const ProjectMediaFailure(ProjectMediaIssue.unsupportedImage);
  }
}

/// Server-confirmed bytes are addressed by a private object path.
abstract interface class ProjectMediaStore {
  Future<String> stageImage({
    required String projectId,
    required String mediaId,
    required ProjectImage image,
    required void Function(double) onProgress,
  });

  Future<Uint8List> readImage({
    required String projectId,
    required String mediaId,
  });

  /// Storage Rules allow deletion only after the Firestore ticket is retired.
  Future<void> discardStagedImage(String objectPath);
}
