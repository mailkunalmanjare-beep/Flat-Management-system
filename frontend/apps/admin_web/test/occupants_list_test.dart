import 'package:admin_web/l10n/app_localizations.dart';
import 'package:admin_web/screens/money_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

/// P1-OCC-01: a row shows name, mobile, flat and a call button; tapping it opens the tenant's own page.
void main() {
  testWidgets('occupant row: details + call, tap opens /occupants/<id>', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(routes: [
      GoRoute(
        path: '/',
        builder: (context, _) => Scaffold(
          body: OccupantRow(
            o: const {
              'id': 'o1',
              'name': 'Rahul Sharma',
              'phone': '+919876543210',
              'status': 'ACTIVE',
              'flats': {'number': '905', 'blocks': {'name': 'A'}, 'properties': {'name': 'Green Park'}},
              'leases': [],
              'invoices': [],
            },
            onTap: () => context.push('/occupants/o1'),
          ),
        ),
      ),
      GoRoute(path: '/occupants/:id', builder: (_, s) => Text('page ${s.pathParameters['id']}')),
    ]);
    await tester.pumpWidget(MaterialApp.router(
      theme: buildAppTheme(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
    ));
    await tester.pumpAndSettle();

    expect(find.text('Rahul Sharma'), findsOneWidget);
    expect(find.text('+919876543210'), findsOneWidget);
    expect(find.text('A-905 · Green Park'), findsOneWidget);
    expect(find.byKey(const ValueKey('callo1')), findsOneWidget);

    await tester.tap(find.text('Rahul Sharma'));
    await tester.pumpAndSettle();
    expect(find.text('page o1'), findsOneWidget);
  });
}
