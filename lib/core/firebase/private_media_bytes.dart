import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';

import 'firebase_environment.dart';

Future<Uint8List?> readPrivateMediaBytes(
  FirebaseStorage storage,
  FirebaseEmulatorConfiguration configuration,
  String objectPath,
  int maxBytes,
) => storage.ref(objectPath).getData(maxBytes);
