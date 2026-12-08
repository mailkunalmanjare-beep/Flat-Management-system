import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resident_app/l10n/app_localizations.dart';
import 'package:resident_app/screens/home_screen.dart';

Widget _app(Widget child) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    );

void main() {
  testWidgets('ADR-036: the 4 KYC stages', (tester) async {
    for (final (status, text) in [
      ('NOT_SUBMITTED', 'Complete your KYC'),
      ('SUBMITTED', 'KYC under review'),
      ('APPROVED', 'KYC verified ✓'),
    ]) {
      await tester.pumpWidget(_app(KycBanner(status: status, onTap: () {})));
      expect(find.text(text), findsOneWidget, reason: status);
    }
    await tester.pumpWidget(_app(KycBanner(status: 'REJECTED', reason: 'PAN blurry', onTap: () {})));
    expect(find.text('KYC rejected'), findsOneWidget);
    expect(find.text('PAN blurry'), findsOneWidget);
    expect(find.text('Fix now'), findsOneWidget);
  });
}
