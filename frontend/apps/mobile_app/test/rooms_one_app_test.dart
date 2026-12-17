import 'package:admin_web/app.dart';
import 'package:core/core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/phone_io.dart';
import 'package:mobile_app/rooms_one_app.dart';
import 'package:resident_app/app.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// MOB-01: the role decides which app a person sees; nobody lands on the other one's pages.
void main() {
  late AppSession session;

  Future<void> pump(WidgetTester tester, {bool residentLogin = false}) async {
    SharedPreferences.setMockInitialValues({'residentLogin': residentLogin});
    // the API never answers: these tests only look at which app is shown
    final dio = Dio(BaseOptions(baseUrl: 'http://api.test'))..interceptors.add(InterceptorsWrapper(onRequest: (_, _) {}));
    final auth = GoTrueClient(url: 'http://auth.test', autoRefreshToken: false);
    session = AppSession(api: ApiClient(dio: dio, auth: auth), auth: auth);
    await tester.pumpWidget(RoomsOneApp(session: session, prefs: await SharedPreferences.getInstance()));
    await tester.pump();
  }

  Future<void> become(WidgetTester tester, SessionStatus status, {String? role}) async {
    session
      ..me = status == SessionStatus.signedOut ? null : Me({'onboarded': role != null, 'role': role})
      ..status = status
      // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
      ..notifyListeners();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('signed out: the shared login, Google or mobile number only', (tester) async {
    await pump(tester);
    await become(tester, SessionStatus.signedOut);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Sign in with mobile number'), findsOneWidget);
    expect(find.textContaining('FlatDesk'), findsNothing);
    expect(find.text('Resident'), findsOneWidget);
  });

  testWidgets('a tenant gets the tenant app, and the login again after sign-out', (tester) async {
    await pump(tester);
    await become(tester, SessionStatus.loading, role: 'RESIDENT');
    expect(find.byType(ResidentApp), findsOneWidget);
    await become(tester, SessionStatus.signedOut);
    expect(find.byType(ResidentApp), findsNothing);
    expect(find.text('Resident'), findsOneWidget);
  });

  testWidgets('an owner gets the owner app', (tester) async {
    await pump(tester);
    await become(tester, SessionStatus.loading, role: 'OWNER_ADMIN');
    expect(find.byType(AdminApp), findsOneWidget);
  });

  testWidgets('first sign-in, no role yet: Resident form → tenant app, otherwise owner set-up', (tester) async {
    await pump(tester, residentLogin: true);
    await become(tester, SessionStatus.needsOnboarding);
    expect(find.byType(ResidentApp), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await pump(tester);
    await become(tester, SessionStatus.needsOnboarding);
    expect(find.byType(AdminApp), findsOneWidget);
  });

  testWidgets('the operator is sent to the operator website', (tester) async {
    await pump(tester);
    await become(tester, SessionStatus.ready, role: 'SUPER_ADMIN');
    expect(find.textContaining('operator website'), findsOneWidget);
  });

  test('a receipt number with slashes is a valid file name', () {
    expect(safeFileName('RCT/2026/0012.pdf'), 'RCT_2026_0012.pdf');
  });
}
