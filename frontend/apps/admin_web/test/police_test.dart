import 'package:admin_web/l10n/app_localizations.dart';
import 'package:admin_web/screens/police_screen.dart';
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/ui_kit.dart';

/// P1-ADM-12 (ADR-043): the owner only watches; Download appears once the certificate is uploaded.
void main() {
  testWidgets('download only for a verified tenant with a certificate', (tester) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final auth = GoTrueClient(url: 'http://auth.test', autoRefreshToken: false);
    final session = AppSession(api: ApiClient(auth: auth), auth: auth);
    Map<String, dynamic> row(String id, String status, String? cert) => {
          'id': id,
          'status': status,
          'submitted_at': '2026-12-09T10:00:00Z',
          'certificate_key': cert,
          'owner_seen_at': null,
          'occupants': {'name': 'Asha Patil', 'phone': '+919876543210'},
          'flats': {'number': '101', 'properties': {'name': 'Sunrise'}},
        };
    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: SingleChildScrollView(
          child: PoliceTable(
            session: session,
            onChanged: () {},
            list: [row('a', 'SUBMITTED', null), row('b', 'APPROVED', 'police/o/c.pdf')],
          ),
        ),
      ),
    ));
    expect(find.text('Submitted'), findsOneWidget);
    expect(find.text('Verified'), findsOneWidget);
    expect(find.byKey(const ValueKey('download-a')), findsNothing);
    expect(find.byKey(const ValueKey('download-b')), findsOneWidget);
    expect(find.text('+919876543210'), findsNWidgets(2));
  });
}
