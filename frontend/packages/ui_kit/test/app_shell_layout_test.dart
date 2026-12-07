import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/ui_kit.dart';

/// Full-window shell + dashboard-style body at the four checked window sizes (docs/uiux.md → Layout).
/// Any overflow fails the test; the asserts pin the breakpoints.
Widget _app({String productName = 'FlatDesk', String? logoUrl}) => MaterialApp(
  theme: buildAppTheme(),
  home: AppShell(
    productName: productName,
    logoUrl: logoUrl,
    menu: const [NavItem(DIcons.house, 'Dashboard', '/'), NavItem(DIcons.house, 'Flats', '/flats')],
    general: const [NavItem(DIcons.house, 'Settings', '/settings')],
    currentPath: '/',
    onNavigate: (_) {},
    title: 'Welcome',
    topBar: const TopBar(name: 'Ramesh Patil', role: 'Owner admin'),
    promo: PromoCard(title: 'Resident app', body: 'Invite residents', action: 'Invite', onAction: () {}),
    child: ListView(
      padding: panelPadding,
      children: [
        KpiGrid(
          children: [for (var i = 0; i < 8; i++) KpiCard(key: ValueKey('kpi$i'), label: 'KPI $i', value: '₹1,25,000', caption: i.isEven ? 'caption' : null)],
        ),
        const SizedBox(height: 16),
        Builder(
          builder: (context) {
            final chart = AppCard(
              key: const ValueKey('chart'),
              child: MonthBars(height: 280, labels: const ['Jan', 'Feb', 'Mar'], values: const [1, 2, 3], format: (v) => '$v'),
            );
            const top = AppCard(key: ValueKey('top'), child: Text('Top overdue flats'));
            return MediaQuery.sizeOf(context).width >= 1024
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 2, child: chart),
                      const SizedBox(width: 16),
                      const Expanded(child: top),
                    ],
                  )
                : Column(children: [chart, const SizedBox(height: 16), top]);
          },
        ),
      ],
    ),
  ),
);

void main() {
  for (final (w, h, cols, sidebar) in [(1280.0, 720.0, 3, true), (1440.0, 900.0, 4, true), (1920.0, 1080.0, 4, true), (768.0, 1024.0, 2, false)]) {
    testWidgets('shell fills ${w.toInt()}x${h.toInt()}', (tester) async {
      tester.view.physicalSize = Size(w, h);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      expect(find.text('Resident app').evaluate().isNotEmpty, sidebar, reason: 'sidebar only at ≥ 1024');
      expect(find.byTooltip('Menu').evaluate().isNotEmpty, !sidebar, reason: 'menu button only below 1024');

      // Panel reaches 16 px from the right edge: no grey margin, no device frame.
      final panelRight = tester.getTopRight(find.byType(TopBar)).dx;
      expect(panelRight, closeTo(w - 16, 0.5));

      // KPI columns: first row has `cols` cards of equal width and height.
      final first = tester.getRect(find.byKey(const ValueKey('kpi0')));
      final rowMates = [for (var i = 1; i < 8; i++) tester.getRect(find.byKey(ValueKey('kpi$i')))].where((r) => r.top == first.top).toList();
      expect(rowMates.length + 1, cols);
      for (final r in rowMates) {
        expect(r.width, closeTo(first.width, 0.5));
        expect(r.height, closeTo(first.height, 0.5));
      }

      // Chart 2/3, overdue 1/3 side by side at ≥ 1024; stacked below.
      final chart = tester.getRect(find.byKey(const ValueKey('chart')));
      final top = tester.getRect(find.byKey(const ValueKey('top')));
      if (sidebar) {
        expect(chart.top, top.top);
        expect(chart.width / (chart.width + top.width + 16), closeTo(2 / 3, 0.02));
      } else {
        expect(top.top, greaterThan(chart.bottom));
      }
    });
  }

  testWidgets('a long brand name and a logo fit the sidebar (P1-SET-05)', (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(productName: 'Shree Ganesh Residency Rentals Pvt Ltd', logoUrl: 'https://example.invalid/logo.png'));
    await tester.pump();

    expect(find.byKey(const ValueKey('brandLogo')), findsOneWidget);
    expect(find.text('Shree Ganesh Residency Rentals Pvt Ltd'), findsOneWidget);
    expect(find.text('FlatDesk'), findsNothing);
  });
}
