import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ops_web/l10n/app_localizations.dart';
import 'package:ops_web/ops_session.dart';
import 'package:ops_web/screens/agreement_screens.dart';
import 'package:ui_kit/ui_kit.dart';

/// P1-OPS-11 (ADR-044).
void main() {
  testWidgets('a rejection needs a reason and who must fix it', (tester) async {
    tester.view.physicalSize = const Size(1400, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final posted = <(String, Object?)>[];
    const person = {'name': 'Ravi Kumar', 'mobile': '+919800000001', 'address': 'Pune', 'aadhaarLast4': '1234', 'aadhaarKey': 'agreements/o/a.pdf'};
    final dio = Dio(BaseOptions(baseUrl: 'http://api.test'))
      ..interceptors.add(InterceptorsWrapper(onRequest: (o, h) {
        if (o.method == 'POST') {
          posted.add((o.path, o.data));
          return h.resolve(Response(requestOptions: o, statusCode: 204));
        }
        if (o.path.endsWith('/waiting')) return h.resolve(Response(requestOptions: o, statusCode: 200, data: {'count': 2}));
        h.resolve(Response(requestOptions: o, statusCode: 200, data: {
          'agreement': {
            'id': 'a1', 'status': 'IN_PROCESS', 'submittedAt': '2026-12-12T10:00:00Z', //
            'ownerPart': {
              'terms': {'startDate': '2026-12-01', 'endDate': '2027-10-31', 'months': 11, 'rent': 15000, 'deposit': 50000, 'purpose': 'RESIDENTIAL', 'maintenance': 'INCLUDED'},
              'owner': person, 'witness': person, //
              'property': {'proofType': 'INDEX_II', 'ownershipKey': 'agreements/o/i.pdf', 'electricityKey': 'agreements/o/e.pdf'},
            },
            'tenantPart': {'tenant': person, 'witness': person},
          },
          'orgName': 'Sunrise Rentals', 'flat': 'Sunrise · 101', 'propertyAddress': 'MG Road, Pune', 'areaSqft': 850.5, //
          'tenantName': 'Asha Patil', 'tenantPhone': '+919876543210', 'owners': [{'name': 'Owner', 'phone': '+919800000000'}],
        }));
      }));
    final auth = GoTrueClient(url: 'http://auth.test', autoRefreshToken: false);
    final session = OpsSession(AppSession(api: ApiClient(dio: dio, auth: auth), auth: auth));
    await tester.pumpWidget(MaterialApp.router(
      theme: buildAppTheme(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: GoRouter(initialLocation: '/agreements/a1', routes: [
        GoRoute(path: '/agreements/:id', builder: (_, s) => AgreementDetailScreen(session: session, id: s.pathParameters['id']!)),
      ]),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Asha Patil · Sunrise · 101'), findsOneWidget);
    expect(find.text('₹15,000'), findsOneWidget);
    expect(find.text('Index II'), findsOneWidget);
    expect(find.byKey(const ValueKey('inProcess')), findsNothing, reason: 'already in process');

    await tester.tap(find.byKey(const ValueKey('rejectAgreement')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('reason')), 'PAN is blurry');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirmReject')));
    await tester.pumpAndSettle();
    expect(posted, isEmpty, reason: 'nobody picked to fix it, nothing sent');

    await tester.tap(find.byKey(const ValueKey('fix-TENANT')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('confirmReject')));
    await tester.pumpAndSettle();
    expect(posted.single.$1, '/ops/rent-agreements/a1/reject');
    expect(posted.single.$2, {'reason': 'PAN is blurry', 'fixBy': 'TENANT'});
  });
}
