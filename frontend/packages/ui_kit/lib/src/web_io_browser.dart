import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// Opens the browser's file chooser. Completes only when a file is picked (a cancelled chooser just never completes).
Future<({String name, Uint8List bytes})> pickFile(String accept) {
  final done = Completer<({String name, Uint8List bytes})>();
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = accept;
  input.onChange.listen((_) async {
    final file = input.files?.item(0);
    if (file == null) return;
    final buffer = await file.arrayBuffer().toDart;
    done.complete((name: file.name, bytes: buffer.toDart.asUint8List()));
  });
  input.click();
  return done.future;
}

/// GETs [url] with the browser's fetch (dart:io HttpClient does not exist on web).
Future<ByteData> fetchBytes(String url) async {
  final res = await web.window.fetch(url.toJS).toDart;
  if (!res.ok) throw StateError('GET $url → ${res.status}');
  return (await res.arrayBuffer().toDart).toDart.asByteData();
}

/// [sameTab] for tel: links, so the phone app opens without leaving an empty tab behind.
void openUrl(String url, {bool sameTab = false}) => web.window.open(url, sameTab ? '_self' : '_blank');

/// Hands a file from the API to the browser: PDFs open in a tab ([open]), others download.
void saveBytes(String name, Uint8List bytes, String mime, {bool open = false}) {
  final url = web.URL.createObjectURL(web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: mime)));
  if (open) {
    web.window.open(url, '_blank');
  } else {
    (web.HTMLAnchorElement()
          ..href = url
          ..download = name)
        .click();
  }
  Future.delayed(const Duration(minutes: 1), () => web.URL.revokeObjectURL(url));
}
