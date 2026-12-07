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

  Future<void> floors(WidgetTester tester, String n, {bool ground = false}) async {
    await tester.enterText(find.widgetWithText(TextField, 'How many floors?'), n);
    if (ground) await tester.tap(find.text('Has a ground floor'));
    await tester.pump();
  }

  bool createEnabled(WidgetTester tester) => tester.widget<FilledButton>(find.byType(FilledButton)).enabled;
  const each = 'Flats on each floor';

  for (final size in const [Size(1400, 900), Size(390, 800)]) {
    testWidgets('one row of types fills every floor; one floor can differ (${size.width})', (tester) async {
      final saved = await open(tester, size);
      expect(createEnabled(tester), isFalse);
      await floors(tester, '2', ground: true);
      await tapVisible(tester, find.byTooltip('More 1BHK, $each'));
      await tapVisible(tester, find.byTooltip('More 2BHK, $each'));
      expect(find.text('Create 6 flats'), findsOneWidget);
      expect(find.text('Preview · 6 flats'), findsOneWidget);

      // Floor 2 gets one shop more; "Same as other floors" undoes it
      await tapVisible(tester, find.byKey(const ValueKey('edit2')));
      await tapVisible(tester, find.byTooltip('More Shop, Floor 2'));
      expect(find.text('Create 7 flats'), findsOneWidget);
      expect(find.text('Own layout'), findsOneWidget);
      await tapVisible(tester, find.text('Same as other floors'));
      expect(find.text('Create 6 flats'), findsOneWidget);

      await tapVisible(tester, find.byKey(const ValueKey('edit2')));
      await tapVisible(tester, find.byTooltip('More Shop, Floor 2'));
      await tapVisible(tester, find.text('Create 7 flats'));
      expect([for (final f in saved()!) '${f.number} ${f.type}'],
          ['001 1BHK', '002 2BHK', '101 1BHK', '102 2BHK', '201 1BHK', '202 2BHK', '203 SHOP']);
    });
  }

  testWidgets('warns and stays locked past the plan limit', (tester) async {
    await open(tester, const Size(1400, 900), max: 1);
    await floors(tester, '1');
    await tapVisible(tester, find.byTooltip('More 1BHK, $each'));
    await tapVisible(tester, find.byTooltip('More 1BHK, $each'));
    expect(find.textContaining('your plan allows 1'), findsOneWidget);
    expect(createEnabled(tester), isFalse);
  });

  testWidgets('a number used in another block is still free here', (tester) async {
    final saved = await open(tester, const Size(1400, 900), flats: [flat('101', 1), flat('102', 1, block: 'b1')], blockId: 'b1');
    await floors(tester, '1');
    await tapVisible(tester, find.byTooltip('More 1BHK, $each'));
    await tapVisible(tester, find.byTooltip('More 1BHK, $each'));
    expect(find.text('Numbers already used in this block are skipped.'), findsOneWidget);
    await tester.tap(find.text('Create 2 flats'));
    await tester.pump();
    expect([for (final f in saved()!) f.number], ['101', '103']);
  });

  testWidgets('building view menus: rename/delete block, edit flat, occupied flat cannot be deleted', (tester) async {
    final calls = <String>[];
    await tester.pumpWidget(app(SingleChildScrollView(
      child: BuildingView(
        title: 'A',
        flats: [flat('101', 1), flat('102', 1, status: 'OCCUPIED')],
        matches: (_) => true,
        onOpen: (f) => calls.add('open ${f.number}'),
        onRenameBlock: () => calls.add('rename'),
        onDeleteBlock: () => calls.add('delete block'),
        onEditFlat: (f) => calls.add('edit ${f.number}'),
        onDeleteFlat: (f) => calls.add('delete ${f.number}'),
      ),
    )));
    await tester.tap(find.byTooltip('Block options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rename block'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('flatMenu101')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('flatMenu102')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('End the lease before deleting this flat'), warnIfMissed: false);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    expect(calls, ['rename', 'delete 101', 'edit 102']);
  });

  testWidgets('no-block group: its menu deletes all its flats', (tester) async {
    var deleted = false;
    await tester.pumpWidget(app(SingleChildScrollView(
      child: BuildingView(
        title: 'Green Park',
        flats: [flat('101', 1)],
        matches: (_) => true,
        onOpen: (_) {},
        onDeleteAll: () => deleted = true,
      ),
    )));
    await tester.tap(find.byTooltip('Block options'));
    await tester.pumpAndSettle();
    expect(find.text('Rename block'), findsNothing);
    await tester.tap(find.text('Delete all flats'));
    await tester.pumpAndSettle();
    expect(deleted, isTrue);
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
