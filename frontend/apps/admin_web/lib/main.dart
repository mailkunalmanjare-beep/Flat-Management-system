import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:ui_kit/ui_kit.dart';

import 'l10n/app_localizations.dart';
import 'router.dart';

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

class AdminApp extends StatefulWidget {
  const AdminApp({super.key, required this.session});

  final AppSession session;

  @override
  State<AdminApp> createState() => _AdminAppState();
}

class _AdminAppState extends State<AdminApp> {
  late final router = buildRouter(widget.session);

  @override
  Widget build(BuildContext context) {
    // P1-SET-05: the tab shows the owner's brand once signed in
    return ListenableBuilder(
      listenable: widget.session,
      builder: (context, _) => MaterialApp.router(
      onGenerateTitle: (c) => widget.session.me?.brand ?? AppLocalizations.of(c).appName,
      theme: buildAppTheme(),
      routerConfig: router,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      ),
    );
  }
}
