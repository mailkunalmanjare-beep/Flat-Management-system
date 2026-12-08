import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:resident_app/l10n/app_localizations.dart';
import 'package:resident_app/resident_session.dart';
import 'package:resident_app/screens/login_screen.dart';
import 'package:ui_kit/ui_kit.dart';

/// ADR-034: residents sign in with name + mobile only, sent as typed (capitals kept).
void main() {
  testWidgets('two fields, no Google or email; the name keeps its capitals', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Map<String, dynamic>? sent;
    final dio = Dio(BaseOptions(baseUrl: 'http://api.test'))
      ..interceptors.add(InterceptorsWrapper(onRequest: (o, h) {
        sent = Map<String, dynamic>.from(o.data as Map);
        h.reject(DioException(
          requestOptions: o,
          response: Response(requestOptions: o, statusCode: 401, data: {'code': 'WRONG_LOGIN', 'message': 'Name or mobile number is not right.'}),
        ));
      }));
    final auth = GoTrueClient(url: 'http://auth.test', autoRefreshToken: false);
    final session = ResidentSession(AppSession(api: ApiClient(dio: dio, auth: auth), auth: auth));

    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: LoginScreen(session: session),
    ));
    await tester.pumpAndSettle();

    expect(find.byType(TextFormField), findsNWidgets(2));
    expect(find.textContaining('Google'), findsNothing);
    expect(find.text('Email'), findsNothing);

    await tester.enterText(find.byKey(const ValueKey('loginName')), '  Rahul  Sharma ');
    await tester.enterText(find.byKey(const ValueKey('loginPhone')), '98765 43210');
    await tester.tap(find.byKey(const ValueKey('loginButton')));
    await tester.pumpAndSettle();

    expect(sent, {'name': 'Rahul  Sharma', 'phone': '+919876543210'});
    expect(find.text('Name or mobile number is not right.'), findsOneWidget);
  });

  testWidgets('ADR-039: a resident signed out after move-out sees why', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final auth = GoTrueClient(url: 'http://auth.test', autoRefreshToken: false);
    final session = ResidentSession(AppSession(api: ApiClient(dio: Dio(), auth: auth), auth: auth))..accessEnded = true;
    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: LoginScreen(session: session),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('Your access to the flat has ended'), findsOneWidget);
  });
}
