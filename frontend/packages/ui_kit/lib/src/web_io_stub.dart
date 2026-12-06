import 'dart:typed_data';

Future<({String name, Uint8List bytes})> pickFile(String accept) => throw UnsupportedError('browser only');

Future<ByteData> fetchBytes(String url) => throw UnsupportedError('browser only');

void openUrl(String url, {bool sameTab = false}) => throw UnsupportedError('browser only');

void saveBytes(String name, Uint8List bytes, String mime, {bool open = false}) => throw UnsupportedError('browser only');
