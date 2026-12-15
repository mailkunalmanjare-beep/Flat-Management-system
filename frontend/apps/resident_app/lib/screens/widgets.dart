import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:ui_kit/web_io.dart';

import '../l10n/app_localizations.dart';
import '../resident_session.dart';

export '../resident_session.dart' show Rec, db;

AppLocalizations l10n(BuildContext context) => AppLocalizations.of(context);

/// Page frame from RWSidebar / Topbar (Resident - UI): sidebar (Menu + My account + "Your owner" card) beside a
/// top bar (search, flat switcher, notifications, avatar) and the white page panel with the title row.
/// Below 1024 px the sidebar becomes a drawer.
/// +919822010001 → 98220 10001 (Indian mobiles); anything else as stored.
String phoneLabel(String p) {
  final d = p.replaceFirst(RegExp(r'^\+91'), '');
  return RegExp(r'^\d{10}$').hasMatch(d) ? '${d.substring(0, 5)} ${d.substring(5)}' : p;
}

/// MOB-03: the page a phone's back button goes to when nothing was opened on top of another page; null on Home.
String? parentOf(String path) => switch (path) {
      '/' => null,
      '/bills' || '/complaints' || '/notices' || '/more' || '/notifications' => '/',
      '/payments' || '/pay' => '/bills',
      _ => path.substring(0, path.lastIndexOf('/')),
    };

class ResidentShell extends StatelessWidget {
  const ResidentShell({
    super.key,
    required this.session,
    required this.title,
    required this.child,
    this.subtitle,
    this.actions = const [],
    this.tab,
    this.fab,
    this.wide = false,
    this.back,
  });

  final ResidentSession session;
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget child;

  /// Kept for callers; the sidebar highlights by route.
  final int? tab;

  /// Shown as a floating button at the bottom right of the panel.
  final Widget? fab;

  /// Dashboard-style pages use the whole panel width; others cap at 900 px.
  final bool wide;

  /// Link above the title ("← Back to bills").
  final (String, VoidCallback)? back;

