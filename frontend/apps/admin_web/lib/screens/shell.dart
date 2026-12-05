import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';

/// Sidebar + top bar around every signed-in page (uiux.md §6).
class AdminShell extends StatelessWidget {
  const AdminShell({super.key, required this.session, required this.title, required this.child, this.actions = const []});

  final AppSession session;
  final String title;
  final Widget child;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AppShell(
      productName: t.appName,
      currentPath: GoRouterState.of(context).matchedLocation,
      onNavigate: context.go,
      title: title,
      items: [
        NavItem(Icons.dashboard_outlined, t.navDashboard, '/'),
        NavItem(Icons.apartment_outlined, t.navProperties, '/properties'),
        NavItem(Icons.people_outline, t.navOccupants, '/occupants'),
        NavItem(Icons.receipt_long_outlined, t.navInvoices, '/invoices'),
        NavItem(Icons.payments_outlined, t.navPayments, '/payments'),
        NavItem(Icons.account_balance_wallet_outlined, t.navExpenses, '/expenses'),
        NavItem(Icons.build_outlined, t.navComplaints, '/complaints'),
        NavItem(Icons.campaign_outlined, t.navNotices, '/notices'),
        NavItem(Icons.phone_iphone_outlined, t.navResidents, '/residents'),
        NavItem(Icons.bar_chart_outlined, t.navReports, '/reports'),
        NavItem(Icons.settings_outlined, t.navSettings, '/settings'),
        if (session.me?.role == 'SUPER_ADMIN') NavItem(Icons.admin_panel_settings_outlined, t.navOperator, '/ops'),
      ],
      actions: [
        ...actions,
        const SizedBox(width: 8),
        PopupMenuButton<void>(
          tooltip: session.me?.name ?? '',
          icon: CircleAvatar(
            backgroundColor: AppColors.primarySoft,
            child: Text((session.me?.name ?? '?').characters.first.toUpperCase(),
                style: const TextStyle(color: AppColors.primary)),
          ),
          itemBuilder: (_) => [
            PopupMenuItem(onTap: () => context.go('/security'), child: Text(t.security)),
            PopupMenuItem(onTap: session.signOut, child: Text(t.signOut)),
          ],
        ),
      ],
      child: child,
    );
  }
}

/// Shows a load error with its trace id and a retry button.
Widget loadError(BuildContext context, Object error, VoidCallback retry) {
  final t = AppLocalizations.of(context);
  final (msg, trace) = switch (error) {
    ApiFailure e => (e.message, e.traceId),
    PostgrestException e => (e.message, null),
    _ => (t.genericError, null),
  };
  return Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 480),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ErrorBanner(msg, traceId: trace),
        TextButton(onPressed: retry, child: Text(t.retry)),
      ]),
    ),
  );
}

/// Runs a write and shows the API's message in a snackbar on failure. Returns true on success.
Future<bool> runWrite(BuildContext context, Future<void> Function() action) async {
  try {
    await action();
    return true;
  } on ApiFailure catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message), duration: const Duration(seconds: 8)));
    }
    return false;
  }
}

Future<bool> confirm(BuildContext context, String message, String action) async {
  final t = AppLocalizations.of(context);
  return await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          content: Text(message),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t.cancel)),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.danger, minimumSize: const Size(96, 44)),
              onPressed: () => Navigator.pop(c, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;
}
