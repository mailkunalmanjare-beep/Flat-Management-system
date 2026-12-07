import 'package:admin_web/data/properties.dart';
import 'package:admin_web/l10n/app_localizations.dart';
import 'package:admin_web/screens/add_flats_dialog.dart';
import 'package:admin_web/screens/building_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget app(Widget child) => MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    );

FlatRow flat(String number, int? floor, {String status = 'VACANT', String? block}) =>
    FlatRow.fromJson({'id': number, 'block_id': block, 'number': number, 'floor': floor, 'type': '1BHK', 'status': status});

void main() {
  test('planFlats numbers each floor, smallest type first, ground as 001', () {
    // 1RK 1BHK 2BHK 3BHK 4BHK SHOP
    final plan = planFlats({
      2: [0, 0, 0, 1, 0, 0],
      0: [0, 0, 0, 0, 0, 2],
      1: [1, 0, 1, 0, 0, 0],
      12: [0, 1, 0, 0, 0, 0],
    }, const {});
    expect([for (final f in plan) '${f.number} ${f.floor} ${f.type}'],
        ['001 0 SHOP', '002 0 SHOP', '101 1 1RK', '102 1 2BHK', '201 2 3BHK', '1201 12 1BHK']);
  });

  test('planFlats skips numbers already used', () {
    final plan = planFlats({1: [0, 2, 0, 0, 0, 0]}, {'101', '103'});
    expect([for (final f in plan) f.number], ['102', '104']);
  });

  Future<List<NewFlat>? Function()> open(WidgetTester tester, Size size,
      {int? max, List<FlatRow> flats = const [], String? blockId}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    List<NewFlat>? saved;
    await tester.pumpWidget(app(AddFlatsDialog(
      propertyName: 'Tower',
      blocks: [BlockRow.fromJson({'id': 'b1', 'name': 'A'})],
      flats: flats,
      blockId: blockId,
      planRoom: Future.value((used: 0, max: max)),
      onSave: ({blockId, newBlockName, required flats}) async => saved = flats,
    )));
    await tester.pumpAndSettle();
    return () => saved;
  }

  Future<void> tapVisible(WidgetTester tester, Finder f) async {
    await tester.ensureVisible(f);
    await tester.tap(f);
    await tester.pump();
  }

  Future<void> fill(WidgetTester tester, {required String total, required String floors}) async {
    await tester.enterText(find.widgetWithText(TextField, 'How many flats?'), total);
    await tester.enterText(find.widgetWithText(TextField, 'How many floors?'), floors);
    await tester.pump();
  }

  bool createEnabled(WidgetTester tester) => tester.widget<FilledButton>(find.byType(FilledButton)).enabled;

  for (final size in const [Size(1400, 900), Size(390, 800)]) {
    testWidgets('Create unlocks when the total matches; copy fills floors above (${size.width})', (tester) async {
      final saved = await open(tester, size);
      await fill(tester, total: '4', floors: '2');
      await tapVisible(tester, find.byTooltip('More 1BHK, Floor 1'));
      await tapVisible(tester, find.byTooltip('More 2BHK, Floor 1'));
      expect(find.textContaining('2 more to place'), findsOneWidget);
      expect(createEnabled(tester), isFalse);

      await tapVisible(tester, find.byKey(const ValueKey('copy1')));
      expect(find.text('4 of 4 flats placed'), findsOneWidget);
      await tapVisible(tester, find.byTooltip('More 1RK, Floor 2'));
      expect(find.textContaining('1 too many'), findsOneWidget);
      expect(createEnabled(tester), isFalse);
      await tapVisible(tester, find.byTooltip('Fewer 1RK, Floor 2'));

      expect(createEnabled(tester), isTrue);
      await tester.tap(find.text('Create 4 flats'));
      await tester.pump();
      expect([for (final f in saved()!) '${f.number} ${f.type}'], ['101 1BHK', '102 2BHK', '201 1BHK', '202 2BHK']);
    });
  }

  testWidgets('warns and stays locked past the plan limit', (tester) async {
    await open(tester, const Size(1400, 900), max: 1);
    await fill(tester, total: '2', floors: '1');
    await tapVisible(tester, find.byTooltip('More 1BHK, Floor 1'));
    await tapVisible(tester, find.byTooltip('More 1BHK, Floor 1'));
    expect(find.textContaining('your plan allows 1'), findsOneWidget);
    expect(createEnabled(tester), isFalse);
  });

  testWidgets('a number used in another block is still free here', (tester) async {
    final saved = await open(tester, const Size(1400, 900), flats: [flat('101', 1), flat('102', 1, block: 'b1')], blockId: 'b1');
    await fill(tester, total: '2', floors: '1');
    await tapVisible(tester, find.byTooltip('More 1BHK, Floor 1'));
    await tapVisible(tester, find.byTooltip('More 1BHK, Floor 1'));
    await tester.tap(find.text('Create 2 flats'));
    await tester.pump();
    expect([for (final f in saved()!) f.number], ['101', '103']);
  });

  testWidgets('building view: top floor first, no-floor flats last, taps open the flat', (tester) async {
    String? opened;
    await tester.pumpWidget(app(SingleChildScrollView(
      child: BuildingView(
        title: 'A',
        flats: [flat('001', 0), flat('X', null), flat('201', 2, status: 'OCCUPIED'), flat('101', 1)],
        matches: (f) => f.status == 'OCCUPIED',
        onOpen: (f) => opened = f.number,
      ),
    )));
    double y(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(y('Floor 2') < y('Floor 1') && y('Floor 1') < y('Ground') && y('Ground') < y('Other'), isTrue);
    expect(find.text('4 flats · 1 occupied · 3 vacant'), findsOneWidget);
    await tester.tap(find.text('201'));
    expect(opened, '201');
  });
}