  Future<void> _search(BuildContext context, String q) async {
    final t = l10n(context);
    q = q.trim();
    if (q.isEmpty) return;
    final like = '%${q.replaceAll(RegExp(r'[%_,()]'), '')}%';
    final r = await Future.wait<List<dynamic>>([
      db.from('invoices').select('id').eq('occupant_id', session.occupantId ?? '').ilike('invoice_no', like).limit(1),
      db.from('payments').select('id').eq('occupant_id', session.occupantId ?? '').ilike('receipt_no', like).limit(1),
      db.from('notices').select('id').ilike('title', like).limit(1),
    ]);
    if (!context.mounted) return;
    if (r[0].isNotEmpty) return context.go('/bills/${r[0].first['id']}');
    if (r[1].isNotEmpty) return context.go('/payments');
    if (r[2].isNotEmpty) return context.go('/notices');
    toast(context, t.searchNoMatch(q));
  }

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    final path = GoRouterState.of(context).matchedLocation;
    final up = parentOf(path);
    final first = ModalRoute.of(context)?.isFirst ?? true; // false: opened on top of another page
    final reload = Reload.maybeOf(context);
    return PopScope(
      canPop: up == null || !first,
      onPopInvokedWithResult: (done, _) {
        if (!done) context.go(up!);
      },
      child: ListenableBuilder(
      listenable: session,
      builder: (context, _) => FutureBuilder<Rec?>(
        future: session.owner(),
        builder: (context, owner) {
          final o = owner.data;
          final c = session.counts;
          String? n(int v) => v > 0 ? '$v' : null;
          final flat = session.flat == null ? null : session.flatLabel(session.flat).split(' · ').first;
          final phone = isPhone(context);
          Widget body = wide || phone ? child : Align(alignment: Alignment.topLeft, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 900), child: child));
          if (phone && reload != null) body = RefreshIndicator(onRefresh: reload, child: body);
          return AppShell(
            productName: session.me?.brand ?? productName,
            logoUrl: session.me?.logoUrl,
            currentPath: path,
            phone: PhoneNav(
              selected: switch (path.split('/')[1]) { 'bills' || 'payments' || 'pay' => 1, 'complaints' => 2, 'notices' => 3, 'more' => 4, _ => 0 },
              tabs: [
                NavItem(DIcons.home, t.navHome, '/'),
                NavItem(DIcons.invoices, t.navBills, '/bills', badge: n(c.bills)),
                NavItem(DIcons.complaints, t.navComplaints, '/complaints', badge: n(c.complaints)),
                NavItem(DIcons.notices, t.navNotices, '/notices', badge: n(c.notices)),
                NavItem(DIcons.dashboard, t.navMore, '/more', badge: n(session.agreementDue ? 1 : 0)),
              ],
              // a main tab has no back arrow
              onBack: const {'/', '/bills', '/complaints', '/notices', '/more'}.contains(path) ? null : () => first ? context.go(up!) : context.pop(),
              actions: [
                if (path != '/notifications')
                  IconButton(
                    tooltip: t.notifications,
                    onPressed: () => context.push('/notifications'),
                    icon: Badge(
                      isLabelVisible: session.unread > 0,
                      label: Text('${session.unread}'),
                      child: const LineIcon(DIcons.bell, size: 24, color: AppColors.text),
                    ),
                  ),
              ],
            ),
            onNavigate: context.go,
            title: title,
            subtitle: subtitle,
            largeTitle: wide,
            back: back,
            generalLabel: t.myAccount.toUpperCase(),
            menu: [
              NavItem(DIcons.dashboard, t.dashboard, '/'),
              NavItem(DIcons.invoices, t.navBills, '/bills', badge: n(c.bills)),
              NavItem(DIcons.payments, t.navPayments, '/payments'),
              NavItem(DIcons.complaints, t.navComplaints, '/complaints', badge: n(c.complaints)),
              NavItem(DIcons.notices, t.navNotices, '/notices', badge: n(c.notices)),
            ],
            general: [
              NavItem(DIcons.file, t.myLease, '/more/lease'),
              NavItem(DIcons.file, t.documents, '/more/documents'),
              NavItem(DIcons.occupants, t.navFamily, '/more/family'),
              if (session.isPrimary) NavItem(DIcons.file, t.policeVerification, '/more/police'),
              if (session.isPrimary) NavItem(DIcons.file, t.rentAgreement, '/more/agreement', badge: n(session.agreementDue ? 1 : 0)),
              NavItem(DIcons.settings, t.profileSettings, '/more/profile'),
              NavItem(DIcons.logout, t.logout, '#logout', onTap: session.signOut),
            ],
            promo: PromoCard(
              eyebrow: t.yourOwner,
              title: (o?['name'] ?? o?['organization'] ?? t.owner) as String,
              body: o == null
                  ? (flat ?? '')
                  : o['phone'] == null || o['name'] == null
                      ? (o['name'] == null ? (flat ?? '') : o['organization'] as String)
                      : t.ownerPhoneLine(o['organization'] as String, phoneLabel(o['phone'] as String)),
              action: t.raiseComplaint,
              onAction: () => context.go('/complaints/new'),
            ),
            topBar: TopBar(
              name: session.me?.name ?? session.signedInAs,
              role: flat == null ? t.residentRole : '${t.residentRole} · $flat',
              searchHint: t.searchResident,
              onSearch: (q) => _search(context, q),
              onMessages: () => context.go('/complaints'),
              onNotifications: () => context.go('/notifications'),
              unread: session.unread > 0,
              property: session.flats.isEmpty
                  ? null
                  : PopupMenuButton<String>(
                      tooltip: t.yourFlats,
                      offset: const Offset(0, 48),
                      enabled: session.flats.length > 1,
                      onSelected: session.selectFlat,
                      itemBuilder: (_) => [
                        for (final f in session.flats) PopupMenuItem(value: f['flat_id'] as String, child: Text(session.flatLabel(f))),
                      ],
                      child: IgnorePointer(child: GreyPill(label: session.flatLabel(session.flat), dropdown: session.flats.length > 1, height: 40)),
                    ),
              menuItems: [
                PopupMenuItem(onTap: () => context.go('/more/profile'), child: Text(t.profileSettings)),
                PopupMenuItem(onTap: () => context.go('/more'), child: Text(t.navMore)),
                PopupMenuItem(onTap: session.signOut, child: Text(t.signOut)),
              ],
            ),
            actions: actions,
            child: fab == null ? body : Stack(children: [Positioned.fill(child: body), Positioned(right: phone ? 16 : 24, bottom: phone ? 16 : 24, child: fab!)]),
          );
        },
      ),
      ),
    );
  }
}

/// Lets the page frame around a [Loaded] (or inside it) pull to refresh.
class Reload extends InheritedWidget {
  const Reload({super.key, required this.refresh, required super.child});

