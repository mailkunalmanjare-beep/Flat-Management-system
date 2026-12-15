import 'package:core/core.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import 'data/properties.dart';
import 'screens/auth_screens.dart';
import 'screens/flat_screen.dart';
import 'screens/home_screen.dart';
import 'screens/money_screens.dart';
import 'screens/occupant_kyc.dart';
import 'screens/onboarding_screen.dart';
import 'screens/agreement_apply.dart';
import 'screens/agreement_screen.dart';
import 'screens/police_screen.dart';
import 'screens/properties_screen.dart';
import 'screens/property_screen.dart';
import 'screens/residents_screen.dart';
import 'screens/security_screens.dart';
import 'screens/settings_screens.dart';
import 'screens/work_screens.dart';

const _mfaPaths = {'/mfa'};

const _publicPaths = {'/login', '/signup', '/check-email', '/forgot-password'};

/// Where a user may be, given the session (pure, so it is unit-tested).
String? redirectFor(SessionStatus status, bool recoveringPassword, String path) {
  if (recoveringPassword) return path == '/reset-password' ? null : '/reset-password';
  switch (status) {
    case SessionStatus.loading:
      return path == '/loading' ? null : '/loading';
    case SessionStatus.signedOut:
      return _publicPaths.contains(path) ? null : '/login';
    case SessionStatus.needsMfa:
      return _mfaPaths.contains(path) ? null : '/mfa';
    case SessionStatus.needsOnboarding:
      return path == '/onboarding' ? null : '/onboarding';
    case SessionStatus.ready:
      return (_publicPaths.contains(path) || path == '/onboarding' || path == '/loading' || path == '/reset-password' || path == '/mfa')
          ? '/'
          : null;
  }
}

GoRouter buildRouter(AppSession session, {Future<void> Function(String refreshToken)? residentSignIn, String? notice}) {
  final repo = PropertyRepo(session.api);
  return GoRouter(
    initialLocation: '/loading',
    refreshListenable: session,
    redirect: (context, state) => redirectFor(session.status, session.recoveringPassword, state.matchedLocation),
    routes: [
      GoRoute(path: '/loading', builder: (_, _) => LoadingScreen(listenable: session, error: () => session.error?.message, onRetry: session.reload, onSignOut: session.signOut)),
      GoRoute(path: '/login', builder: (_, _) => LoginScreen(session: session, residentSignIn: residentSignIn, notice: notice)),
      GoRoute(path: '/signup', builder: (_, _) => SignupScreen(session: session)),
      GoRoute(
        path: '/check-email',
        // Email passed in memory, not in the URL (no personal data in URLs).
        builder: (_, state) => CheckEmailScreen(email: state.extra as String? ?? ''),
      ),
      GoRoute(path: '/forgot-password', builder: (_, _) => ForgotPasswordScreen(session: session)),
      GoRoute(path: '/reset-password', builder: (_, _) => NewPasswordScreen(session: session)),
      GoRoute(path: '/mfa', builder: (_, _) => MfaScreen(session: session)),
      GoRoute(path: '/security', builder: (_, _) => SecurityScreen(session: session)),
      GoRoute(path: '/onboarding', builder: (_, _) => OnboardingScreen(session: session)),
      GoRoute(path: '/', builder: (_, _) => HomeScreen(session: session)),
      GoRoute(path: '/properties', builder: (_, _) => PropertiesScreen(session: session, repo: repo)),
      GoRoute(
        path: '/properties/:id',
        builder: (_, s) => PropertyScreen(
          session: session,
          repo: repo,
          propertyId: s.pathParameters['id']!,
          addFlats: s.uri.queryParameters['add'] == '1',
        ),
      ),
      GoRoute(path: '/flats', builder: (_, _) => FlatsScreen(session: session)),
      GoRoute(
        path: '/flats/:id',
        builder: (_, s) => FlatScreen(session: session, repo: repo, flatId: s.pathParameters['id']!),
      ),
      GoRoute(path: '/occupants', builder: (_, _) => OccupantsScreen(session: session)),
      GoRoute(path: '/occupants/:id', builder: (_, s) => OccupantScreen(session: session, occupantId: s.pathParameters['id']!)),
      GoRoute(path: '/invoices', builder: (_, _) => InvoicesScreen(session: session)),
      GoRoute(path: '/invoices/:id', builder: (_, s) => InvoiceScreen(session: session, invoiceId: s.pathParameters['id']!)),
      GoRoute(path: '/payments', builder: (_, _) => PaymentsScreen(session: session)),
      GoRoute(path: '/expenses', builder: (_, _) => ExpensesScreen(session: session)),
      GoRoute(path: '/complaints', builder: (_, _) => ComplaintsScreen(session: session)),
      GoRoute(
        path: '/complaints/:id',
        // P2-ADM-04: resident chat messages appear live
        builder: (_, s) => LiveRefresh(
          table: 'complaint_comments',
          column: 'complaint_id',
          value: s.pathParameters['id']!,
          builder: (key) => ComplaintScreen(key: key, session: session, complaintId: s.pathParameters['id']!),
        ),
      ),
      GoRoute(path: '/residents', builder: (_, _) => ResidentsScreen(session: session)),
      GoRoute(path: '/police', builder: (_, _) => PoliceScreen(session: session)),
      GoRoute(path: '/agreements', builder: (_, _) => AgreementsScreen(session: session)),
      GoRoute(path: '/agreements/apply', builder: (_, s) => ApplyAgreementScreen(session: session, flatId: s.uri.queryParameters['flat'])),
      GoRoute(path: '/agreements/owner', builder: (_, _) => OwnerDetailsScreen(session: session)),
      GoRoute(path: '/notices', builder: (_, _) => NoticesScreen(session: session)),
      GoRoute(path: '/reports', builder: (_, s) => ReportsScreen(session: session, initial: s.uri.queryParameters['r'])),
      GoRoute(path: '/settings', builder: (_, _) => SettingsScreen(session: session)),
    ],
  );
}
