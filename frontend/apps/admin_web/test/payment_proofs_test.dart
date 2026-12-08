import 'package:admin_web/l10n/app_localizations.dart';
import 'package:admin_web/screens/payment_proofs.dart';
import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/ui_kit.dart';

/// ADR-037: the owner approves a resident's UPI screenshot, or rejects it with a reason.
void main() {
  late List<(String, Object?)> sent;
  late ApiClient api;

  setUp(() {
    sent = [];
    final dio = Dio(BaseOptions(baseUrl: 'http://api.test'))
      ..interceptors.add(InterceptorsWrapper(onRequest: (o, h) {
        sent.add((o.path, o.data));
        h.resolve(Response(requestOptions: o, statusCode: 200, data: <String, dynamic>{}));
      }));
    final auth = GoTrueClient(url: 'http://auth.test', autoRefreshToken: false);
    api = ApiClient(dio: dio, auth: auth);
  });

  const proof = {
    'id': 'p1',
    'amount': 3870.97,
    'utr': '123456789012',
    'file_key': 'proofs/o/x.png',
    'created_at': '2026-12-08T10:00:00Z',
    'occupants': {'name': 'ganesh'},
    'flats': {'number': '101', 'properties': {'name': 'Sai Heights'}},
    'invoices': {'invoice_no': 'INV-1', 'period': '2026-12'},
  };

  Widget app(VoidCallback onDone) => MaterialApp(
        theme: buildAppTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: SingleChildScrollView(child: ProofCards(api: api, rows: const [proof], onDone: onDone))),
      );

  testWidgets('reject needs a reason, then sends it', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var done = false;
    await tester.pumpWidget(app(() => done = true));
    expect(find.textContaining('ganesh · Sai Heights · 101'), findsOneWidget);
    expect(find.textContaining('UTR 123456789012'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('rejectProof-p1')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Reject payment'));
    await tester.pumpAndSettle();
    expect(sent, isEmpty);

    await tester.enterText(find.byKey(const ValueKey('rejectPaymentReason')), 'Amount not received');
    await tester.tap(find.widgetWithText(FilledButton, 'Reject payment'));
    await tester.pumpAndSettle();
    expect(sent.single.$1, '/payment-proofs/p1/reject');
    expect(sent.single.$2, {'reason': 'Amount not received'});
    expect(done, isTrue);
  });

  testWidgets('approve asks to confirm, then posts', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var done = false;
    await tester.pumpWidget(app(() => done = true));
    await tester.tap(find.byKey(const ValueKey('approveProof-p1')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Did you receive it'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Approve payment').last);
    await tester.pumpAndSettle();
    expect(sent.single.$1, '/payment-proofs/p1/approve');
    expect(done, isTrue);
  });

  testWidgets('ADR-038: AI warnings show as chips; a clean read shows verified', (tester) async {
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const Scaffold(
        body: Column(children: [
          AiCheck(read: {'ok': true, 'utr': '123456789012'}, flags: []),
          AiCheck(read: {'ok': true, 'utr': '999999999999', 'payeeUpi': 'x@ybl'}, flags: ['UTR_CHANGED', 'PAYEE_MISMATCH']),
          AiCheck(read: null, flags: ['READ_FAILED']),
        ]),
      ),
    ));
    expect(find.text('Screenshot verified ✓'), findsOneWidget);
    expect(find.text('UTR changed by resident (screenshot: 999999999999)'), findsOneWidget);
    expect(find.text('Paid to another UPI ID (x@ybl)'), findsOneWidget);
    expect(find.text("Couldn't verify screenshot"), findsOneWidget);
  });
}
