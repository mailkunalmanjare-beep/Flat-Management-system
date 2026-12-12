import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import 'ops_session.dart';
import 'screens/announcements_screen.dart';
import 'screens/auth_screens.dart';
import 'screens/dashboard_screen.dart';
import 'screens/organizations_screen.dart';
import 'screens/owner_invites_screen.dart';
import 'screens/plans_jobs_screens.dart';
import 'screens/agreement_screens.dart';
import 'screens/police_screens.dart';
import 'screens/users_screen.dart';

GoRouter buildRouter(OpsSession session) => GoRouter(
      initialLocation: '/loading',
      refreshListenable: session,
      redirect: (context, state) => redirectFor(session.status, state.matchedLocation),
      routes: [
        GoRoute(
          path: '/loading',
          builder: (_, _) => LoadingScreen(
              listenable: session.app, error: () => session.app.error?.message, onRetry: session.app.reload, onSignOut: session.signOut),
        ),
        GoRoute(path: '/login', builder: (_, _) => LoginScreen(session: session)),
        GoRoute(path: '/not-operator', builder: (_, _) => NotOperatorScreen(session: session)),
        GoRoute(path: '/', builder: (_, _) => DashboardScreen(session: session)),
        GoRoute(path: '/organizations', builder: (_, _) => OrganizationsScreen(session: session)),
        GoRoute(path: '/organizations/:id', builder: (_, s) => OrganizationScreen(session: session, id: s.pathParameters['id']!)),
        GoRoute(path: '/owner-invites', builder: (_, _) => OwnerInvitesScreen(session: session)),
        GoRoute(path: '/agreements', builder: (_, _) => AgreementListScreen(session: session)),
        GoRoute(path: '/agreements/:id', builder: (_, s) => AgreementDetailScreen(session: session, id: s.pathParameters['id']!)),
        GoRoute(path: '/police', builder: (_, _) => PoliceListScreen(session: session)),
        GoRoute(path: '/police/:id', builder: (_, s) => PoliceDetailScreen(session: session, id: s.pathParameters['id']!)),
        GoRoute(path: '/users', builder: (_, _) => UsersScreen(session: session)),
        GoRoute(path: '/announcements', builder: (_, _) => AnnouncementsScreen(session: session)),
        GoRoute(path: '/plans', builder: (_, _) => PlansScreen(session: session)),
        GoRoute(path: '/jobs', builder: (_, _) => JobsScreen(session: session)),
      ],
    );