  final Future<void> Function() refresh;

  static Future<void> Function()? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<Reload>()?.refresh;

  @override
  bool updateShouldNotify(Reload old) => false;
}

/// Loads once, shows a spinner / error with retry / the content. Give it a key to reload on a flat switch.
/// With [cacheKey] the last result shows instantly when the page is opened again and is refreshed in the
/// background (the database is a few hundred ms away, so tab switches would otherwise wait every time).
/// A [Loaded] around a whole page passes [page], so the menu and title also show while loading and on an error.
class Loaded<T> extends StatefulWidget {
  const Loaded({super.key, required this.load, required this.builder, this.cacheKey, this.page});

  final Future<T> Function() load;
  final String? cacheKey;
  final (ResidentSession, String title)? page;
  final Widget Function(BuildContext context, T data, VoidCallback reload) builder;

  @override
  State<Loaded<T>> createState() => _LoadedState<T>();
}

/// Last data per user + [Loaded.cacheKey] for this browser tab.
final _pageCache = <String, Object?>{};

class _LoadedState<T> extends State<Loaded<T>> {
  late Future<T> _future = _fetch();

  /// [cached] false after a save: wait for the fresh data instead of flashing the old copy.
  Future<T> _fetch({bool cached = true}) {
    // per signed-in user, so a different login on the same browser never sees someone else's page
    final key = widget.cacheKey == null ? null : '${db.auth.currentUser?.id}:${widget.cacheKey}';
    final f = widget.load();
    if (key == null) return f;
    f.then<void>((v) => _pageCache[key] = v, onError: (_) {});
    final hit = _pageCache[key];
    // show the cached copy now; swap in the fresh one when it arrives
    if (cached && hit is T) {
      f.then((v) {
        if (mounted) setState(() {
          _future = Future.value(v);
        });
      }, onError: (_) {});
      return Future.value(hit);
    }
    return f;
  }

  void _reload() => setState(() {
        _future = _fetch(cached: false);
      });

  /// Pull to refresh: what is on the page stays until the new data is there, also when that fails.
  Future<void> _refresh() async {
    try {
      final v = await _fetch(cached: false);
      if (mounted) setState(() {
          _future = Future.value(v);
        });
    } catch (e) {
      if (mounted) toast(context, errorText(context, e));
    }
  }

  Widget _frame(Widget child) => widget.page == null ? child : ResidentShell(session: widget.page!.$1, title: widget.page!.$2, child: child);

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
        future: _future,
        builder: (context, s) {
          if (s.hasError) {
            return _frame(Material(color: Colors.transparent, child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  ErrorBanner(errorText(context, s.error!)),
                  TextButton(onPressed: _reload, child: Text(l10n(context).retry)),
                ]),
              ),
            )));
          }
          if (!s.hasData) return _frame(const Center(child: Padding(padding: EdgeInsets.all(48), child: CircularProgressIndicator())));
          final content = widget.builder(context, s.data as T, _reload);
          // around a page: the frame inside picks this up; inside a page: refresh here
          if (widget.page != null) return Reload(refresh: _refresh, child: content);
          return isPhone(context) && context.findAncestorWidgetOfExactType<PhoneFrame>() != null
              ? RefreshIndicator(onRefresh: _refresh, child: content)
              : content;
        },
      );
}

/// No internet: the web and the phone report it with different exceptions.
bool isOffline(Object e) =>
    (e is ApiFailure && e.code == 'NETWORK') ||
    RegExp('SocketException|ClientException|HandshakeException|AuthRetryableFetch|Connection closed').hasMatch('$e');

String errorText(BuildContext context, Object e) => isOffline(e) ? l10n(context).offline : switch (e) {
      ApiFailure f => f.message,
      PostgrestException p => p.message,
      AuthException a => a.message,
      _ => l10n(context).genericError,
    };

/// Runs a write; shows the API's message in a snackbar on failure. True on success.
Future<bool> runWrite(BuildContext context, Future<void> Function() action) async {
  try {
    await action();
    return true;
  } catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(errorText(context, e))));
    return false;
  }
}

