import 'package:admin_web/l10n/app_localizations.dart';
import 'package:admin_web/screens/auth_screens.dart';
import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/ui_kit.dart';

class _Auth extends GoTrueClient {
  _Auth() : super(url: 'http://auth.test', autoRefreshToken: false);
  String? codeTo;

  @override
  Future<void> signInWithOtp({
    String? email,
    String? phone,
    String? emailRedirectTo,
    bool? shouldCreateUser,
    Map<String, dynamic>? data,
    String? captchaToken,
    Object? channel,
  }) async => codeTo = phone;
}

/// ADR-046: the owner's card has Google and a mobile number, nothing else.
/// ADR-033: the Resident card signs in with name + mobile (ADR-034), never Google.
void main() {
  for (final width in [320.0, 360.0, 412.0, 600.0, 1280.0]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('Owner: only Google and mobile number; fits ${width.toInt()} px, text ×$scale', (tester) async {
        tester.view
          ..physicalSize = Size(width, width > 700 ? 1000 : 780)
          ..devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final auth = _Auth();
        await tester.pumpWidget(MaterialApp(
          theme: buildAppTheme(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: LoginScreen(session: AppSession(api: ApiClient(dio: Dio(), auth: auth), auth: auth)),
        ));
        await tester.pumpAndSettle();
        expect(find.bySubtype<OutlinedButton>(), findsNWidgets(2));
        expect(find.byType(TextFormField), findsNothing);
        expect(find.bySubtype<TextButton>(), findsNothing);
        for (final gone in ['Choose how', 'assword', 'email', 'Create an account', 'By continuing']) {
          expect(find.textContaining(gone), findsNothing, reason: gone);
        }

        await tester.ensureVisible(find.text('Sign in with mobile number'));
        await tester.tap(find.text('Sign in with mobile number'));
        await tester.pumpAndSettle();
        expect(find.text('Continue with Google'), findsOneWidget);
        await tester.enterText(find.byType(TextFormField), '9876543210');
        await tester.ensureVisible(find.bySubtype<FilledButton>());
        await tester.tap(find.bySubtype<FilledButton>());
        await tester.pumpAndSettle();
        expect(auth.codeTo, '+919876543210');
        expect(find.textContaining('+919876543210'), findsOneWidget); // now asks for the code

        await tester.ensureVisible(find.text('Resident'));
        await tester.tap(find.text('Resident'));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('residentName')), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('Resident: two fields, no Google; sends the name as typed', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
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
    expect(find.textContaining('Google'), findsNothing);

    await tester.enterText(find.byKey(const ValueKey('residentName')), 'Rahul Sharma');
    await tester.enterText(find.byKey(const ValueKey('residentPhone')), '9876543210');
    await tester.tap(find.byKey(const ValueKey('residentSignIn')));
    await tester.pumpAndSettle();

    expect(sent, {'name': 'Rahul Sharma', 'phone': '+919876543210'});
    expect(find.text('Name or mobile number is not right.'), findsOneWidget);
  });
}
