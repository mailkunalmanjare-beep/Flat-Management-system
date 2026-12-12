import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import '../ops_session.dart';

typedef Rec = Map<String, dynamic>;

const pagePadding = EdgeInsets.fromLTRB(0, 8, 0, 32);

/// ADR-043, ADR-044: what waits for the operator (menu badges), fetched at most once a minute.
class OpsWaiting {
  static DateTime _at = DateTime(2000);
  static Future<({int police, int agreements})>? _future;

  static Future<int> _count(ApiClient api, String what) =>
      api.get('/ops/$what/waiting').then((r) => (r['count'] as num).toInt()).catchError((_) {
        _future = null;
        return 0;
      });

  static Future<({int police, int agreements})> get(ApiClient api) {
    if (_future == null || DateTime.now().difference(_at) > const Duration(seconds: 60)) {
      _at = DateTime.now();
      _future = (_count(api, 'police-verifications'), _count(api, 'rent-agreements')).wait.then((r) => (police: r.$1, agreements: r.$2));
    }
    return _future!;
  }

  static void invalidate() => _future = null;
}

/// The operator's frame: sidebar with the pages, sign out.
class OpsShell extends StatelessWidget {
  const OpsShell({
    super.key,
    required this.session,
    required this.title,
    required this.child,
    this.subtitle,
    this.actions = const [],
    this.back,
  });

  final OpsSession session;
  final String title;
  final String? subtitle;
  final Widget child;
  final List<Widget> actions;
  final (String, String)? back; // (label, path): "← All organizations"

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    String? badge(int? n) => (n ?? 0) > 0 ? '$n' : null;
    return FutureBuilder(
      future: OpsWaiting.get(session.api),
      builder: (context, waiting) => AppShell(
        productName: t.appName,
        currentPath: GoRouterState.of(context).matchedLocation,
        onNavigate: context.go,
        title: title,
        subtitle: subtitle,
        actions: actions,
        back: back == null ? null : (back!.$1, () => context.go(back!.$2)),
        menu: [
          NavItem(DIcons.dashboard, t.navDashboard, '/'),
          NavItem(DIcons.properties, t.navOrganizations, '/organizations'),
          NavItem(DIcons.mail, t.navOwnerInvites, '/owner-invites'),
          NavItem(DIcons.file, t.navPolice, '/police', badge: badge(waiting.data?.police)),
          NavItem(DIcons.file, t.navAgreements, '/agreements', badge: badge(waiting.data?.agreements)),
          NavItem(DIcons.occupants, t.navUsers, '/users'),
          NavItem(DIcons.notices, t.navAnnouncements, '/announcements'),
          NavItem(DIcons.invoices, t.navPlans, '/plans'),
          NavItem(DIcons.settings, t.navJobs, '/jobs'),
        ],
        general: [NavItem(DIcons.logout, t.signOut, '/logout', onTap: session.signOut)],
        child: child,
      ),
    );
  }
}

/// Loads once, shows a spinner / error with retry, rebuilds with [reload].
class Loaded<T> extends StatefulWidget {
  const Loaded({super.key, required this.load, required this.builder});

  final Future<T> Function() load;
  final Widget Function(BuildContext context, T data, VoidCallback reload) builder;

  @override
  State<Loaded<T>> createState() => _LoadedState<T>();
}

class _LoadedState<T> extends State<Loaded<T>> {
  late Future<T> _future = widget.load();

  void _reload() => setState(() {
        _future = widget.load();
      });

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: _future,
    builder: (context, s) {
      if (s.hasError) {
        final e = s.error;
        return Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ErrorBanner(e is ApiFailure ? e.message : '$e'),
              const SizedBox(height: 12),
              TextButton(onPressed: _reload, child: Text(AppLocalizations.of(context).tryAgain)),
            ],
          ),
        );
      }
      if (!s.hasData) return const Center(child: CircularProgressIndicator());
      return widget.builder(context, s.data as T, _reload);
    },
  );
}

/// Runs a write; shows the server's message on failure. True when it worked.
Future<bool> runWrite(BuildContext context, Future<void> Function() action) async {
  try {
    await action();
    return true;
  } on ApiFailure catch (e) {
    if (context.mounted)
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message), duration: const Duration(seconds: 8)));
    return false;
  }
}

/// ADR-041: every support action asks why (kept in the audit log). Null = cancelled.
Future<String?> askReason(BuildContext context, {required String title, required String body, required String action, bool danger = true}) {
  final t = AppLocalizations.of(context);
  final c = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(body),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('reason'),
              controller: c,
              autofocus: true,
              maxLength: 300,
              maxLines: 2,
              decoration: InputDecoration(labelText: t.reason, hintText: t.reasonHint),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d), child: Text(t.cancel)),
        FilledButton(
          key: const ValueKey('confirmReason'),
          style: danger ? FilledButton.styleFrom(backgroundColor: AppColors.danger) : null,
          onPressed: () => c.text.trim().isEmpty ? null : Navigator.pop(d, c.text.trim()),
          child: Text(action),
        ),
      ],
    ),
  );
}

ChipTone statusTone(String? s) => s == 'ACTIVE' ? ChipTone.success : ChipTone.danger;
