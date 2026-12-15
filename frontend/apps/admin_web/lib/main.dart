import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:ui_kit/ui_kit.dart';

import 'app.dart';

Future<void> main() async {
  // Path URLs: Supabase puts auth tokens in the URL fragment, so the app must not use '#/' routes.
  usePathUrlStrategy();
  WidgetsFlutterBinding.ensureInitialized();
  // Poppins loads in the background: the first frame does not wait for it (text re-lays out when it arrives).
  unawaited(loadPoppins());
  await AppConfig.init();
  final session = AppSession(api: ApiClient());
  runApp(AdminApp(session: session));
}
