import 'dart:typed_data';

import 'publication.dart';

typedef PhotoTicket = ({String id, PhotoSlot slot, Uint8List thumbnail});
typedef PublicationInputs = ({
  int revision,
  Uint8List? cover,
  Uint8List? result,
  PhotoTicket? pending,
  bool fresh,
});

abstract interface class PublicationInputRepository {
  Future<PublicationInputs> photos(PublicationSource source);
  Future<PublicationInputs> changePhoto(
    PublicationSource source,
    int selectionRevision,
    PhotoSlot slot,
    PhotoAction action, {
    String? ticket,
    Uint8List? jpeg,
  });
}

enum PhotoAction { uploadPhoto, selectPhoto, cancelPhoto, removePhoto }
