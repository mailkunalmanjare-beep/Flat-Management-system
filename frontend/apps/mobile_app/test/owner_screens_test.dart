import 'dart:io';
import 'dart:ui' as ui;

import 'package:admin_web/app.dart';
import 'package:admin_web/screens/home_screen.dart';
import 'package:admin_web/screens/shell.dart' show AdminShell, parentOf, refreshShellCounts;
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import 'sample_server.dart';

/// MOB-03: every owner screen, tab and form with sample data on four phone widths (and as the website on a computer),
/// at normal and 130 % text. An overflow fails the test. `SHOTS=<folder> flutter test …` also saves a picture of each.
const _paths = [
  '/', '/flats', '/properties', '/properties/prop1', '/flats/flat31', '/flats/flat34', '/invoices', '/invoices/inv0', '/invoices/inv3', '/payments', //
  '/complaints', '/complaints/c1', '/complaints/c2', '/more', '/occupants', '/occupants/occ0', '/occupants/occ3', '/residents', '/notices', //
  '/expenses', '/reports', '/police', '/agreements', '/agreements/owner', '/agreements/apply?flat=flat31', '/settings', '/security',
];

/// Text (or `#tooltip`) to tap on a page, in order: the tabs inside a page, and the forms.
const _taps = <(String, String, List<String>)>[
  ('/', 'search', ['#Search']),
  ('/properties', 'add_property', ['Add property']),
  ('/properties/prop1', 'add_flats', ['Add flats']),
  ('/flats/flat31', 'lease', ['Lease']),
  ('/flats/flat31', 'charges', ['Charges']),
  ('/flats/flat31', 'invoices', ['Invoices']),
  ('/flats/flat31', 'payments', ['Payments']),
  ('/flats/flat31', 'complaints', ['Complaints']),
  ('/flats/flat31', 'edit', ['Edit flat']),
  ('/flats/flat31', 'add_charge', ['Charges', 'Add charge']),
  ('/flats/flat31', 'add_occupant', ['Lease', 'Add occupant']),
  ('/flats/flat31', 'move_out', ['Lease', 'Move out']),
  ('/flats/flat34', 'add_lease', ['Add lease']),
  ('/occupants', 'add', ['Add occupant']),
  ('/invoices', 'generate', ['Generate now']),
  ('/invoices', 'adhoc', ['Ad hoc invoice']),
  ('/invoices/inv0', 'record', ['Record payment']),
  ('/payments', 'approve', ['To approve (2)']),
  ('/complaints', 'new', ['New complaint']),
  ('/residents', 'invite', ['Invite tenant']),
  ('/residents', 'requests', ['Lease requests']),
  ('/notices', 'new', ['New notice']),
  ('/notices', 'log', ['Messages log']),
  ('/expenses', 'add', ['Add expense']),
  ('/police', 'details', ['Priyanka Raghunathan Deshmukh']),
  ('/agreements', 'details', ['Priyanka Raghunathan Deshmukh']),
  ('/settings', 'rules', ['Billing rules']),
  ('/settings', 'plan', ['Subscription']),
  ('/settings', 'audit', ['Audit log']),
];

