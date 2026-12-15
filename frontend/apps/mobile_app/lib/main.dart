import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:resident_app/screens/more_screen.dart' show appLocale;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui_kit/web_io.dart';

import 'phone_io.dart';
import 'rooms_one_app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent));
  deviceIo = PhoneIo();
  await AppConfig.init();
  final prefs = await SharedPreferences.getInstance();
  // P2-RNT-06: remember the chosen language on this phone
  final saved = prefs.getString('locale');
  if (saved != null) appLocale.value = Locale(saved);
  appLocale.addListener(() => prefs.setString('locale', appLocale.value?.languageCode ?? 'en'));
  runApp(RoomsOneApp(session: AppSession(api: ApiClient()), prefs: prefs));
}
