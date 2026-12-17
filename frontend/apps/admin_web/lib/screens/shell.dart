import 'announcement_banner.dart';
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import 'common.dart';

/// The property picked in the top bar (null = all). Pages that filter by property listen to it.
final selectedProperty = ValueNotifier<String?>(null);

/// MOB-03: the page a phone's back button goes to when nothing was opened on top of another page; null on Home.
String? parentOf(String path) => switch (path) {
      '/' => null,
      '/flats' || '/properties' || '/invoices' || '/payments' || '/complaints' || '/more' => '/',
      _ when path.lastIndexOf('/') > 0 => path.substring(0, path.lastIndexOf('/')),
      _ => '/more',
    };

/// Opens a page: on phones on top of this one, so the back button returns here ([then] runs after that, to reload).
void openPage(BuildContext context, String path, [VoidCallback? then]) {
  if (!isPhone(context)) return context.go(path);
  context.push(path).then((_) {
    if (context.mounted) then?.call();
  });
}

/// Sidebar counts and the property list, refreshed at most once a minute (the database is ~300 ms away).
typedef ShellCounts = (int overdue, int complaints, List<Rec> properties, int police, int agreements, int proofs);

const ShellCounts _noCounts = (0, 0, <Rec>[], 0, 0, 0);

class _ShellData {
  static DateTime _at = DateTime(2000);
  static Future<ShellCounts>? _future;

  static Future<ShellCounts> get() {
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
          // ADR-037: UPI screenshots waiting for approval
          db.from('payment_proofs').select('id').eq('status', 'PENDING').count(CountOption.exact),
        ]);
        return ((r[0] as PostgrestResponse).count, (r[1] as PostgrestResponse).count, (r[2] as List).cast<Rec>(),
            (r[3] as PostgrestResponse).count, (r[4] as PostgrestResponse).count, (r[5] as PostgrestResponse).count);
      }()
        ..catchError((_) {
          _future = null; // retry on the next page
          return _noCounts;
        });
    }
    return _future!;
  }

  static void invalidate() => _future = null;
}

/// Call after a write that changes sidebar counts (payment, complaint status).
void refreshShellCounts() => _ShellData.invalidate();

/// The same counts for the More page.
Future<ShellCounts> shellCounts() => _ShellData.get();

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
    if (r[0].isNotEmpty) return openPage(context, '/flats/${r[0].first['id']}');
    if (r[1].isNotEmpty) return openPage(context, '/flats/${r[1].first['flat_id']}');
    if (r[2].isNotEmpty) return openPage(context, '/invoices/${r[2].first['id']}');
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.searchNoMatch(q))));
  }

  /// Phones have no search box in a top bar: the same search in a small dialog.
  Future<void> _askSearch(BuildContext context) async {
    final t = AppLocalizations.of(context);
    final c = TextEditingController();
    final q = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        content: SizedBox(
          width: 400,
          child: TextField(
            controller: c,
            autofocus: true,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(labelText: t.searchHint),
            onSubmitted: (v) => Navigator.pop(d, v),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: Text(t.cancel)),
          FilledButton(onPressed: () => Navigator.pop(d, c.text), child: Text(t.search)),
        ],
      ),
    );
    if (q != null && context.mounted) await _search(context, q);
  }

  static void help(BuildContext context) {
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
    final path = GoRouterState.of(context).matchedLocation;
    final up = parentOf(path);
    final first = ModalRoute.of(context)?.isFirst ?? true; // false: opened on top of another page
    final phone = isPhone(context);
    final reload = Reload.maybeOf(context);
    final body = phone && reload != null ? pullToRefresh(reload, child) : child;
    return PopScope(
      canPop: up == null || !first,
      onPopInvokedWithResult: (done, _) {
        if (!done) context.go(up!);
      },
      child: FutureBuilder<ShellCounts>(
      future: _ShellData.get(),
      builder: (context, snap) {
        final (overdue, complaints, properties, police, agreements, proofs) = snap.data ?? _noCounts;
        String? badge(int n) => n > 0 ? '$n' : null;
        // two lists that belong to one tab
        final pair = switch (path) {
          '/flats' || '/properties' => (const ['/flats', '/properties'], [t.navFlats, t.navProperties], const [null, null]),
          '/invoices' || '/payments' => (const ['/invoices', '/payments'], [t.navInvoices, t.navPayments], [null, badge(proofs)]),
          _ => null,
        };
        return AppShell(
          phone: PhoneNav(
            selected: switch (path.split('/')[1]) { '' => 0, 'flats' || 'properties' => 1, 'invoices' || 'payments' => 2, 'complaints' => 3, _ => 4 },
            tabs: [
              NavItem(DIcons.home, t.navHome, '/'),
              NavItem(DIcons.flats, t.navFlats, '/flats'),
              NavItem(DIcons.invoices, t.navBills, '/invoices', badge: badge(proofs)),
              NavItem(DIcons.complaints, t.navComplaints, '/complaints', badge: badge(complaints)),
              NavItem(DIcons.dashboard, t.moreActions, '/more', badge: badge(police + agreements)),
            ],
            // a main tab has no back arrow
            onBack: up == null || up == '/' && first ? null : () => first ? context.go(up) : context.pop(),
            actions: [
              IconButton(
                tooltip: t.search,
                onPressed: () => _askSearch(context),
                icon: const Icon(Icons.search, size: 24, color: AppColors.text),
              ),
            ],
          ),
          productName: session.me?.brand ?? productName,
          logoUrl: session.me?.logoUrl,
          currentPath: path,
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
            NavItem(DIcons.help, t.navHelp, '#help', onTap: () => help(context)),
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
            Padding(
              padding: phone ? const EdgeInsets.fromLTRB(16, 8, 16, 0) : EdgeInsets.zero,
              child: AnnouncementBanner(api: session.api),
            ),
            if (phone && pair != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: PillTabs(labels: pair.$2, counts: pair.$3, selected: pair.$1.indexOf(path), onSelect: (i) => context.go(pair.$1[i])),
              ),
            Expanded(child: body),
          ]),
        );
      },
      ),
    );
  }
}

/// No internet: the web and the phone report it with different exceptions.
bool isOffline(Object e) =>
    (e is ApiFailure && e.code == 'NETWORK') ||
    RegExp('SocketException|ClientException|HandshakeException|AuthRetryableFetch|Connection closed').hasMatch('$e');

String errorText(BuildContext context, Object e) => isOffline(e) ? AppLocalizations.of(context).offline : switch (e) {
      ApiFailure f => f.message,
      PostgrestException p => p.message,
      _ => AppLocalizations.of(context).genericError,
    };

/// Shows a load error with its trace id and a retry button.
Widget loadError(BuildContext context, Object error, VoidCallback retry) {
  final t = AppLocalizations.of(context);
  final trace = error is ApiFailure && !isOffline(error) ? error.traceId : null;
  return Center(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      constraints: const BoxConstraints(maxWidth: 480),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ErrorBanner(errorText(context, error), traceId: trace),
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
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorText(context, e)), duration: const Duration(seconds: 8)));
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
