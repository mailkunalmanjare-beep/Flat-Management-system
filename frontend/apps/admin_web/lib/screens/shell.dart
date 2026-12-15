import 'announcement_banner.dart';
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import 'common.dart';

/// The property picked in the top bar (null = all). Pages that filter by property listen to it.
final selectedProperty = ValueNotifier<String?>(null);

/// Sidebar counts and the property list, refreshed at most once a minute (the database is ~300 ms away).
class _ShellData {
  static DateTime _at = DateTime(2000);
  static Future<(int, int, List<Rec>, int, int)>? _future;

  static Future<(int, int, List<Rec>, int, int)> get() {
    if (_future == null || DateTime.now().difference(_at) > const Duration(seconds: 60)) {
      _at = DateTime.now();
      _future = () async {
        final r = await Future.wait<dynamic>([
          db.from('invoices').select('id').eq('status', 'OVERDUE').isFilter('deleted_at', null).count(CountOption.exact),
          db.from('complaints').select('id').inFilter('status', ['OPEN', 'IN_PROGRESS', 'REOPENED']).isFilter('deleted_at', null).count(CountOption.exact),
          db.from('properties').select('id,name').isFilter('deleted_at', null).order('name'),
          // ADR-043: police certificates the owner has not downloaded yet
          db.from('police_verifications').select('id').eq('status', 'APPROVED').isFilter('owner_seen_at', null).count(CountOption.exact),
          // ADR-044: rent agreements that changed since the owner last looked
          db.from('rent_agreements').select('id').neq('status', 'WAITING_TENANT').isFilter('owner_seen_at', null).count(CountOption.exact),
        ]);
        return ((r[0] as PostgrestResponse).count, (r[1] as PostgrestResponse).count, (r[2] as List).cast<Rec>(),
            (r[3] as PostgrestResponse).count, (r[4] as PostgrestResponse).count);
      }()
        ..catchError((_) {
          _future = null; // retry on the next page
          return (0, 0, <Rec>[], 0, 0);
        });
    }
    return _future!;
  }

  static void invalidate() => _future = null;
}

/// Call after a write that changes sidebar counts (payment, complaint status).
void refreshShellCounts() => _ShellData.invalidate();

/// Sidebar + top bar + page panel around every signed-in page (Main.dc.html).
class AdminShell extends StatelessWidget {
  const AdminShell({
    super.key,
    required this.session,
    required this.title,
    required this.child,
    this.subtitle,
    this.actions = const [],
    this.largeTitle = false,
  });

  final AppSession session;
  final String title;
  final String? subtitle;
  final Widget child;
  final List<Widget> actions;
  final bool largeTitle;

  String _role(AppLocalizations t) => switch (session.me?.role) {
        'SUPER_ADMIN' => t.roleSuperAdmin,
        'OWNER_ADMIN' => t.roleOwnerAdmin,
        'STAFF' => t.roleStaff,
        _ => session.me?.role ?? '',
      };

