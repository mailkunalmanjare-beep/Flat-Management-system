import 'package:flutter/material.dart';
import 'package:mobile_app/phone_io.dart';
import 'package:mobile_app/rooms_one_app.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui_kit/web_io.dart';

import 'sample_server.dart';

/// The app with the made-up tenant, for emulators: `flutter build apk --debug -t test/demo_main.dart`. Never for users.
/// With `--dart-define=OWNER=true` their owner is signed in.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  WidgetsApp.debugAllowBannerOverride = false;
  deviceIo = PhoneIo();
  sampleOwner = const bool.fromEnvironment('OWNER');
  final session = await sampleSession();
  await session.reload(); // the sample's way of signing in does not tell the app by itself
  runApp(RoomsOneApp(session: session, prefs: await SharedPreferences.getInstance()));
}
