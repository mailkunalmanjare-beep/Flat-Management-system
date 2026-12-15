import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:ui_kit/ui_kit.dart';

import 'l10n/app_localizations.dart';
import 'resident_session.dart';
import 'router.dart';
import 'screens/more_screen.dart' show appLocale;

/// The tenant's app: the resident website, and the tenant side of the Android app (ADR-045).
class ResidentApp extends StatefulWidget {
  const ResidentApp({super.key, required this.session});

  final ResidentSession session;

  @override
  State<ResidentApp> createState() => _ResidentAppState();
}

class _ResidentAppState extends State<ResidentApp> {
  late final router = buildRouter(widget.session);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        // P1-SET-05: the tab shows the owner's brand once signed in
        listenable: Listenable.merge([appLocale, widget.session]),
        builder: (context, _) => MaterialApp.router(
          onGenerateTitle: (_) => widget.session.me?.brand ?? productName,
          theme: buildAppTheme(),
          routerConfig: router,
          locale: appLocale.value,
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
