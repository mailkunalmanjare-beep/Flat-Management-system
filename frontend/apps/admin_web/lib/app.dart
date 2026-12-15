import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:ui_kit/ui_kit.dart';

import 'l10n/app_localizations.dart';
import 'router.dart';
import 'screens/auth_screens.dart' show LoginScreen;

/// The owner's app: the admin website, and the owner side of the Android app (ADR-045).
class AdminApp extends StatefulWidget {
  const AdminApp({super.key, required this.session, this.residentSignIn, this.notice});

  final AppSession session;

  /// See [LoginScreen.residentSignIn] and [LoginScreen.notice]; only the Android app sets them.
  final Future<void> Function(String refreshToken)? residentSignIn;
  final String? notice;

  @override
  State<AdminApp> createState() => _AdminAppState();
}

class _AdminAppState extends State<AdminApp> {
  late final router = buildRouter(widget.session, residentSignIn: widget.residentSignIn, notice: widget.notice);

  @override
  Widget build(BuildContext context) {
    // P1-SET-05: the tab shows the owner's brand once signed in
    return ListenableBuilder(
      listenable: widget.session,
      builder: (context, _) => MaterialApp.router(
      onGenerateTitle: (_) => widget.session.me?.brand ?? productName,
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
