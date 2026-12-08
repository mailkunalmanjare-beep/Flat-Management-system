import 'package:admin_web/l10n/app_localizations.dart';
import 'package:admin_web/screens/occupant_kyc.dart';
import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/ui_kit.dart';

/// ADR-036: the owner decides a submitted KYC once; a rejection needs a reason.
void main() {
  late List<(String, Map<String, dynamic>)> sent;
  late ApiClient api;

  setUp(() {
    sent = [];
    final dio = Dio(BaseOptions(baseUrl: 'http://api.test'))
      ..interceptors.add(InterceptorsWrapper(onRequest: (o, h) {
        sent.add((o.path, Map<String, dynamic>.from(o.data as Map)));
        h.resolve(Response(requestOptions: o, statusCode: 204));
      }));
    final auth = GoTrueClient(url: 'http://auth.test', autoRefreshToken: false);
    api = ApiClient(dio: dio, auth: auth);
  });

  Widget app(Map<String, dynamic> o, VoidCallback onDone) => MaterialApp(
        theme: buildAppTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: KycReviewCard(api: api, o: o, onDone: onDone)),
      );

  testWidgets('submitted: reject asks for a reason and sends it', (tester) async {
    var done = false;
    await tester.pumpWidget(app({'id': 'o1', 'name': 'Rahul', 'kyc_status': 'SUBMITTED'}, () => done = true));
    expect(find.text('KYC submitted — waiting for your review'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('rejectKyc')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Reject KYC'));
    await tester.pumpAndSettle();
    expect(sent, isEmpty, reason: 'no reason, nothing sent');

    await tester.enterText(find.byKey(const ValueKey('rejectReason')), 'PAN photo blurry');
    await tester.tap(find.widgetWithText(FilledButton, 'Reject KYC'));
    await tester.pumpAndSettle();
    expect(sent.single.$1, '/occupants/o1/kyc/review');
    expect(sent.single.$2, {'approve': false, 'reason': 'PAN photo blurry'});
    expect(done, isTrue);
  });

  testWidgets('approved or not submitted: no buttons, just the state', (tester) async {
    await tester.pumpWidget(app({'id': 'o1', 'name': 'Rahul', 'kyc_status': 'REJECTED', 'kyc_reject_reason': 'PAN blurry'}, () {}));
    expect(find.text('KYC rejected: PAN blurry'), findsOneWidget);
    expect(find.byKey(const ValueKey('approveKyc')), findsNothing);
  });
}
