import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ops_web/l10n/app_localizations.dart';
import 'package:ops_web/ops_session.dart';
import 'package:ops_web/screens/dashboard_screen.dart';
import 'package:ops_web/screens/owner_invites_screen.dart';
import 'package:ops_web/screens/police_screens.dart';
import 'package:go_router/go_router.dart';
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
  test('only a SUPER_ADMIN gets in, with email + password alone', () {
    expect(opsStatus(SessionStatus.ready, 'OWNER_ADMIN'), OpsStatus.notOperator);
    expect(opsStatus(SessionStatus.needsOnboarding, null), OpsStatus.notOperator);
    expect(opsStatus(SessionStatus.ready, 'SUPER_ADMIN'), OpsStatus.ready);

    expect(redirectFor(OpsStatus.notOperator, '/'), '/not-operator');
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

  test('P1-OPS-09: mobile numbers and the copy-paste invite message', () async {
    expect(indianMobile('98765 43210'), '+919876543210');
    expect(indianMobile('+91 98765-43210'), '+919876543210');
    expect(indianMobile('12345'), isNull);
    final t = await AppLocalizations.delegate.load(const Locale('en'));
    final m = inviteMessage(t, {'name': 'Asha', 'email': 'asha@test.local', 'phone': '+919876543210'});
    expect(m, contains(adminSiteUrl));
    expect(m, contains('asha@test.local / +919876543210'));
  });

  testWidgets('P1-OPS-09: an invite needs an email or a mobile', (tester) async {
    final auth = GoTrueClient(url: 'http://auth.test', autoRefreshToken: false);
    final dio = Dio(BaseOptions(baseUrl: 'http://api.test'))
      ..interceptors.add(InterceptorsWrapper(onRequest: (o, h) => h.resolve(Response(requestOptions: o, statusCode: 200, data: const []))));
    final session = OpsSession(AppSession(api: ApiClient(dio: dio, auth: auth), auth: auth));
    Object? result = 'open';
    await tester.pumpWidget(app(Builder(
      builder: (context) => TextButton(
        onPressed: () async => result = await showDialog(context: context, builder: (_) => InviteDialog(session: session)),
        child: const Text('open'),
      ),
    )));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('inviteName')), 'Asha');
    await tester.tap(find.byKey(const ValueKey('sendInvite')));
    await tester.pumpAndSettle();
    expect(find.text('Add an email or a mobile number'), findsWidgets);

    await tester.enterText(find.byKey(const ValueKey('invitePhone')), '98765 43210');
    await tester.tap(find.byKey(const ValueKey('sendInvite')));
    await tester.pumpAndSettle();
    expect(result, {'name': 'Asha', 'email': null, 'phone': '+919876543210', 'planCode': 'FREE', 'validTill': null});
  });

  testWidgets('P1-OPS-10: a police application is rejected only with a reason', (tester) async {
    tester.view.physicalSize = const Size(1400, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final posted = <(String, Object?)>[];
    const address = {'city': 'Pune', 'state': 'Maharashtra', 'district': 'Pune', 'policeStation': 'Hinjewadi'};
    final dio = Dio(BaseOptions(baseUrl: 'http://api.test'))
      ..interceptors.add(InterceptorsWrapper(onRequest: (o, h) {
        if (o.method == 'POST') {
          posted.add((o.path, o.data));
          return h.resolve(Response(requestOptions: o, statusCode: 204));
        }
        if (o.path.endsWith('/waiting')) return h.resolve(Response(requestOptions: o, statusCode: 200, data: {'count': 1}));
        h.resolve(Response(requestOptions: o, statusCode: 200, data: {
          'application': {
            'id': 'p1', 'status': 'SUBMITTED', 'photoKey': 'police/o/p.jpg', 'idDocKey': 'police/o/i.pdf', 'submittedAt': '2026-12-09T10:00:00Z',
            'details': {
              'personal': {'firstName': 'Asha', 'relativeName': 'Ramesh Patil', 'relationType': 'D_O', 'mobile': '+919876543210',
                'purpose': 'RESIDENTIAL', 'occupation': 'Service', 'gender': 'F', 'dateOfBirth': '1995-04-01'},
              'present': address, 'permanent': address, 'family': [], 'idType': 'AADHAAR', 'idLast4': '1234',
            },
          },
          'orgName': 'Sunrise Rentals', 'flat': 'Sunrise · 101', 'propertyAddress': 'MG Road, Pune', 'residentName': 'Asha Patil',
          'residentPhone': '+919876543210', 'owners': [{'name': 'Owner', 'phone': '+919800000000'}],
        }));
      }));
    final auth = GoTrueClient(url: 'http://auth.test', autoRefreshToken: false);
    final session = OpsSession(AppSession(api: ApiClient(dio: dio, auth: auth), auth: auth));
    await tester.pumpWidget(MaterialApp.router(
      theme: buildAppTheme(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: GoRouter(initialLocation: '/police/p1', routes: [
        GoRoute(path: '/police/:id', builder: (_, s) => PoliceDetailScreen(session: session, id: s.pathParameters['id']!)),
      ]),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Asha Patil · Sunrise · 101'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('rejectPolice')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirmReason')));
    await tester.pumpAndSettle();
    expect(posted, isEmpty, reason: 'no reason, nothing sent');

    await tester.enterText(find.byKey(const ValueKey('reason')), 'Photo is blurry');
    await tester.tap(find.byKey(const ValueKey('confirmReason')));
    await tester.pumpAndSettle();
    expect(posted.single.$1, '/ops/police-verifications/p1/reject');
    expect(posted.single.$2, {'reason': 'Photo is blurry'});
  });
}
