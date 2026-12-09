import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resident_app/l10n/app_localizations.dart';
import 'package:resident_app/resident_session.dart';
import 'package:resident_app/screens/police_screen.dart';
import 'package:ui_kit/ui_kit.dart';

Widget app(Widget child) => MaterialApp(
      theme: buildAppTheme(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    );

/// P2-RNT-10 (ADR-043): police verification form and summary.
void main() {
  testWidgets('a rejected application opens pre-filled; nothing is sent without the files', (tester) async {
    tester.view.physicalSize = const Size(900, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final sent = <String>[];
    final dio = Dio(BaseOptions(baseUrl: 'http://api.test'))
      ..interceptors.add(InterceptorsWrapper(onRequest: (o, h) {
        sent.add(o.path);
        h.resolve(Response(requestOptions: o, statusCode: 201, data: const {'id': 'x'}));
      }));
    final auth = GoTrueClient(url: 'http://auth.test', autoRefreshToken: false);
    final session = ResidentSession(AppSession(api: ApiClient(dio: dio, auth: auth), auth: auth));
    final key = GlobalKey<PoliceFormState>();
    const address = {'city': 'Pune', 'state': 'Maharashtra', 'district': 'Pune', 'policeStation': 'Hinjewadi', 'pincode': '411057'};
    await tester.pumpWidget(app(PoliceForm(
      key: key,
      session: session,
      prefill: const {'name': 'Asha Patil', 'phone': '+919876543210'},
      onDone: () {},
      previous: const {
        'status': 'REJECTED',
        'details': {
          'personal': {'firstName': 'Asha', 'lastName': 'Patil', 'relativeName': 'Ramesh Patil', 'relationType': 'D_O',
            'mobile': '+919876543210', 'purpose': 'RESIDENTIAL', 'occupation': 'Service', 'gender': 'F', 'dateOfBirth': '1995-04-01'},
          'present': address,
          'permanent': address,
          'family': [{'firstName': 'Ravi', 'relationship': 'Brother', 'dateOfBirth': '2001-02-03'}],
          'idType': 'AADHAAR',
          'idLast4': '1234',
        },
      },
    )));
    await tester.pumpAndSettle();

    final body = key.currentState!.body();
    final details = body['details'] as Map;
    expect((details['personal'] as Map)['relativeName'], 'Ramesh Patil');
    expect((details['family'] as List).single['firstName'], 'Ravi');
    expect(details['previous'], isNull, reason: 'an empty previous address is not sent');
    expect(body['photoKey'], isNull);

    // walk to the last step and submit: refused before anything is sent (no photo / ID scan)
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(ValueKey('policeNext$i')));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byKey(const ValueKey('policeConfirm')));
    await tester.tap(find.byKey(const ValueKey('policeNext3')));
    await tester.pumpAndSettle();
    expect(sent, isEmpty);
    expect(find.text("Upload the tenant's photo and the identity document scan."), findsOneWidget);
  });

  testWidgets('the summary shows what was sent', (tester) async {
    await tester.pumpWidget(app(const SingleChildScrollView(
      child: PoliceSummary(details: {
        'personal': {'firstName': 'Asha', 'lastName': 'Patil', 'relativeName': 'Ramesh Patil', 'relationType': 'D_O',
          'mobile': '+919876543210', 'purpose': 'RESIDENTIAL', 'occupation': 'Service', 'gender': 'F', 'dateOfBirth': '1995-04-01'},
        'present': {'city': 'Pune', 'state': 'Maharashtra', 'district': 'Pune'},
        'permanent': {'city': 'Nagpur', 'state': 'Maharashtra', 'district': 'Nagpur'},
        'family': [],
        'idType': 'PAN',
        'idLast4': '123F',
      }),
    )));
    expect(find.text('Asha Patil'), findsOneWidget);
    expect(find.text('Daughter of Ramesh Patil'), findsOneWidget);
    expect(find.text('PAN card ·· 123F'), findsOneWidget);
  });
}
