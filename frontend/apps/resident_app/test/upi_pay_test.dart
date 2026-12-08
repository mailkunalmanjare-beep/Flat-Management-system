import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resident_app/l10n/app_localizations.dart';
import 'package:resident_app/resident_session.dart';
import 'package:resident_app/screens/upi_pay.dart';
import 'package:ui_kit/ui_kit.dart';

/// ADR-037: pay the owner's UPI, then send screenshot + 12-digit UTR + amount for one bill.
void main() {
  late List<(String, Map<String, dynamic>)> sent;
  late ResidentSession session;
  late Map<String, dynamic> readAnswer;

  setUp(() {
    sent = [];
    readAnswer = {'ok': false, 'status': 'UNKNOWN'};
    final dio = Dio(BaseOptions(baseUrl: 'http://api.test'))
      ..interceptors.add(InterceptorsWrapper(onRequest: (o, h) {
        if (o.path.endsWith('/read')) {
          h.resolve(Response(requestOptions: o, statusCode: 200, data: readAnswer));
          return;
        }
        sent.add((o.path, Map<String, dynamic>.from(o.data as Map)));
        h.resolve(Response(requestOptions: o, statusCode: 201, data: {'id': 'p1'}));
      }));
    final auth = GoTrueClient(url: 'http://auth.test', autoRefreshToken: false);
    session = ResidentSession(AppSession(api: ApiClient(dio: dio, auth: auth), auth: auth));
  });

  Widget app(Widget child) => MaterialApp(
        theme: buildAppTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: child,
      );

  testWidgets('needs a screenshot and a 12-digit UTR, then sends one bill', (tester) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(UpiPayScreen(
      session: session,
      invoiceId: 'inv1',
      title: 'December rent',
      balance: 3870.97,
      upiId: 'owner@okaxis',
      pick: () async => 'proofs/org/shot.png',
    )));
    expect(find.text('owner@okaxis'), findsOneWidget);
    expect(find.text('₹3,870.97'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('utr')), '12345');
    await tester.tap(find.byKey(const ValueKey('sendProof')));
    await tester.pumpAndSettle();
    expect(find.text('Enter the 12-digit UTR'), findsOneWidget);
    expect(sent, isEmpty);

    await tester.enterText(find.byKey(const ValueKey('utr')), '123456789012');
    await tester.tap(find.byKey(const ValueKey('sendProof')));
    await tester.pumpAndSettle();
    expect(sent, isEmpty, reason: 'no screenshot yet');

    await tester.tap(find.byKey(const ValueKey('uploadScreenshot')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sendProof')));
    await tester.pumpAndSettle();
    expect(sent.single.$1, '/resident/payment-proofs');
    expect(sent.single.$2, {'invoiceId': 'inv1', 'amount': 3870.97, 'utr': '123456789012', 'fileKey': 'proofs/org/shot.png'});
  });

  testWidgets('a waiting screenshot hides Pay now; a rejected one shows the reason above it', (tester) async {
    final pay = FilledButton(onPressed: () {}, child: const Text('Pay now'));
    await tester.pumpWidget(app(Scaffold(body: ProofGate(proof: const {'status': 'PENDING', 'amount': 3870.97}, child: pay))));
    expect(find.text('Pay now'), findsNothing);
    expect(find.textContaining('waiting for owner'), findsOneWidget);

    await tester.pumpWidget(app(Scaffold(
        body: ProofGate(proof: const {'status': 'REJECTED', 'amount': 100, 'reject_reason': 'Amount not received'}, child: pay))));
    expect(find.text('Not accepted: Amount not received'), findsOneWidget);
    expect(find.text('Pay now'), findsOneWidget);
  });

  testWidgets('ADR-038: a read screenshot fills the UTR', (tester) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    readAnswer = {'ok': true, 'status': 'SUCCESS', 'utr': '412356789012', 'amount': 3870.97, 'paidAt': '2026-12-08T10:15', 'payeeUpi': 'owner@okaxis'};
    await tester.pumpWidget(app(UpiPayScreen(
      session: session,
      invoiceId: 'inv1',
      title: 'December rent',
      balance: 3870.97,
      upiId: 'owner@okaxis',
      pick: () async => 'proofs/org/shot.png',
    )));
    await tester.tap(find.byKey(const ValueKey('uploadScreenshot')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Read from screenshot'), findsOneWidget);
    expect(find.text('412356789012'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('sendProof')));
    await tester.pumpAndSettle();
    expect(sent.single.$2['utr'], '412356789012');
  });

  testWidgets('ADR-038: an unreadable screenshot asks to type the details', (tester) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(UpiPayScreen(
      session: session,
      invoiceId: 'inv1',
      title: 'December rent',
      balance: 3870.97,
      upiId: 'owner@okaxis',
      pick: () async => 'proofs/org/blurry.png',
    )));
    await tester.tap(find.byKey(const ValueKey('uploadScreenshot')));
    await tester.pumpAndSettle();
    expect(find.textContaining("Couldn't read the screenshot"), findsOneWidget);
  });
}