void toast(BuildContext context, String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

/// PDF from Spring, opened in a new tab.
Future<void> openPdf(BuildContext context, ApiClient api, String path, String name) =>
    runWrite(context, () async => saveBytes('$name.pdf', await api.getBytes(path), 'application/pdf', open: true));

/// Picks a file, uploads it to Supabase Storage with a signed URL from Spring; returns (key, name).
Future<({String key, String name})?> pickAndUpload(BuildContext context, ApiClient api, String kind, {bool imagesOnly = false}) async {
  final f = await pickFile(imagesOnly ? '.jpg,.jpeg,.png' : '.pdf,.jpg,.jpeg,.png');
  final lower = f.name.toLowerCase();
  final type = lower.endsWith('.pdf') ? 'application/pdf' : lower.endsWith('.png') ? 'image/png' : 'image/jpeg';
  ({String key, String name})? out;
  if (!context.mounted) return null;
  await runWrite(context, () async {
    final u = await api.post('/files/upload-url', {'kind': kind, 'contentType': type, 'size': f.bytes.length});
    await api.putToStorage(u['url'] as String, f.bytes, type);
    out = (key: u['key'] as String, name: f.name);
  });
  return out;
}

/// Opens one of the resident's stored files (signed URL, checked by Spring).
Future<void> openStored(BuildContext context, ApiClient api, String key) => runWrite(context, () async {
      final r = await api.get('/resident/files', query: {'key': key});
      openUrl(r['url'] as String);
    });

ChipTone invoiceTone(String s) => switch (s) {
      'PAID' => ChipTone.success,
      'OVERDUE' => ChipTone.danger,
      'CANCELLED' => ChipTone.neutral,
      _ => ChipTone.warning,
    };

ChipTone complaintTone(String s) => switch (s) {
      'OPEN' || 'REOPENED' => ChipTone.warning,
      'IN_PROGRESS' => ChipTone.primary,
      'RESOLVED' || 'CLOSED' => ChipTone.success,
      _ => ChipTone.neutral,
    };

/// A list row with a status: the chip is at the right, on phones under the text, so a long name keeps its width.
class StatusTile extends StatelessWidget {
  const StatusTile({super.key, required this.leading, required this.title, this.subtitle, this.status, this.action, this.onTap});

  final Widget leading;
  final Widget title;
  final String? subtitle;
  final Widget? status;
  final Widget? action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final phone = isPhone(context);
    final sub = subtitle == null || subtitle!.isEmpty ? null : Text(subtitle!);
    return ListTile(
      leading: leading,
      title: title,
      subtitle: phone && status != null
          ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [?sub, const SizedBox(height: 6), status!])
          : sub,
      trailing: phone || status == null ? action : Row(mainAxisSize: MainAxisSize.min, children: [status!, ?action]),
      onTap: onTap,
    );
  }
}

Widget sectionTitle(BuildContext context, String text, {Widget? action}) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Row(children: [
        Expanded(child: Text(text, style: Theme.of(context).textTheme.titleMedium)),
        ?action,
      ]),
    );

const listPadding = EdgeInsets.fromLTRB(16, 8, 16, 96);

/// Simple form dialog; [onSave] returns true to close.
Future<void> formDialog(BuildContext context, {required String title, required List<Widget> children, required Future<bool> Function() onSave, String? saveLabel}) {
  final key = GlobalKey<FormState>();
  return showDialog<void>(
    context: context,
    useSafeArea: false,
    builder: (c) {
      var busy = false;
      return StatefulBuilder(
        builder: (c, set) => AppDialog(
          title: title,
          content: Form(key: key, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: Text(l10n(context).cancel)),
            FilledButton(
              onPressed: busy
                  ? null
                  : () async {
                      if (!key.currentState!.validate()) return;
                      set(() => busy = true);
                      final ok = await onSave();
                      if (c.mounted) ok ? Navigator.pop(c) : set(() => busy = false);
                    },
              child: Text(saveLabel ?? l10n(context).save),
            ),
          ],
        ),
      );
    },
  );
}

Widget field(TextEditingController c, String label, {String? Function(String?)? validator, int maxLines = 1, TextInputType? type}) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(controller: c, decoration: InputDecoration(labelText: label), validator: validator, maxLines: maxLines, keyboardType: type),
    );

/// A bill's name: its month, or (one-time charge without a month) its first line's description.
String billTitle(Rec b) {
  final p = b['period'] as String?;
  if (p != null && p.isNotEmpty) return fmtPeriod(p);
  final items = (b['invoice_items'] as List?) ?? const [];
  return items.isEmpty ? (b['invoice_no'] as String? ?? '') : (items.first as Rec)['description'] as String;
}
