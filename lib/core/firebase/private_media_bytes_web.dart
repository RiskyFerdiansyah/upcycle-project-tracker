import 'dart:js_interop';
import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';

import 'firebase_environment.dart';

@JS('readUpcyclePrivateMedia')
external JSPromise<JSArrayBuffer> _read(
  JSString app,
  JSString bucket,
  JSString host,
  JSNumber port,
  JSString objectPath,
  JSNumber maxBytes,
);

Future<Uint8List?> readPrivateMediaBytes(
  FirebaseStorage storage,
  FirebaseEmulatorConfiguration configuration,
  String objectPath,
  int maxBytes,
) async {
  final bytes = await _read(
    storage.app.name.toJS,
    FirebaseEmulatorConfiguration.storageBucket.toJS,
    configuration.host.toJS,
    configuration.storagePort.toJS,
    objectPath.toJS,
    maxBytes.toJS,
  ).toDart;
  return bytes.toDart.asUint8List();
}
