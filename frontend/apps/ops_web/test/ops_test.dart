import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ops_web/l10n/app_localizations.dart';
import 'package:ops_web/ops_session.dart';
import 'package:ops_web/screens/dashboard_screen.dart';
import 'package:ops_web/screens/users_screen.dart';
import 'package:ui_kit/ui_kit.dart';

Widget app(Widget child, {bool scroll = true}) => MaterialApp(
      theme: buildAppTheme(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: scroll ? SingleChildScrollView(child: child) : child),
    );

/// ADR-041 operator website.
void main() {
  test('only a SUPER_ADMIN with an authenticator code gets in', () {
    expect(opsStatus(SessionStatus.ready, 'OWNER_ADMIN', 'aal2', 'aal2'), OpsStatus.notOperator);
    expect(opsStatus(SessionStatus.needsOnboarding, null, 'aal1', 'aal1'), OpsStatus.notOperator);
    expect(opsStatus(SessionStatus.ready, 'SUPER_ADMIN', 'aal1', 'aal1'), OpsStatus.setupMfa, reason: 'no authenticator yet');
    expect(opsStatus(SessionStatus.ready, 'SUPER_ADMIN', 'aal1', 'aal2'), OpsStatus.needsMfa);
    expect(opsStatus(SessionStatus.ready, 'SUPER_ADMIN', 'aal2', 'aal2'), OpsStatus.ready);

    expect(redirectFor(OpsStatus.notOperator, '/'), '/not-operator');
    expect(redirectFor(OpsStatus.setupMfa, '/users'), '/mfa-setup');
    expect(redirectFor(OpsStatus.signedOut, '/organizations/x'), '/login');
    expect(redirectFor(OpsStatus.ready, '/login'), '/');
    expect(redirectFor(OpsStatus.ready, '/users'), isNull);
  });

  testWidgets('dashboard shows the totals', (tester) async {
    tester.view.physicalSize = const Size(1400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(const DashboardBody(d: {
      'organizations': 6, 'suspended': 1, 'byPlan': {'PRO': 6}, 'flats': 42, 'tenants': 30, 'residentLogins': 4,
      'collectedThisMonth': 125000, 'newOrganizations': [{'month': '2026-12', 'count': 6}], 'expiringSoon': [], 'failedJobs': 0,
    }), scroll: false));
    await tester.pumpAndSettle();
    expect(find.text('6'), findsWidgets);
    expect(find.text('42'), findsOneWidget);
    expect(find.text('1 suspended'), findsOneWidget);
    expect(find.text('No failed jobs'), findsOneWidget);
  });

  testWidgets('disabling a login needs a reason, which is sent', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final sent = <(String, Object?)>[];
    final dio = Dio(BaseOptions(baseUrl: 'http://api.test'))
      ..interceptors.add(InterceptorsWrapper(onRequest: (o, h) {
        sent.add((o.path, o.data));
        h.resolve(Response(requestOptions: o, statusCode: 204));
      }));
    final auth = GoTrueClient(url: 'http://auth.test', autoRefreshToken: false);
    final session = OpsSession(AppSession(api: ApiClient(dio: dio, auth: auth), auth: auth));
    var changed = false;
    await tester.pumpWidget(app(UserCard(
      u: const {'id': 'u1', 'role': 'RESIDENT', 'phone': '+919347221212', 'orgName': 'uiyhjkh', 'orgId': 'o1', 'active': true,
        'removed': false, 'createdAt': '2026-12-08T10:00:00Z'},
      session: session,
      onChanged: () => changed = true,
    )));
    expect(find.text('Resident · Resident'), findsOneWidget, reason: 'a resident shows no name');

    await tester.tap(find.byKey(const ValueKey('disable-u1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirmReason')));
    await tester.pumpAndSettle();
    expect(sent, isEmpty, reason: 'no reason, nothing sent');

    await tester.enterText(find.byKey(const ValueKey('reason')), 'Lost phone');
    await tester.tap(find.byKey(const ValueKey('confirmReason')));
    await tester.pumpAndSettle();
    expect(sent.single.$1, '/ops/users/u1/disable');
    expect(sent.single.$2, {'reason': 'Lost phone'});
    expect(changed, isTrue);
  });
}
