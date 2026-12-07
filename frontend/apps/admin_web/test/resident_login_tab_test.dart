import 'package:admin_web/l10n/app_localizations.dart';
import 'package:admin_web/screens/auth_screens.dart';
import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/ui_kit.dart';

/// ADR-033: the admin login page's Resident option signs in with name + mobile + PIN, never Google.
void main() {
  testWidgets('Resident: three fields, no Google; sends the name as typed', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Map<String, dynamic>? sent;
    final dio = Dio(BaseOptions(baseUrl: 'http://api.test'))
      ..interceptors.add(InterceptorsWrapper(onRequest: (o, h) {
        sent = Map<String, dynamic>.from(o.data as Map);
        h.reject(DioException(
          requestOptions: o,
          response: Response(requestOptions: o, statusCode: 401, data: {'code': 'WRONG_LOGIN', 'message': 'Name, mobile number or PIN is not right.'}),
        ));
      }));
    final auth = GoTrueClient(url: 'http://auth.test', autoRefreshToken: false);
    final session = AppSession(api: ApiClient(dio: dio, auth: auth), auth: auth);

    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: LoginScreen(session: session),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Resident'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('residentName')), findsOneWidget);
    expect(find.byKey(const ValueKey('residentPhone')), findsOneWidget);
    expect(find.byKey(const ValueKey('residentPin')), findsOneWidget);
    expect(find.textContaining('Google'), findsNothing);

    await tester.enterText(find.byKey(const ValueKey('residentName')), 'Rahul Sharma');
    await tester.enterText(find.byKey(const ValueKey('residentPhone')), '9876543210');
    await tester.enterText(find.byKey(const ValueKey('residentPin')), '4821');
    await tester.tap(find.byKey(const ValueKey('residentSignIn')));
    await tester.pumpAndSettle();

    expect(sent, {'name': 'Rahul Sharma', 'phone': '+919876543210', 'pin': '4821'});
    expect(find.text('Name, mobile number or PIN is not right.'), findsOneWidget);
  });
}
