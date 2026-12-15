import 'dart:typed_data';

/// What the websites do through the browser, done by the phone. The Android app sets [deviceIo] at start (ADR-045),
/// so its plugins never become part of the website builds.
abstract class DeviceIo {
  Future<({String name, Uint8List bytes})> pickFile(String accept);
  void openUrl(String url);
  void saveBytes(String name, Uint8List bytes, String mime, {required bool open});
}

DeviceIo? deviceIo;

DeviceIo get _io => deviceIo ?? (throw UnsupportedError('deviceIo is not set'));

Future<({String name, Uint8List bytes})> pickFile(String accept) => _io.pickFile(accept);

/// Only the websites download Poppins; the Android app has it bundled.
Future<ByteData> fetchBytes(String url) => throw UnsupportedError('browser only');

void openUrl(String url, {bool sameTab = false}) => _io.openUrl(url);

void saveBytes(String name, Uint8List bytes, String mime, {bool open = false}) => _io.saveBytes(name, bytes, mime, open: open);
