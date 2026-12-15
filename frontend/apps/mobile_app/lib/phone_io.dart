import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:ui_kit/web_io.dart';
import 'package:url_launcher/url_launcher.dart';

/// A receipt number can hold a slash; a file name cannot.
String safeFileName(String name) => name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');

const _texts = {
  'en': (camera: 'Take a photo', gallery: 'Choose from gallery', file: 'Choose a file', noApp: 'No app on this phone can open this.'),
  'hi': (camera: 'फ़ोटो लें', gallery: 'गैलरी से चुनें', file: 'फ़ाइल चुनें', noApp: 'इसे खोलने के लिए फ़ोन में कोई ऐप नहीं है।'),
  'mr': (camera: 'फोटो काढा', gallery: 'गॅलरीतून निवडा', file: 'फाइल निवडा', noApp: 'हे उघडण्यासाठी फोनमध्ये कोणतेही अ‍ॅप नाही.'),
};

/// MOB-02: file picking (camera, gallery, files), links and PDFs on the phone.
class PhoneIo implements DeviceIo {
  /// The visible app's navigator: callers of web_io.dart have no context to pass.
  static BuildContext? get _context {
    BuildContext? found;
    void visit(Element e) {
      if (found != null) return;
      if (e is StatefulElement && e.state is NavigatorState) {
        found = e;
      } else {
        e.visitChildren(visit);
      }
    }

    WidgetsBinding.instance.rootElement?.visitChildren(visit);
    return found;
  }

  static ({String camera, String gallery, String file, String noApp}) _t(BuildContext c) =>
      _texts[Localizations.localeOf(c).languageCode] ?? _texts['en']!;

  static void _sayNoApp() {
    final c = _context;
    if (c != null) ScaffoldMessenger.maybeOf(c)?.showSnackBar(SnackBar(content: Text(_t(c).noApp)));
  }

  /// Like the browser's chooser: completes only when a file is picked.
  // ponytail: a photo is lost if Android kills the app while the camera is open; add ImagePicker.retrieveLostData if reported.
  @override
  Future<({String name, Uint8List bytes})> pickFile(String accept) async {
    final extensions = [for (final e in accept.split(',')) e.trim().replaceFirst('.', '')];
    final context = _context;
    final source = !extensions.contains('jpg') || context == null ? 'file' : await _ask(context, files: extensions.contains('pdf'));
    final XFile? f = switch (source) {
      null => null,
      'file' => await openFile(
          acceptedTypeGroups: [XTypeGroup(extensions: extensions, mimeTypes: [for (final e in extensions) ?_mime[e]])]),
      // photos are made smaller: readable on an A4 print, and far below the 5 MB limit
      _ => await ImagePicker().pickImage(
          source: source == 'camera' ? ImageSource.camera : ImageSource.gallery, maxWidth: 2400, maxHeight: 2400, imageQuality: 85),
    };
    if (f == null) return Completer<({String name, Uint8List bytes})>().future;
    return (name: f.name, bytes: await f.readAsBytes());
  }

  static const _mime = {
    'pdf': 'application/pdf',
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  };

  static Future<String?> _ask(BuildContext context, {required bool files}) {
    final t = _t(context);
    return showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final (value, icon, label) in [
            ('camera', Icons.photo_camera_outlined, t.camera),
            ('gallery', Icons.photo_library_outlined, t.gallery),
            if (files) ('file', Icons.upload_file, t.file),
          ])
            ListTile(leading: Icon(icon), title: Text(label), onTap: () => Navigator.pop(c, value)),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  /// Phone, WhatsApp and UPI links open their app; everything else the browser.
  @override
  void openUrl(String url) => unawaited(_open(url));

  Future<void> _open(String url) async {
    var ok = false;
    try {
      ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!ok) _sayNoApp();
  }

  /// PDFs open in the phone's viewer ([open]); other files go to the share sheet (save, WhatsApp, e-mail).
  @override
  void saveBytes(String name, Uint8List bytes, String mime, {required bool open}) => unawaited(_save(name, bytes, mime, open));

  Future<void> _save(String name, Uint8List bytes, String mime, bool open) async {
    try {
      final file = File('${(await getTemporaryDirectory()).path}/${safeFileName(name)}');
      await file.writeAsBytes(bytes, flush: true);
      if (open && (await OpenFilex.open(file.path, type: mime)).type == ResultType.done) return;
      await SharePlus.instance.share(ShareParams(files: [XFile(file.path, mimeType: mime)]));
    } catch (_) {
      _sayNoApp();
    }
  }
}
