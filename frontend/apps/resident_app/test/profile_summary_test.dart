import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resident_app/l10n/app_localizations.dart';
import 'package:resident_app/screens/profile_screen.dart';
import 'package:ui_kit/ui_kit.dart';

/// KYC: once saved, the details show as a summary with an Edit button.
void main() {
  testWidgets('saved details show as a summary; Edit opens the form', (tester) async {
    var edited = false;
    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: SingleChildScrollView(
          child: DetailsSummary(
            occ: const {
              'name': 'Rahul Sharma',
              'phone': '+919876543210',
              'permanent_address': '12 MG Road, Pune',
              'date_of_birth': '2005-12-29',
              'gender': 'M',
              'members_count': 2,
              'profile_submitted_at': '2026-12-08T00:01:25Z',
            },
            onEdit: () => edited = true,
          ),
        ),
      ),
    ));
    expect(find.text('Rahul Sharma'), findsOneWidget);
    expect(find.text('12 MG Road, Pune'), findsOneWidget);
    expect(find.text('Details saved'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('editDetails')));
    expect(edited, isTrue);
  });
}
