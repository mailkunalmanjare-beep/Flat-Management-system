import 'package:admin_web/data/properties.dart';
import 'package:admin_web/l10n/app_localizations.dart';
import 'package:admin_web/screens/building_view.dart';
import 'package:admin_web/screens/occupant_dialogs.dart';
import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/ui_kit.dart';

/// "Invite tenant" must never leave a tenant without a lease (the flat stayed Vacant and had no rent agreement).
void main() {
  late List<(String, Map)> sent;
  late bool inviteFails;

  setUp(() => (sent, inviteFails) = ([], false));

  Widget app(Widget Function(BuildContext) body) => MaterialApp(
        theme: buildAppTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: Builder(builder: body)),
      );

  Future<void> open(WidgetTester tester, {required String status, List<Map<String, dynamic>> people = const []}) async {
    tester.view.physicalSize = const Size(1280, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dio = Dio(BaseOptions(baseUrl: 'http://api.test'))
      ..interceptors.add(InterceptorsWrapper(onRequest: (o, h) {
        sent.add((o.path, o.data as Map));
        if (inviteFails && o.path.endsWith('/invite')) {
          return h.reject(DioException(
              requestOptions: o,
              type: DioExceptionType.badResponse,
              response: Response(requestOptions: o, statusCode: 409, data: const {'code': 'X', 'message': 'Invite failed'})), true);
        }
        h.resolve(Response(requestOptions: o, statusCode: 201, data: const {'id': 'x', 'occupantId': 'new1', 'appUrl': 'https://app.test'}));
      }));
    final api = ApiClient(dio: dio, auth: GoTrueClient(url: 'http://auth.test', autoRefreshToken: false));
    final now = [...people];
    await tester.pumpWidget(app((context) => TextButton(
          onPressed: () => tenantForm(context, api,
              inviteTenant: true,
              flats: [
                {'id': 'f1', 'number': '305', 'status': status, 'blocks': null, 'properties': {'name': 'Sunrise'}},
              ],
              occupantsOf: (_) async {
                // what the database would answer after the first save
                final saved = sent.where((s) => s.$1.endsWith('/onboard')).firstOrNull?.$2;
                return [...now, if (saved != null) {'id': 'new1', 'name': saved['name'], 'phone': saved['phone'], 'kind': 'TENANT'}];
              }),
          child: const Text('open'),
        )));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('305').last);
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.widgetWithText(TextFormField, label);
  Future<void> save(WidgetTester tester) async {
    await tester.tap(find.widgetWithText(FilledButton, 'Invite tenant'));
    await tester.pumpAndSettle();
  }

  List<String> paths() => [for (final (p, _) in sent) p];

  testWidgets('vacant flat: rent is asked and tenant + lease are saved together', (tester) async {
    await open(tester, status: 'VACANT');
    await tester.enterText(field('Full name'), 'Asha Patil');
    await tester.enterText(field('Mobile number'), '9876543210');
    await save(tester);
    expect(sent, isEmpty, reason: 'no rent, no save');

    await tester.enterText(field('Monthly rent'), '15000');
    await save(tester);
    expect(paths(), ['/invites/check', '/occupants/onboard', '/occupants/new1/invite']);
    expect(sent[1].$2['monthlyRent'], 15000);
    expect(sent[1].$2['flatId'], 'f1');
  });

  testWidgets('a tenant already there without a lease is filled in and only gets the lease', (tester) async {
    await open(tester, status: 'VACANT', people: [
      {'id': 'o1', 'name': 'Kunal', 'phone': '+919876543210', 'kind': 'TENANT'},
    ]);
    expect(find.textContaining('has no lease yet'), findsOneWidget);
    await tester.enterText(field('Monthly rent'), '15000');
    await save(tester);
    expect(paths(), ['/invites/check', '/leases', '/occupants/o1/invite']);
    expect(sent[1].$2['occupantId'], 'o1');
  });

  testWidgets('occupied flat: no rent fields, no second lease', (tester) async {
    await open(tester, status: 'OCCUPIED');
    expect(field('Monthly rent'), findsNothing);
    await tester.enterText(field('Full name'), 'Asha Patil');
    await tester.enterText(field('Mobile number'), '9876543210');
    await save(tester);
    expect(paths(), ['/invites/check', '/occupants', '/occupants/x/invite']);
  });

  testWidgets('a failed invite can be retried without a second tenant or lease', (tester) async {
    inviteFails = true;
    await open(tester, status: 'VACANT');
    await tester.enterText(field('Full name'), 'Asha Patil');
    await tester.enterText(field('Mobile number'), '9876543210');
    await tester.enterText(field('Monthly rent'), '15000');
    await save(tester);
    expect(find.text('Invite failed'), findsOneWidget);

    inviteFails = false;
    sent.removeWhere((s) => !s.$1.endsWith('/onboard'));
    await save(tester);
    expect(paths(), ['/occupants/onboard', '/invites/check', '/occupants/new1/invite']);
  });

  testWidgets('the building shows Lease missing with the tenant, not Vacant', (tester) async {
    final f = FlatRow.fromJson({'id': 'f1', 'number': '305', 'floor': 3, 'type': '2BHK', 'status': 'VACANT'})
      ..occupant = 'Kunal'
      ..leaseMissing = true;
    await tester.pumpWidget(app((_) => BuildingView(title: 'A', flats: [f], matches: (_) => true, onOpen: (_) {})));
    expect(find.text('Lease missing'), findsOneWidget);
    expect(find.text('Kunal'), findsOneWidget);
    expect(find.text('Vacant'), findsNothing);
  });
}
