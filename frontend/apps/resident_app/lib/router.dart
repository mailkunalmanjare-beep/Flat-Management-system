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

GoRouter buildRouter(ResidentSession s) => GoRouter(
      initialLocation: '/loading',
      refreshListenable: s,
      redirect: (context, state) => redirectFor(s.status, state.matchedLocation),
      routes: [
        GoRoute(path: '/loading', builder: (_, _) => LoadingScreen(listenable: s.app, error: () => s.app.error?.message, onRetry: s.app.reload, onSignOut: s.signOut)),
        GoRoute(path: '/login', builder: (_, _) => LoginScreen(session: s)),
        GoRoute(path: '/no-access', builder: (_, _) => NoAccessScreen(session: s)),
        GoRoute(path: '/', builder: (_, _) => HomeScreen(session: s)),
        GoRoute(path: '/bills', builder: (_, _) => BillsScreen(session: s)),
        GoRoute(path: '/payments', builder: (_, _) => PaymentsScreen(session: s)),
        GoRoute(path: '/payments/:id', builder: (_, st) => ReceiptScreen(session: s, paymentId: st.pathParameters['id']!)),
        GoRoute(path: '/pay', builder: (_, st) => PayScreen(session: s, invoiceId: st.uri.queryParameters['invoice'])),
        GoRoute(path: '/bills/:id', builder: (_, st) => BillScreen(session: s, invoiceId: st.pathParameters['id']!)),
        GoRoute(path: '/complaints', builder: (_, _) => ComplaintsScreen(session: s)),
        GoRoute(path: '/complaints/new', builder: (_, _) => NewComplaintScreen(session: s)),
        GoRoute(path: '/complaints/:id', builder: (_, st) => ComplaintScreen(session: s, complaintId: st.pathParameters['id']!)),
        GoRoute(path: '/notices', builder: (_, _) => NoticesScreen(session: s)),
        GoRoute(path: '/notifications', builder: (_, _) => NotificationsScreen(session: s)),
        GoRoute(path: '/more', builder: (_, _) => MoreScreen(session: s)),
        GoRoute(path: '/more/family', builder: (_, _) => FamilyScreen(session: s)),
        GoRoute(path: '/more/lease', builder: (_, _) => LeaseScreen(session: s)),
        GoRoute(path: '/more/documents', builder: (_, _) => DocumentsScreen(session: s)),
        GoRoute(path: '/more/profile', builder: (_, _) => ProfileScreen(session: s)),
        GoRoute(path: '/more/police', builder: (_, _) => PoliceScreen(session: s)),
        GoRoute(path: '/more/agreement', builder: (_, _) => AgreementScreen(session: s)),
      ],
    );
