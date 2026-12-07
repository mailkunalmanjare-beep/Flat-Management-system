import 'dart:async';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:web/web.dart' as web;

import 'l10n/app_localizations.dart';
import 'resident_session.dart';
import 'router.dart';
import 'screens/more_screen.dart' show appLocale;

/// Resident app (Phase 2): installable web app for tenants and their families.
Future<void> main() async {
  // Path URLs: Supabase puts auth tokens in the URL fragment, so the app must not use '#/' routes.
  usePathUrlStrategy();
  WidgetsFlutterBinding.ensureInitialized();
  // Poppins loads in the background: the first frame does not wait for it (text re-lays out when it arrives).
  unawaited(loadPoppins());
  await AppConfig.init();
  // ADR-033: signed in on the admin site's Resident tab → "#rt=<refresh token>". Drop it from the address bar
  // first, then use it once (Supabase rotates refresh tokens). A bad token just leaves the login page.
  final fragment = Uri.base.fragment;
  if (fragment.startsWith('rt=')) {
    web.window.history.replaceState(null, '', Uri.base.path);
    try {
      await Supabase.instance.client.auth.setSession(Uri.decodeComponent(fragment.substring(3)));
    } catch (_) {}
  }
  // P2-RNT-06: remember the chosen language in this browser.
  final saved = web.window.localStorage.getItem('locale');
  if (saved != null) appLocale.value = Locale(saved);
  appLocale.addListener(() => web.window.localStorage.setItem('locale', appLocale.value?.languageCode ?? 'en'));
  runApp(ResidentApp(session: ResidentSession(AppSession(api: ApiClient()))));
}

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
          onGenerateTitle: (c) => widget.session.me?.brand ?? AppLocalizations.of(c).appName,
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
