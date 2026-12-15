import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import 'resident_session.dart';
import 'screens/bills_screen.dart';
import 'screens/complaints_screen.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/more_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/notices_screen.dart';
import 'screens/pay_screens.dart';
import 'screens/agreement_screen.dart';
import 'screens/police_screen.dart';

extension on GoRouterState {
  /// One bill, payment or complaint per page: without it, going from one to another keeps showing the first.
  Key get pageKeyFor => ValueKey(pathParameters['id']);
}

/// A bottom tab: on phones it appears at once instead of sliding in with its own copy of the tab bar.
GoRoute _tab(String path, Widget Function() page) => GoRoute(
      path: path,
      pageBuilder: (context, st) =>
          isPhone(context) ? NoTransitionPage(key: st.pageKey, child: page()) : MaterialPage(key: st.pageKey, child: page()),
    );

GoRouter buildRouter(ResidentSession s) => GoRouter(
      initialLocation: '/loading',
      refreshListenable: s,
      redirect: (context, state) => redirectFor(s.status, state.matchedLocation),
      routes: [
        GoRoute(path: '/loading', builder: (_, _) => LoadingScreen(listenable: s.app, error: () => s.app.error?.message, onRetry: s.app.reload, onSignOut: s.signOut)),
        GoRoute(path: '/login', builder: (_, _) => LoginScreen(session: s)),
        GoRoute(path: '/no-access', builder: (_, _) => NoAccessScreen(session: s)),
        _tab('/', () => HomeScreen(session: s)),
        _tab('/bills', () => BillsScreen(session: s)),
        GoRoute(path: '/payments', builder: (_, _) => PaymentsScreen(session: s)),
        GoRoute(path: '/payments/:id', builder: (_, st) => ReceiptScreen(key: st.pageKeyFor, session: s, paymentId: st.pathParameters['id']!)),
        GoRoute(path: '/pay', builder: (_, st) => PayScreen(session: s, invoiceId: st.uri.queryParameters['invoice'])),
        GoRoute(path: '/bills/:id', builder: (_, st) => BillScreen(key: st.pageKeyFor, session: s, invoiceId: st.pathParameters['id']!)),
        _tab('/complaints', () => ComplaintsScreen(session: s)),
        GoRoute(path: '/complaints/new', builder: (_, _) => NewComplaintScreen(session: s)),
        GoRoute(path: '/complaints/:id', builder: (_, st) => ComplaintScreen(key: st.pageKeyFor, session: s, complaintId: st.pathParameters['id']!)),
        _tab('/notices', () => NoticesScreen(session: s)),
        GoRoute(path: '/notifications', builder: (_, _) => NotificationsScreen(session: s)),
        _tab('/more', () => MoreScreen(session: s)),
        GoRoute(path: '/more/family', builder: (_, _) => FamilyScreen(session: s)),
        GoRoute(path: '/more/lease', builder: (_, _) => LeaseScreen(session: s)),
        GoRoute(path: '/more/documents', builder: (_, _) => DocumentsScreen(session: s)),
        GoRoute(path: '/more/profile', builder: (_, _) => ProfileScreen(session: s)),
        GoRoute(path: '/more/police', builder: (_, _) => PoliceScreen(session: s)),
        GoRoute(path: '/more/agreement', builder: (_, _) => AgreementScreen(session: s)),
      ],
    );
