import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import 'data/properties.dart';
import 'screens/auth_screens.dart';
import 'screens/more_screen.dart';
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

const _publicPaths = {'/login', '/forgot-password'};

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

extension on GoRouterState {
  /// One flat, tenant, bill or complaint per page: without it, going from one to another keeps showing the first.
  Key get pageKeyFor => ValueKey(pathParameters['id']);
}

/// A page of the bottom tabs: on phones it appears at once instead of sliding in with its own copy of the tabs.
GoRoute _tab(String path, Widget Function() page) => GoRoute(
      path: path,
      pageBuilder: (context, st) =>
          isPhone(context) ? NoTransitionPage(key: st.pageKey, child: page()) : MaterialPage(key: st.pageKey, child: page()),
    );

GoRouter buildRouter(AppSession session, {Future<void> Function(String refreshToken)? residentSignIn, String? notice}) {
  final repo = PropertyRepo(session.api);
  return GoRouter(
    initialLocation: '/loading',
    refreshListenable: session,
    redirect: (context, state) => redirectFor(session.status, session.recoveringPassword, state.matchedLocation),
    routes: [
      GoRoute(path: '/loading', builder: (_, _) => LoadingScreen(listenable: session, error: () => session.error?.message, onRetry: session.reload, onSignOut: session.signOut)),
      GoRoute(path: '/login', builder: (_, _) => LoginScreen(session: session, residentSignIn: residentSignIn, notice: notice)),
      GoRoute(path: '/forgot-password', builder: (_, _) => ForgotPasswordScreen(session: session)),
      GoRoute(path: '/reset-password', builder: (_, _) => NewPasswordScreen(session: session)),
      GoRoute(path: '/mfa', builder: (_, _) => MfaScreen(session: session)),
      GoRoute(path: '/security', builder: (_, _) => SecurityScreen(session: session)),
      GoRoute(path: '/onboarding', builder: (_, _) => OnboardingScreen(session: session)),
      _tab('/', () => HomeScreen(session: session)),
      _tab('/more', () => MoreScreen(session: session)),
      _tab('/properties', () => PropertiesScreen(session: session, repo: repo)),
      GoRoute(
        path: '/properties/:id',
        builder: (_, s) => PropertyScreen(
          key: s.pageKeyFor,
          session: session,
          repo: repo,
          propertyId: s.pathParameters['id']!,
          addFlats: s.uri.queryParameters['add'] == '1',
        ),
      ),
      _tab('/flats', () => FlatsScreen(session: session)),
      GoRoute(
        path: '/flats/:id',
        builder: (_, s) => FlatScreen(key: s.pageKeyFor, session: session, repo: repo, flatId: s.pathParameters['id']!),
      ),
      GoRoute(path: '/occupants', builder: (_, _) => OccupantsScreen(session: session)),
      GoRoute(path: '/occupants/:id', builder: (_, s) => OccupantScreen(key: s.pageKeyFor, session: session, occupantId: s.pathParameters['id']!)),
      _tab('/invoices', () => InvoicesScreen(session: session)),
      GoRoute(path: '/invoices/:id', builder: (_, s) => InvoiceScreen(key: s.pageKeyFor, session: session, invoiceId: s.pathParameters['id']!)),
      _tab('/payments', () => PaymentsScreen(session: session)),
      GoRoute(path: '/expenses', builder: (_, _) => ExpensesScreen(session: session)),
      _tab('/complaints', () => ComplaintsScreen(session: session)),
      GoRoute(
        path: '/complaints/:id',
        // P2-ADM-04: resident chat messages appear live
        builder: (_, s) => LiveRefresh(
          key: s.pageKeyFor,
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