  Future<void> _search(BuildContext context, String q) async {
    final t = AppLocalizations.of(context);
    q = q.trim();
    if (q.isEmpty) return;
    final like = '%${q.replaceAll(RegExp(r'[%_,()]'), '')}%';
    final r = await Future.wait<List<dynamic>>([
      db.from('flats').select('id').ilike('number', like).isFilter('deleted_at', null).limit(1),
      db.from('occupants').select('flat_id').ilike('name', like).isFilter('deleted_at', null).limit(1),
      db.from('invoices').select('id').ilike('invoice_no', like).limit(1),
    ]);
    if (!context.mounted) return;
    if (r[0].isNotEmpty) return context.go('/flats/${r[0].first['id']}');
    if (r[1].isNotEmpty) return context.go('/flats/${r[1].first['flat_id']}');
    if (r[2].isNotEmpty) return context.go('/invoices/${r[2].first['id']}');
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.searchNoMatch(q))));
  }

  void _help(BuildContext context) {
    final t = AppLocalizations.of(context);
    showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t.navHelp),
        content: SizedBox(width: 440, child: Text(t.helpBody)),
        actions: [FilledButton(onPressed: () => Navigator.pop(c), child: Text(t.ok))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return FutureBuilder<(int, int, List<Rec>, int, int)>(
      future: _ShellData.get(),
      builder: (context, snap) {
        final (overdue, complaints, properties, police, agreements) = snap.data ?? (0, 0, <Rec>[], 0, 0);
        String? badge(int n) => n > 0 ? '$n' : null;
        return AppShell(
          productName: session.me?.brand ?? productName,
          logoUrl: session.me?.logoUrl,
          currentPath: GoRouterState.of(context).matchedLocation,
          onNavigate: context.go,
          title: title,
          subtitle: subtitle,
          largeTitle: largeTitle,
          menu: [
            NavItem(DIcons.dashboard, t.navDashboard, '/'),
            NavItem(DIcons.properties, t.navProperties, '/properties'),
            NavItem(DIcons.flats, t.navFlats, '/flats'),
            NavItem(DIcons.occupants, t.navOccupants, '/occupants'),
            NavItem(DIcons.invoices, t.navInvoices, '/invoices', badge: badge(overdue)),
            NavItem(DIcons.payments, t.navPayments, '/payments'),
            NavItem(DIcons.expenses, t.navExpenses, '/expenses'),
            NavItem(DIcons.complaints, t.navComplaints, '/complaints', badge: badge(complaints)),
            NavItem(DIcons.notices, t.navNotices, '/notices'),
            NavItem(DIcons.file, t.policeVerification, '/police', badge: badge(police)),
            NavItem(DIcons.file, t.rentAgreement, '/agreements', badge: badge(agreements)),
            NavItem(DIcons.reports, t.navReports, '/reports'),
          ],
          general: [
            NavItem(DIcons.settings, t.navSettings, '/settings'),
            NavItem(DIcons.help, t.navHelp, '#help', onTap: () => _help(context)),
            NavItem(DIcons.logout, t.signOut, '#logout', onTap: session.signOut),
          ],
          promo: PromoCard(
            title: t.promoTitle,
            body: t.promoBody,
            action: t.promoAction,
            onAction: () => context.go('/residents'),
          ),
          topBar: TopBar(
            name: session.me?.name ?? '',
            role: _role(t),
            searchHint: t.searchHint,
            onSearch: (q) => _search(context, q),
            onMessages: () => context.go('/notices'),
            onNotifications: () => context.go('/complaints'),
            unread: complaints > 0,
            property: properties.isEmpty
                ? null
                : ValueListenableBuilder<String?>(
                    valueListenable: selectedProperty,
                    builder: (context, sel, _) {
                      final name = properties.where((p) => p['id'] == sel).map((p) => p['name'] as String).firstOrNull ?? t.allProperties;
                      return PopupMenuButton<String?>(
                        tooltip: t.property,
                        offset: const Offset(0, 48),
                        onSelected: (v) => selectedProperty.value = v == '' ? null : v,
                        itemBuilder: (_) => [
                          PopupMenuItem(value: '', child: Text(t.allProperties)),
                          for (final p in properties) PopupMenuItem(value: p['id'] as String, child: Text(p['name'] as String)),
                        ],
                        child: IgnorePointer(child: GreyPill(label: name, dropdown: true, height: 40)),
                      );
                    },
                  ),
            menuItems: [
              PopupMenuItem(onTap: () => context.go('/security'), child: Text(t.security)),
              PopupMenuItem(onTap: session.signOut, child: Text(t.signOut)),
            ],
          ),
          actions: actions,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AnnouncementBanner(api: session.api),
            Expanded(child: child),
          ]),
        );
      },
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
    refreshShellCounts();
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
              style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
              onPressed: () => Navigator.pop(c, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;
}
