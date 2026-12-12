import 'package:admin_web/l10n/app_localizations.dart';
import 'package:admin_web/screens/agreement_apply.dart';
import 'package:admin_web/screens/agreement_screen.dart';
import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/ui_kit.dart';

/// P1-ADM-13 (ADR-044): the owner applies, follows and downloads.
void main() {
  late List<(String, String, Object?)> sent;
  late AppSession session;

  setUp(() {
    sent = [];
    final dio = Dio(BaseOptions(baseUrl: 'http://api.test'))
      ..interceptors.add(InterceptorsWrapper(onRequest: (o, h) {
        sent.add((o.method, o.path, o.data));
        h.resolve(Response(requestOptions: o, statusCode: 201, data: const {'id': 'x'}));
      }));
    final auth = GoTrueClient(url: 'http://auth.test', autoRefreshToken: false);
    session = AppSession(api: ApiClient(dio: dio, auth: auth), auth: auth);
  });

  Future<void> show(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(1400, 4200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ));
    await tester.pumpAndSettle();
  }

  const profile = {'owner': {'name': 'Owner'}, 'witness': {'name': 'W1'}};
  const docs = {'proofType': 'INDEX_II', 'ownershipKey': 'agreements/o/i.pdf', 'electricityKey': 'agreements/o/e.pdf'};

  Widget form({bool saved = true, Map<String, dynamic>? open, void Function(String)? onDone}) => ApplyForm(
        key: UniqueKey(),
        session: session,
        flatId: 'f1',
        prefill: {
          'flat': 'Sunrise · 101', 'propertyId': 'p1', 'propertyAddress': 'MG Road, Pune', 'areaSqft': 850.5, //
          'lease': {'id': 'l1', 'startDate': '2026-12-01', 'endDate': null, 'rent': 15000, 'deposit': 50000},
          'tenant': {'name': 'Asha Patil', 'phone': '+919876543210'},
          'profile': saved ? profile : null, 'propertyDocs': saved ? docs : null, 'open': open, //
        },
        onDone: onDone ?? (_) {},
        onOwnerDetails: () {},
      );

  Map<String, dynamic> open(String status, [String? fixBy]) => {
        'id': 'a1', 'status': status, 'fixBy': fixBy, 'rejectReason': 'Wrong rent', //
        'ownerPart': {
          'terms': {'startDate': '2026-12-01', 'endDate': '2027-10-31', 'rent': 14000, 'deposit': 50000},
          'witness': {'name': 'W1'},
        },
      };

  testWidgets('download only once registered', (tester) async {
    Map<String, dynamic> row(String id, String status) => {
          'id': id, 'flat_id': 'f', 'status': status, 'sent_at': '2026-12-12T10:00:00Z', 'owner_seen_at': 'x', //
          'owner_part': <String, dynamic>{}, 'agreement_key': status == 'REGISTERED' ? 'agreements/o/r.pdf' : null,
          'occupants': {'name': 'Asha', 'phone': '+919876543210'}, 'flats': {'number': '101'}, //
        };
    await show(tester, AgreementTable(list: [row('a', 'SUBMITTED'), row('b', 'REGISTERED')], api: session.api, onChanged: () {}));
    expect(find.text('Registered'), findsOneWidget);
    expect(find.byKey(const ValueKey('download-a')), findsNothing);
    expect(find.byKey(const ValueKey('download-b')), findsOneWidget);
  });

  testWidgets('with everything saved only the terms are asked, prefilled from the lease', (tester) async {
    String? done;
    await show(tester, form(onDone: (m) => done = m));
    expect(find.byKey(const ValueKey('agrNext-owner')), findsNothing);
    expect(find.byKey(const ValueKey('agrNext-docs')), findsNothing);
    expect(find.text('Period: 11 months'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('agrNext-terms')));
    await tester.pumpAndSettle();
    final (method, path, data) = sent.single;
    expect((method, path), ('POST', '/rent-agreements'));
    final body = data! as Map;
    final terms = body['terms'] as Map;
    expect(body['flatId'], 'f1');
    expect((terms['endDate'], terms['months'], terms['rent']), ('2027-10-31', 11, '15000'));
    expect(body['witness'], isNull);
    expect(done, isNotNull);
  });

  testWidgets('the first time asks for owner details, and refuses to go on without them', (tester) async {
    await show(tester, form(saved: false));
    await tester.tap(find.byKey(const ValueKey('agrNext-owner')));
    await tester.pumpAndSettle();
    expect(sent, isEmpty);
    expect(find.text('Upload this document'), findsNWidgets(4)); // owner: Aadhaar, PAN, photo; witness: Aadhaar
  });

  testWidgets('locked once the tenant has submitted; open again when sent back to the owner', (tester) async {
    await show(tester, form(open: open('SUBMITTED')));
    expect(find.byKey(const ValueKey('agrNext-terms')), findsNothing);
    await show(tester, form(open: open('REJECTED', 'TENANT')));
    expect(find.byKey(const ValueKey('agrNext-terms')), findsNothing);
    await show(tester, form(open: open('REJECTED', 'OWNER')));
    expect(find.text('Reason: Wrong rent'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('agrNext-terms')));
    await tester.pumpAndSettle();
    expect((sent.single.$1, sent.single.$2), ('PUT', '/rent-agreements/a1'));
  });
}
