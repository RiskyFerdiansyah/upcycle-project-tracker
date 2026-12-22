import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Bound the compressed file and decoded work independently. Never trust
/// filenames or picker MIME. The server applies its own limits again.
const maxPickedBytes = 20 * 1024 * 1024;

class PhotoFailure implements Exception {
  const PhotoFailure(this.message);
  final String message;
}

Uint8List preparePhoto(Uint8List raw) {
  if (raw.length > maxPickedBytes) {
    throw const PhotoFailure(
      'Choose a smaller photo, up to 20 MB before compression.',
    );
  }
  try {
    final img.Decoder decoder;
    if (raw.length > 3 && raw[0] == 255 && raw[1] == 216 && raw[2] == 255) {
      decoder = img.JpegDecoder();
    } else if (raw.length > 8 &&
        raw[0] == 137 &&
        raw[1] == 80 &&
        raw[2] == 78 &&
        raw[3] == 71) {
      decoder = img.PngDecoder();
    } else {
      throw const PhotoFailure('Choose a JPEG or PNG photo.');
    }
    final header = decoder.startDecode(raw);
    if (header == null || header.numFrames > 1) {
      throw const PhotoFailure('Choose a single, readable JPEG or PNG photo.');
    }
    if (header.width > 4096 || header.height > 4096) {
      throw const PhotoFailure(
        'Resize your photo to 4096 pixels per side or smaller.',
      );
    }
    final decoded = decoder.decodeFrame(0);
    if (decoded == null) throw const FormatException();
    var photo = img.bakeOrientation(decoded);
    if (photo.width > 1440 || photo.height > 1440) {
      photo = img.copyResize(
        photo,
        width: photo.width >= photo.height ? 1440 : null,
        height: photo.height > photo.width ? 1440 : null,
        interpolation: img.Interpolation.average,
      );
    }
    // Composite onto fresh RGB pixels so no EXIF, GPS, text chunks or
    // embedded thumbnails are copied. Transparent pixels become off-white.
    final clean = img.Image(width: photo.width, height: photo.height);
    img.fill(clean, color: img.ColorRgb8(247, 247, 240));
    img.compositeImage(clean, photo);
    for (final quality in [88, 76, 64, 52, 40]) {
      final jpeg = img.encodeJpg(clean, quality: quality);
      if (jpeg.length <= 768 * 1024) return jpeg;
    }
    throw const PhotoFailure(
      'Photo could not be compressed. Try a smaller image.',
    );
  } on PhotoFailure {
    rethrow;
  } on Object {
    throw const PhotoFailure(
      'Could not read this photo. Try another JPEG or PNG.',
    );
  }
}
