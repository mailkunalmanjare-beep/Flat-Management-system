import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:ui_kit/ui_kit.dart';

import 'l10n/app_localizations.dart';
import 'ops_session.dart';
import 'router.dart';

/// Operator website for the platform's Super Admin (ADR-041).
Future<void> main() async {
  usePathUrlStrategy();
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(loadPoppins());
  await AppConfig.init();
  runApp(OpsApp(session: OpsSession(AppSession(api: ApiClient()))));
}

class OpsApp extends StatefulWidget {
  const OpsApp({super.key, required this.session});

  final OpsSession session;

  @override
  State<OpsApp> createState() => _OpsAppState();
}

class _OpsAppState extends State<OpsApp> {
  late final router = buildRouter(widget.session);

  @override
  Widget build(BuildContext context) => MaterialApp.router(
        onGenerateTitle: (c) => AppLocalizations.of(c).appName,
        theme: buildAppTheme(),
        routerConfig: router,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
      );
}
