import 'dart:io';
import 'dart:ui' as ui;

import 'package:admin_web/app.dart';
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:resident_app/app.dart';
import 'package:resident_app/resident_session.dart';
import 'package:resident_app/screens/home_screen.dart';
import 'package:resident_app/screens/more_screen.dart' show appLocale;
import 'package:resident_app/screens/upi_pay.dart';
import 'package:resident_app/screens/widgets.dart' show ResidentShell, isOffline;
import 'package:ui_kit/ui_kit.dart';

import 'sample_server.dart';

/// MOB-03: every tenant screen with sample data on four phone widths, at normal and 130 % text, in three languages.
/// An overflow fails the test. `SHOTS=<folder> flutter test …` also saves a picture of each screen.
const _paths = [
  '/', '/bills', '/bills/bill0', '/payments', '/payments/pay2', '/pay', '/complaints', '/complaints/new', '/complaints/c1', //
  '/complaints/c2', '/notices', '/notifications', '/more', '/more/profile', '/more/family', '/more/lease', '/more/documents', '/more/police', '/more/agreement',
];

void main() {
  late AppSession app;
  final shots = Platform.environment['SHOTS'];

  setUpAll(() async {
    WidgetsApp.debugAllowBannerOverride = false;
    HttpOverrides.global = null; // talk to the sample server on this machine
    for (final family in ['Poppins', 'MaterialIcons']) {
      final loader = FontLoader(family);
      final files = family == 'Poppins' ? ['fonts/Poppins-Regular.ttf', 'fonts/Poppins-Medium.ttf', 'fonts/Poppins-SemiBold.ttf'] : ['fonts/MaterialIcons-Regular.otf'];
      for (final f in files) {
        loader.addFont(rootBundle.load(f));
      }
      await loader.load();
    }
    app = await sampleSession();
    await app.reload();
    // ignore: invalid_use_of_internal_member
    await Supabase.instance.client.realtime.connect(); // here, so its timers do not belong to one test
  });

  setUp(() {
    failEverything = false;
    policeStatus = 'REJECTED';
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 60; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
      await tester.pump(const Duration(milliseconds: 100));
      if (i > 3 && find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
    }
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> start(WidgetTester tester, double width, {double scale = 1, String lang = 'en', double height = 780}) async {
    tester.view
      ..physicalSize = Size(width, height)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    appLocale.value = Locale(lang);
    final session = ResidentSession(app);
    addTearDown(session.dispose);
    await tester.pumpWidget(RepaintBoundary(child: ResidentApp(session: session)));
    await settle(tester);
    expect(find.byType(HomeScreen), findsOneWidget, reason: 'signed in as the sample tenant');
  }

  void go(WidgetTester tester, String path) => GoRouter.of(tester.element(find.byType(ResidentShell).last)).go(path);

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

  for (final width in [320.0, 360.0, 412.0, 600.0, 1280.0]) {
    for (final scale in [1.0, 1.3]) {
      for (final lang in ['en', 'hi', 'mr']) {
        testWidgets('every screen fits ${width.toInt()} px, text ×$scale, $lang', (tester) async {
          await start(tester, width, scale: scale, lang: lang);
          for (final path in _paths) {
            go(tester, path);
            await settle(tester);
            final at = '$path at $width ×$scale $lang';
            expect(tester.takeException(), isNull, reason: at);
            expect(find.byType(PhoneFrame), width < 700 ? findsOneWidget : findsNothing, reason: at); // the website on a computer keeps its menu
            final name = '${path == '/' ? 'home' : path.substring(1).replaceAll('/', '_')}_${width.toInt()}_${scale}_$lang';
            await shot(tester, name);
            // scroll to the end: rows further down are only laid out when they come into view
            final lists = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down && w.restorationId == null);
            if (lists.evaluate().isNotEmpty) {
              for (var i = 0; i < 12; i++) {
                await tester.drag(lists.first, const Offset(0, -600), warnIfMissed: false);
                await tester.pump(const Duration(milliseconds: 50));
                if (i == 0) await shot(tester, '${name}_2');
              }
              expect(tester.takeException(), isNull, reason: '$at, scrolled');
            }
          }
        });
      }
    }
  }

  String at(WidgetTester tester) => GoRouterState.of(tester.element(find.byType(ResidentShell).last)).matchedLocation;

  testWidgets('back: an opened page closes, a page goes to its tab, a tab goes Home, Home leaves the app', (tester) async {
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

    await tester.tap(find.text('More'));
    await settle(tester);
    await tester.scrollUntilVisible(find.text('My lease'), 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('My lease'));
    await settle(tester);
    expect(find.text('Lease period'), findsOneWidget);
    await back();
    expect(at(tester), '/more');

    go(tester, '/more/documents'); // from a link: nothing underneath
    await settle(tester);
    await back();
    expect(at(tester), '/more');
    await back();
    expect(at(tester), '/');
    expect(pops, isEmpty);
    await back();
    expect(pops, hasLength(1));
  });

  testWidgets('a form fills the screen, its button stays above the keyboard, back closes only the form', (tester) async {
    for (final (width, scale) in [(320.0, 1.3), (412.0, 1.0)]) {
      await start(tester, width, scale: scale);
      go(tester, '/more/family');
      await settle(tester);
      await tester.tap(find.byType(FloatingActionButton));
      await settle(tester);
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await settle(tester);
      expect(tester.takeException(), isNull);
      final dialog = find.byType(AppDialog);
      expect(tester.getRect(find.descendant(of: dialog, matching: find.byType(FilledButton))).bottom, lessThanOrEqualTo(780 - 300));
      await shot(tester, 'form_${width.toInt()}');
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(dialog, findsNothing);
      expect(at(tester), '/more/family');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('no internet: the tabs stay, a plain message and Retry; pulling down keeps what is shown', (tester) async {
    await start(tester, 360);
    go(tester, '/complaints/c1'); // not kept in memory
    failEverything = true;
    for (var i = 0; i < 4; i++) {
      await settle(tester); // the database library tries again by itself first
    }
    expect(find.text('Retry'), findsOneWidget);
    expect(find.byType(PhoneFrame), findsOneWidget);
    failEverything = false;
    await tester.tap(find.text('Retry'));
    await settle(tester);
    await settle(tester);
    expect(find.textContaining('Kitchen sink'), findsOneWidget);

    go(tester, '/bills');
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

  test('lost connections are recognised', () {
    expect(isOffline(const SocketException('Failed host lookup')), isTrue);
    expect(isOffline(ApiFailure('NETWORK', '')), isTrue);
    expect(isOffline(ApiFailure('PHONE_INVALID', '')), isFalse);
  });

  testWidgets('from one complaint to another shows the other one', (tester) async {
    await start(tester, 360);
    go(tester, '/complaints/c1');
    await settle(tester);
    go(tester, '/complaints/c2');
    await settle(tester);
    expect(find.text('Lift stops between floors'), findsOneWidget);
  });

  testWidgets('everything that can be tapped is at least 48 px high and wide, and has a name', (tester) async {
    final semantics = tester.ensureSemantics();
    await start(tester, 360);
    for (final path in _paths) {
      go(tester, path);
      await settle(tester);
      // a text field reports only its line of text, although the whole box reacts: pages with one are left out
      if (find.byType(EditableText).evaluate().isEmpty) await expectLater(tester, meetsGuideline(androidTapTargetGuideline), reason: path);
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline), reason: path);
    }
    semantics.dispose();
  });

  testWidgets('paying by UPI and the rent agreement and police forms fit', (tester) async {
    for (final (width, lang) in [(320.0, 'hi'), (320.0, 'mr'), (412.0, 'en')]) {
      await start(tester, width, scale: 1.3, lang: lang);
      for (final (path, key) in [('/more/agreement', 'fillAgreement'), ('/more/police', 'resubmitPolice'), ('/pay', 'payByUpi')]) {
        go(tester, path);
        await settle(tester);
        await tester.scrollUntilVisible(find.byKey(ValueKey(key)), 200, scrollable: find.byType(Scrollable).first);
        await tester.pump();
        await tester.tap(find.byKey(ValueKey(key)));
        await settle(tester);
        await settle(tester);
        await shot(tester, '${key}_${width.toInt()}_$lang');
        for (var i = 0; i < 8; i++) {
          await tester.drag(find.byType(Scrollable).first, const Offset(0, -500), warnIfMissed: false);
          await tester.pump(const Duration(milliseconds: 50));
        }
        await shot(tester, '${key}_${width.toInt()}_${lang}_2');
        expect(tester.takeException(), isNull, reason: '$key $width $lang');
      }
      expect(find.byType(UpiPayScreen), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('the login page fits small phones', (tester) async {
    for (final (width, scale) in [(320.0, 1.3), (360.0, 1.0), (412.0, 1.0)]) {
      tester.view
        ..physicalSize = Size(width, 780)
        ..devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final auth = GoTrueClient(url: 'http://auth.test', autoRefreshToken: false);
      final out = AppSession(api: app.api, auth: auth);
      await tester.pumpWidget(RepaintBoundary(child: AdminApp(session: out, residentSignIn: (_) async {})));
      await out.reload();
      await settle(tester);
      await shot(tester, 'login_${width.toInt()}');
      await tester.tap(find.text('Resident'));
      await settle(tester);
      await shot(tester, 'login_resident_${width.toInt()}');
      expect(find.byKey(const ValueKey('residentSignIn')), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'login $width');
      await tester.pumpWidget(const SizedBox());
      out.dispose();
    }
  });
}
