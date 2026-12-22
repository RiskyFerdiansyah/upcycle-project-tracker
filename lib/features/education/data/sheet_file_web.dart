import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'package:web/web.dart' as web;

const supportsFiles = true;
Future<String?> pickSheet() async {
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = '.txt,text/plain';
  final done = Completer<String?>();
  input.addEventListener(
    'cancel',
    ((web.Event _) {
      if (!done.isCompleted) done.complete(null);
    }).toJS,
  );
  input.onChange.first.then((_) async {
    try {
      final file = input.files?.item(0);
      if (file == null) {
        done.complete(null);
        return;
      }
      if (file.size > 65536 || !file.name.toLowerCase().endsWith('.txt')) {
        throw const FormatException();
      }
      final bytes = await file.arrayBuffer().toDart;
      done.complete(
        utf8.decode(bytes.toDart.asUint8List()).replaceAll('\r\n', '\n'),
      );
    } catch (_) {
      if (!done.isCompleted) done.completeError(const FormatException());
    }
  });
  input.click();
  return done.future;
}

void saveFile(String text) {
  final a = web.HTMLAnchorElement()
    ..href = Uri.dataFromString(
      text,
      mimeType: 'text/plain',
      encoding: utf8,
    ).toString()
    ..download = 'lesson.txt';
  a.click();
}
