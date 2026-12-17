import 'package:admin_web/l10n/app_localizations.dart';
import 'package:admin_web/screens/onboarding_screen.dart';
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/ui_kit.dart';

/// Someone left signed in but not set up lands on onboarding; they can sign out from there.
void main() {
  testWidgets('onboarding offers "Use another account", which signs out', (tester) async {
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final auth = GoTrueClient(url: 'http://auth.test', autoRefreshToken: false);
    final session = AppSession(api: ApiClient(auth: auth), auth: auth)..status = SessionStatus.needsOnboarding;

    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: OnboardingScreen(session: session),
    ));
    await tester.tap(find.byKey(const ValueKey('useAnotherAccount')));
    await tester.pumpAndSettle();

    expect(session.status, SessionStatus.signedOut);
  });

  testWidgets('ADR-047: every login gets the set-up form; an invite pre-fills the name', (tester) async {
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final auth = GoTrueClient(url: 'http://auth.test', autoRefreshToken: false);
    Widget page(Map<String, dynamic> me) {
      final session = AppSession(api: ApiClient(auth: auth), auth: auth)
        ..status = SessionStatus.needsOnboarding
        ..me = Me(me);
      return MaterialApp(
        key: UniqueKey(),
        theme: buildAppTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: OnboardingScreen(session: session),
      );
    }

    await tester.pumpWidget(page({'onboarded': false, 'invite': null}));
    expect(find.text('Finish setup'), findsOneWidget);

    await tester.pumpWidget(page({'onboarded': false, 'invite': {'name': 'Asha Patil', 'planCode': 'PRO'}}));
    expect(find.text('Finish setup'), findsOneWidget);
    expect(find.text('Asha Patil'), findsOneWidget, reason: 'name pre-filled from the invite');
  });
}
