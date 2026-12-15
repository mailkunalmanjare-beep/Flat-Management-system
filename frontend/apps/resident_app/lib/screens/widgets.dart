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
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) => FutureBuilder<Rec?>(
        future: session.owner(),
        builder: (context, owner) {
          final o = owner.data;
          final c = session.counts;
          String? n(int v) => v > 0 ? '$v' : null;
          final flat = session.flat == null ? null : session.flatLabel(session.flat).split(' · ').first;
          final body = wide ? child : Align(alignment: Alignment.topLeft, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 900), child: child));
          return AppShell(
            productName: session.me?.brand ?? productName,
            logoUrl: session.me?.logoUrl,
            currentPath: GoRouterState.of(context).matchedLocation,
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
            child: fab == null ? body : Stack(children: [Positioned.fill(child: body), Positioned(right: 24, bottom: 24, child: fab!)]),
          );
        },
      ),
    );
  }
}

/// Loads once, shows a spinner / error with retry / the content. Give it a key to reload on a flat switch.
/// With [cacheKey] the last result shows instantly when the page is opened again and is refreshed in the
/// background (the database is a few hundred ms away, so tab switches would otherwise wait every time).
class Loaded<T> extends StatefulWidget {
  const Loaded({super.key, required this.load, required this.builder, this.cacheKey});

  final Future<T> Function() load;
  final String? cacheKey;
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
    f.then((v) => _pageCache[key] = v, onError: (_) {});
    final hit = _pageCache[key];
    // show the cached copy now; swap in the fresh one when it arrives
    if (cached && hit is T) {
      f.then((v) {
        if (mounted) setState(() => _future = Future.value(v));
      }, onError: (_) {});
      return Future.value(hit);
    }
    return f;
  }

  void _reload() => setState(() => _future = _fetch(cached: false));

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
        future: _future,
        builder: (context, s) {
          if (s.hasError) {
            return Material(color: Colors.transparent, child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  ErrorBanner(errorText(context, s.error!)),
                  TextButton(onPressed: _reload, child: Text(l10n(context).retry)),
                ]),
              ),
            ));
          }
          if (!s.hasData) return const Center(child: Padding(padding: EdgeInsets.all(48), child: CircularProgressIndicator()));
          return widget.builder(context, s.data as T, _reload);
        },
      );
}

String errorText(BuildContext context, Object e) => switch (e) {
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
    builder: (c) {
      var busy = false;
      return StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: 420,
            child: Form(key: key, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: children))),
          ),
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
