import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resident_app/l10n/app_localizations.dart';
import 'package:resident_app/resident_session.dart';
import 'package:resident_app/screens/agreement_screen.dart';
import 'package:resident_app/screens/notices_screen.dart';
import 'package:ui_kit/ui_kit.dart';

/// P2-RNT-11 (ADR-044): the tenant's part of the rent agreement.
void main() {
  late List<(String, Object?)> sent;
  late ResidentSession session;

  setUp(() {
    sent = [];
    final dio = Dio(BaseOptions(baseUrl: 'http://api.test'))
      ..interceptors.add(InterceptorsWrapper(onRequest: (o, h) {
        sent.add((o.path, o.data));
        h.resolve(Response(requestOptions: o, statusCode: 204));
      }));
    final auth = GoTrueClient(url: 'http://auth.test', autoRefreshToken: false);
    session = ResidentSession(AppSession(api: ApiClient(dio: dio, auth: auth), auth: auth));
  });

  Future<void> show(WidgetTester tester, Widget child, {Locale locale = const Locale('en')}) async {
    tester.view.physicalSize = const Size(900, 3600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ));
    await tester.pumpAndSettle();
  }

  const witness = {'name': 'Ravi', 'mobile': '+919800000001', 'address': 'Nagpur', 'aadhaarLast4': '4321', 'aadhaarKey': 'agreements/o/w.pdf'};
  const tenant = {
    'name': 'Asha Patil', 'mobile': '+919876543210', 'dateOfBirth': '1995-04-01', 'address': 'Nagpur', 'aadhaarLast4': '1234', 'panLast4': '123F', //
    'aadhaarKey': 'agreements/o/a.pdf', 'panKey': 'agreements/o/p.pdf', 'photoKey': 'agreements/o/f.jpg', 'addressProofKey': 'agreements/o/d.pdf',
  };

  Map<String, dynamic> view(String status, {String? fixBy, Map? tenantPart}) => {
        'flat': 'Sunrise · 101', 'propertyAddress': 'MG Road, Pune', //
        'prefill': {'name': 'Asha Patil', 'phone': '+919876543210', 'permanentAddress': 'Nagpur', 'dateOfBirth': '1995-04-01'},
        'agreement': {
          'id': 'a1', 'status': status, 'fixBy': fixBy, 'rejectReason': fixBy == null ? null : 'PAN is blurry', //
          'ownerPart': {
            'terms': {'startDate': '2026-12-01', 'endDate': '2027-10-31', 'months': 11, 'rent': 15000, 'deposit': 50000},
            'owner': {'name': 'Owner One', 'mobile': '+919800000000', 'aadhaarLast4': '9999'},
          },
          'tenantPart': tenantPart,
          'agreementKey': status == 'REGISTERED' ? 'agreements/o/r.pdf' : null,
        },
      };

  testWidgets('waiting for the tenant: terms are shown, the owner\'s ID is not', (tester) async {
    await show(tester, AgreementView(session: session, view: view('WAITING_TENANT'), onFill: () {}));
    expect(find.text('₹15,000'), findsOneWidget);
    expect(find.text('Owner One'), findsOneWidget);
    expect(find.text('9999'), findsNothing);
    expect(find.text('Aadhaar card'), findsNothing);
    expect(find.byKey(const ValueKey('fillAgreement')), findsOneWidget);
  });

  testWidgets('only the one who must fix it can edit; download once registered', (tester) async {
    final part = {'tenant': tenant, 'witness': witness};
    await show(tester, AgreementView(session: session, view: view('REJECTED', fixBy: 'OWNER', tenantPart: part), onFill: () {}));
    expect(find.byKey(const ValueKey('fillAgreement')), findsNothing);
    await show(tester, AgreementView(session: session, view: view('REJECTED', fixBy: 'TENANT', tenantPart: part), onFill: () {}));
    expect(find.byKey(const ValueKey('fillAgreement')), findsOneWidget);
    expect(find.byKey(const ValueKey('downloadAgreement')), findsNothing);
    await show(tester, AgreementView(session: session, view: view('REGISTERED', tenantPart: part), onFill: () {}));
    expect(find.byKey(const ValueKey('downloadAgreement')), findsOneWidget);
  });

  testWidgets('nothing is sent without the documents', (tester) async {
    await show(tester, AgreementForm(session: session, view: view('WAITING_TENANT'), onDone: () {}));
    expect(find.text('Asha Patil'), findsOneWidget, reason: 'prefilled from the tenant record');
    expect(find.text('9876543210'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('agreementConfirm')));
    await tester.tap(find.byKey(const ValueKey('submitAgreement')));
    await tester.pumpAndSettle();
    expect(sent, isEmpty);
    expect(find.text('Upload this document'), findsNWidgets(5)); // tenant: 4, witness: Aadhaar
  });

  testWidgets('a fixed part is sent again, after the declaration is ticked', (tester) async {
    var done = false;
    await show(tester,
        AgreementForm(session: session, view: view('REJECTED', fixBy: 'TENANT', tenantPart: {'tenant': tenant, 'witness': witness}), onDone: () => done = true));
    await tester.tap(find.byKey(const ValueKey('submitAgreement')));
    await tester.pumpAndSettle();
    expect(sent, isEmpty);
    await tester.tap(find.byKey(const ValueKey('agreementConfirm')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('submitAgreement')));
    await tester.pumpAndSettle();
    expect(sent.single.$1, '/resident/rent-agreement/a1');
    final body = sent.single.$2! as Map;
    expect((body['tenant'] as Map)['mobile'], '+919876543210');
    expect((body['tenant'] as Map)['addressProofKey'], 'agreements/o/d.pdf');
    expect((body['witness'] as Map)['aadhaarKey'], 'agreements/o/w.pdf');
    expect(done, isTrue);
  });

  testWidgets('Hindi and Marathi show the same screen', (tester) async {
    for (final (code, text) in [('hi', 'मेरी जानकारी जोड़ें'), ('mr', 'माझी माहिती जोडा')]) {
      await show(tester, AgreementView(session: session, view: view('WAITING_TENANT'), onFill: () {}), locale: Locale(code));
      expect(find.text(text), findsOneWidget);
    }
  });

  test('an agreement notification opens the rent agreement', () {
    expect(NotificationsScreen.linkOf({'type': 'AGREEMENT'}), '/more/agreement');
  });
}
