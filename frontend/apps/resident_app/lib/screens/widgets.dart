import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:ui_kit/web_io.dart';

import '../l10n/app_localizations.dart';
import '../resident_session.dart';

export '../resident_session.dart' show Rec, db;

AppLocalizations l10n(BuildContext context) => AppLocalizations.of(context);

/// Mobile-first page frame: top bar (flat switcher, notifications bell with live badge) and bottom navigation.
class ResidentShell extends StatelessWidget {
  const ResidentShell({super.key, required this.session, required this.title, required this.child, this.tab, this.fab, this.wide = false});

  final ResidentSession session;
  final String title;
  final Widget child;

  /// Side-nav index; null on detail pages (a back arrow on phones).
  final int? tab;
  final Widget? fab;

  /// Dashboard-style pages use more of a large screen.
  final bool wide;

  static const _paths = ['/', '/bills', '/complaints', '/notices', '/more/profile', '/more'];

  /// Left navigation: a fixed sidebar from 900 px, a slide-out drawer (☰) below that.
  Widget _nav(BuildContext context, {required bool inDrawer}) {
    final t = l10n(context);
    return NavigationDrawer(
      selectedIndex: tab,
      backgroundColor: AppColors.surface,
      onDestinationSelected: (i) {
        if (inDrawer) Navigator.pop(context);
        context.go(_paths[i]);
      },
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 20, 16, 4),
          child: Row(children: [
            const Icon(Icons.apartment, color: AppColors.primary),
            const SizedBox(width: 10),
            Text(t.appName, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
          ]),
        ),
        if (session.flats.isNotEmpty)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 28),
            dense: true,
            title: Text(session.flatLabel(session.flat), style: const TextStyle(color: AppColors.textMuted)),
            trailing: session.flats.length > 1 ? const Icon(Icons.swap_horiz, size: 18) : null,
            onTap: session.flats.length > 1 ? () => _switchFlat(context) : null,
          ),
        const Divider(indent: 28, endIndent: 28),
        NavigationDrawerDestination(icon: const Icon(Icons.dashboard_outlined), selectedIcon: const Icon(Icons.dashboard), label: Text(t.dashboard)),
        NavigationDrawerDestination(icon: const Icon(Icons.receipt_long_outlined), selectedIcon: const Icon(Icons.receipt_long), label: Text(t.navBills)),
        NavigationDrawerDestination(icon: const Icon(Icons.build_outlined), selectedIcon: const Icon(Icons.build), label: Text(t.navComplaints)),
        NavigationDrawerDestination(
          icon: Badge(isLabelVisible: session.unread > 0, label: Text('${session.unread}'), child: const Icon(Icons.campaign_outlined)),
          selectedIcon: const Icon(Icons.campaign),
          label: Text(t.navNotices),
        ),
        NavigationDrawerDestination(icon: const Icon(Icons.verified_user_outlined), selectedIcon: const Icon(Icons.verified_user), label: Text(t.myProfile)),
        NavigationDrawerDestination(icon: const Icon(Icons.more_horiz), label: Text(t.navMore)),
        const Divider(indent: 28, endIndent: 28),
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 28),
          leading: const Icon(Icons.logout),
          title: Text(t.signOut),
          onTap: session.signOut,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) => LayoutBuilder(builder: (context, box) {
        final desktop = box.maxWidth >= 900;
        final page = Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: !desktop || tab == null,
            title: Text(title),
            actions: [
              IconButton(
                tooltip: t.notifications,
                onPressed: () => context.push('/notifications'),
                icon: Badge(
                  isLabelVisible: session.unread > 0,
                  label: Text('${session.unread}'),
                  child: const Icon(Icons.notifications_outlined),
                ),
              ),
              const SizedBox(width: 8),
            ],
          ),
          drawer: desktop ? null : _nav(context, inDrawer: true),
          floatingActionButton: fab,
          body: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(constraints: BoxConstraints(maxWidth: wide ? 1160 : 760), child: child),
          ),
        );
        if (!desktop) return page;
        return Row(children: [
          SizedBox(width: 264, child: _nav(context, inDrawer: false)),
          const VerticalDivider(width: 1),
          Expanded(child: page),
        ]);
      }),
    );
  }

  /// P2-RES-03: flat switcher when linked to more than one flat.
  void _switchFlat(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        builder: (c) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(title: Text(l10n(context).yourFlats, style: Theme.of(context).textTheme.titleMedium)),
            for (final f in session.flats)
              ListTile(
                leading: const Icon(Icons.apartment),
                title: Text(session.flatLabel(f)),
                subtitle: Text(f['relation'] == 'PRIMARY' ? l10n(context).primaryTenant : l10n(context).familyMember),
                trailing: f['flat_id'] == session.flatId ? const Icon(Icons.check, color: AppColors.primary) : null,
                onTap: () {
                  session.selectFlat(f['flat_id'] as String);
                  Navigator.pop(c);
                },
              ),
          ]),
        ),
      );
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
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  ErrorBanner(errorText(context, s.error!)),
                  TextButton(onPressed: _reload, child: Text(l10n(context).retry)),
                ]),
              ),
            );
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