void main() {
  late AppSession app;
  final shots = Platform.environment['SHOTS'];
  final down = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down && w.restorationId == null);

  setUpAll(() async {
    WidgetsApp.debugAllowBannerOverride = false;
    HttpOverrides.global = null; // talk to the sample server on this machine
    for (final family in ['Poppins', 'MaterialIcons']) {
      final loader = FontLoader(family);
      final files = family == 'Poppins'
          ? ['fonts/Poppins-Regular.ttf', 'fonts/Poppins-Medium.ttf', 'fonts/Poppins-SemiBold.ttf']
          : ['fonts/MaterialIcons-Regular.otf'];
      for (final f in files) {
        loader.addFont(rootBundle.load(f));
      }
      await loader.load();
    }
    sampleOwner = true;
    app = await sampleSession();
    await app.reload();
    // ignore: invalid_use_of_internal_member
    await Supabase.instance.client.realtime.connect(); // here, so its timers do not belong to one test
  });

  setUp(() => failEverything = false);

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 60; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
      await tester.pump(const Duration(milliseconds: 100));
      if (i > 3 && find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    }
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> start(WidgetTester tester, double width, {double scale = 1, double height = 780}) async {
    tester.view
      ..physicalSize = Size(width, height)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    refreshShellCounts(); // kept from the test before
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(RepaintBoundary(child: AdminApp(key: UniqueKey(), session: app)));
    await settle(tester);
    expect(find.byType(HomeScreen), findsOneWidget, reason: 'signed in as the sample owner');
  }

  /// The live updates of a closed page stop a little later.
  Future<void> finish(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(minutes: 1));
  }

  Future<void> show(WidgetTester tester, Finder target) async {
    if (target.evaluate().isEmpty) await tester.scrollUntilVisible(target, 200, scrollable: down.first);
    if (target.hitTestable().evaluate().isEmpty) await tester.ensureVisible(target.last);
    await tester.pump();
  }

  void go(WidgetTester tester, String path) => GoRouter.of(tester.element(find.byType(AdminShell).last)).go(path);
  String at(WidgetTester tester) => GoRouterState.of(tester.element(find.byType(AdminShell).last)).matchedLocation;

  Future<void> shot(WidgetTester tester, String name) async {
    if (shots == null) return;
    debugDisableShadows = false; // real shadows in the pictures
    for (final o in tester.allRenderObjects) {
      o.markNeedsPaint();
    }
    await tester.pump();
    final box = tester.renderObject<RenderRepaintBoundary>(find.byType(RepaintBoundary).first);
    await tester.runAsync(() async {
      final png = await (await box.toImage(pixelRatio: 1.5)).toByteData(format: ui.ImageByteFormat.png);
      File('$shots/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
    debugDisableShadows = true;
  }

  /// Rows further down are only laid out when they come into view.
  Future<void> scrollThrough(WidgetTester tester, String name) async {
    for (var i = 0; i < 12 && down.evaluate().isNotEmpty; i++) {
      await tester.drag(down.first, const Offset(0, -600), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 50));
      if (i < 3) await shot(tester, '${name}_${i + 2}');
    }
  }

  for (final width in [320.0, 360.0, 412.0, 600.0, 1280.0]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('every screen fits ${width.toInt()} px, text ×$scale', (tester) async {
        await start(tester, width, scale: scale);
        for (final path in _paths) {
          go(tester, path);
          await settle(tester);
          expect(tester.takeException(), isNull, reason: '$path at $width ×$scale');
          // the website on a computer keeps its menu
          expect(find.byType(PhoneFrame), width < 700 ? findsOneWidget : findsNothing, reason: path);
          final name = '${path == '/' ? 'home' : path.substring(1).replaceAll(RegExp(r'[/?=]'), '_')}_${width.toInt()}_$scale';
          await shot(tester, name);
          await scrollThrough(tester, name);
          expect(tester.takeException(), isNull, reason: '$path at $width ×$scale, scrolled');
        }
        await finish(tester);
      });

      if (width == 360 || width == 412) continue;
      testWidgets('tabs and forms fit ${width.toInt()} px, text ×$scale', (tester) async {
        for (final (path, what, taps) in _taps) {
          if (what == 'search' && width > 700) continue; // the website has its own search box
          await start(tester, width, scale: scale);
          go(tester, path);
          await settle(tester);
          final name = 'x${path.replaceAll('/', '_')}_${what}_${width.toInt()}_$scale';
          for (final tap in taps) {
            final target = tap.startsWith('#') ? find.byTooltip(tap.substring(1)) : find.text(tap);
            await show(tester, target);
            await tester.tap(target.hitTestable().last);
            await settle(tester);
          }
          expect(tester.takeException(), isNull, reason: name);
          await shot(tester, name);
          await scrollThrough(tester, name);
          expect(tester.takeException(), isNull, reason: '$name, scrolled');
          await finish(tester);
        }
      });
    }
  }

  test('where back goes', () {
    expect(parentOf('/'), isNull);
    expect(parentOf('/payments'), '/');
    expect(parentOf('/flats/x'), '/flats');
    expect(parentOf('/occupants/x'), '/occupants');
    expect(parentOf('/occupants'), '/more');
    expect(parentOf('/agreements/apply'), '/agreements');
  });

  testWidgets('back: an opened page closes, a page goes to its list, a tab goes Home, Home leaves the app', (tester) async {
    await start(tester, 360);
    final pops = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
      if (c.method == 'SystemNavigator.pop') pops.add(c.method);
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    Future<void> back() async {
      await tester.binding.handlePopRoute();
      await settle(tester);
    }

    // Home → an overdue flat → back on Home
    await show(tester, find.textContaining('301 · '));
    await tester.tap(find.textContaining('301 · ').first);
    await settle(tester);
    expect(at(tester), '/flats/flat31');
    await back();
    expect(at(tester), '/');

    await tester.tap(find.text('More'));
    await settle(tester);
    await tester.tap(find.text('Expenses'));
    await settle(tester);
    expect(at(tester), '/expenses');
    await back();
    expect(at(tester), '/more');

    go(tester, '/occupants/occ0'); // from a link: nothing underneath
    await settle(tester);
    await back();
    expect(at(tester), '/occupants');
    await back();
    await back();
    expect(at(tester), '/');
    expect(pops, isEmpty);
    await back();
    expect(pops, hasLength(1));
  });

  testWidgets('a form fills the screen, its button stays above the keyboard, back closes only the form', (tester) async {
    for (final (width, scale) in [(320.0, 1.3), (412.0, 1.0)]) {
      await start(tester, width, scale: scale);
      go(tester, '/invoices/inv0');
      await settle(tester);
      await show(tester, find.text('Record payment'));
      await tester.tap(find.text('Record payment'));
      await settle(tester);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await settle(tester);
      expect(tester.takeException(), isNull);
      final dialog = find.byType(AppDialog);
      expect(tester.getRect(find.descendant(of: dialog, matching: find.byType(FilledButton))).bottom, lessThanOrEqualTo(780 - 300));
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(dialog, findsNothing);
      expect(at(tester), '/invoices/inv0');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('no internet: the tabs stay, a plain message and Try again; pulling down keeps what is shown', (tester) async {
    await start(tester, 360);
    go(tester, '/invoices/inv4'); // not opened before, so not kept in memory
    failEverything = true;
    for (var i = 0; i < 4; i++) {
      await settle(tester); // the database library tries again by itself first
    }
    expect(find.byType(PhoneFrame), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    failEverything = false;
    await tester.tap(find.text('Try again'));
    await settle(tester);
    await settle(tester);
    expect(find.text('INV/2026/0036'), findsOneWidget);

    go(tester, '/invoices');
    await settle(tester);
    expect(find.text('INV/2026/0040'), findsOneWidget);
    failEverything = true;
    await tester.fling(find.text('INV/2026/0040'), const Offset(0, 400), 1200);
    for (var i = 0; i < 100 && find.byType(SnackBar).evaluate().isEmpty; i++) {
      await settle(tester);
    }
    expect(find.text('INV/2026/0040'), findsOneWidget);
    expect(find.byType(SnackBar), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await settle(tester);
  });

  testWidgets('from one flat to another shows the other one', (tester) async {
    await start(tester, 360);
    go(tester, '/flats/flat31');
    await settle(tester);
    go(tester, '/flats/flat32');
    await settle(tester);
    expect(find.text('302'), findsWidgets);
    expect(find.text('301'), findsNothing);
  });

  testWidgets('everything that can be tapped is at least 48 px high and wide, and has a name', (tester) async {
    final semantics = tester.ensureSemantics();
    await start(tester, 360);
    final bad = <String>[];
    for (final path in _paths) {
      go(tester, path);
      await settle(tester);
      // a text field reports only its line of text, although the whole box reacts: pages with one are left out
      final size = find.byType(EditableText).evaluate().isEmpty ? await androidTapTargetGuideline.evaluate(tester) : const Evaluation.pass();
      for (final e in [size, await labeledTapTargetGuideline.evaluate(tester)]) {
        if (!e.passed) bad.add('$path: ${e.reason}');
      }
    }
    await finish(tester);
    expect(bad, isEmpty, reason: bad.join('\n'));
    semantics.dispose();
  });
}
