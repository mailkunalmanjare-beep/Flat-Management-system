import 'package:admin_web/l10n/app_localizations.dart';
import 'package:admin_web/screens/occupant_dialogs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/ui_kit.dart';

/// ADR-033: after an invite the owner sees the exact name, the mobile and the PIN to pass on.
void main() {
  testWidgets('the invite dialog shows name, mobile and PIN', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showInviteCreated(context,
                name: 'Rahul Sharma', phone: '+919876543210', invite: {'id': 'i1', 'appUrl': 'https://app.test', 'pin': '4821'}),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Rahul Sharma'), findsOneWidget);
    expect(find.text('+919876543210'), findsOneWidget);
    expect(find.text('4821'), findsOneWidget);
    expect(find.textContaining('exactly like this'), findsOneWidget);
  });
}
