import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import '../resident_session.dart';
import 'widgets.dart';

/// P2-RNT-01 Notices (RWNotices): All / Maintenance / Meeting / Billing tabs and a grid of notice cards (category chip,
/// when, title, text, "<owner>, owner"); unread cards have a blue border. Opening one shows it in full and marks it read.
class NoticesScreen extends StatefulWidget {
  const NoticesScreen({super.key, required this.session});

  final ResidentSession session;

  @override
  State<NoticesScreen> createState() => _NoticesScreenState();
}

class _NoticesScreenState extends State<NoticesScreen> {
  int _tab = 0;
  static const _cats = [null, 'MAINTENANCE', 'MEETING', 'BILLING'];

  ResidentSession get session => widget.session;

  static bool _unread(Rec n) => (n['notice_reads'] as List).isEmpty;

  Future<void> _read(Rec n) => session.api.post('/resident/notices/${n['id']}/read', const {}).then((_) => session.refreshCounts());

  Future<void> _open(BuildContext context, Rec n, VoidCallback reload) async {
    if (_unread(n)) _read(n).then((_) => reload(), onError: (_) {});
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(n['title'] as String),
        content: SizedBox(
          width: 520,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(fmtDateTime(n['published_at']), style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
            const SizedBox(height: 12),
            SelectableText(n['body'] as String),
          ]),
        ),
        actions: [FilledButton(onPressed: () => Navigator.pop(c), child: Text(l10n(context).close))],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    return Loaded(
      cacheKey: 'notices',
      load: () async => (await db
              .from('notices')
              .select('id, title, body, category, published_at, notice_reads(user_id)')
              .order('published_at', ascending: false)
              .limit(100))
          .cast<Rec>(),
      builder: (context, all, reload) {
        final unread = all.where(_unread).toList();
        final list = _cats[_tab] == null ? all : all.where((n) => n['category'] == _cats[_tab]).toList();
        return ResidentShell(
          session: session,
          title: t.navNotices,
          subtitle: t.unreadCount(unread.length),
          wide: true,
          actions: [
            PillTabs(labels: [t.tabAll, t.catMAINTENANCE, t.catMEETING, t.catBILLING], selected: _tab, onSelect: (i) => setState(() => _tab = i)),
            if (unread.isNotEmpty)
              TextButton.icon(
                style: TextButton.styleFrom(backgroundColor: AppColors.surfaceAlt),
                icon: const Icon(Icons.check, size: 18),
                label: Text(t.markAllRead),
                onPressed: () async {
                  await runWrite(context, () => Future.wait(unread.map(_read)));
                  reload();
                },
              ),
          ],
          child: list.isEmpty
              ? EmptyState(icon: Icons.campaign_outlined, message: t.noticesEmpty)
              : LayoutBuilder(builder: (context, box) {
                  final cols = box.maxWidth >= 1100 ? 3 : (box.maxWidth >= 700 ? 2 : 1);
                  return ListView(padding: panelPadding, children: [
                    for (var i = 0; i < list.length; i += cols)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: IntrinsicHeight(
                          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            for (var j = i; j < i + cols; j++) ...[
                              if (j > i) const SizedBox(width: 16),
                              Expanded(child: j < list.length ? _NoticeCard(session: session, n: list[j], onTap: () => _open(context, list[j], reload)) : const SizedBox()),
                            ],
                          ]),
                        ),
                      ),
                  ]);
                }),
        );
      },
    );
  }
}

/// "2 hours ago", "Yesterday", else "28 Nov".
String noticeWhen(AppLocalizations t, String iso) {
  final at = DateTime.parse(iso).toLocal();
  final now = DateTime.now();
  final days = DateTime(now.year, now.month, now.day).difference(DateTime(at.year, at.month, at.day)).inDays;
  if (days == 0) {
    final h = now.difference(at).inHours;
    return h < 1 ? t.minutesAgo : t.hoursAgo(h);
  }
  if (days == 1) return t.yesterday;
  return DateFormat(at.year == now.year ? 'dd MMM' : 'dd MMM yyyy').format(at);
}

String categoryLabel(AppLocalizations t, String? c) => switch (c) {
      'MAINTENANCE' => t.catMAINTENANCE,
      'MEETING' => t.catMEETING,
      'BILLING' => t.catBILLING,
      _ => t.catGENERAL,
    };

ChipTone categoryTone(String? c) => switch (c) {
      'MAINTENANCE' => ChipTone.warning,
      'MEETING' => ChipTone.primary,
      _ => ChipTone.neutral,
    };

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({required this.session, required this.n, required this.onTap});

  final ResidentSession session;
  final Rec n;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    final unread = (n['notice_reads'] as List).isEmpty;
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppShape.card),
        side: BorderSide(color: unread ? AppColors.primaryMuted : AppColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppShape.card),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              StatusChip(categoryLabel(t, n['category'] as String?), categoryTone(n['category'] as String?)),
              const Spacer(),
              Text(noticeWhen(t, n['published_at'] as String), style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
            ]),
            const SizedBox(height: 14),
            Text(n['title'] as String, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            Text(n['body'] as String, maxLines: 4, overflow: TextOverflow.ellipsis, style: const TextStyle(height: 1.5)),
            const Spacer(),
            const SizedBox(height: 14),
            FutureBuilder<Rec?>(
              future: session.owner(),
              builder: (_, o) {
                final name = (o.data?['name'] ?? o.data?['organization']) as String?;
                if (name == null) return const SizedBox();
                return Row(children: [
                  Initials(name, size: 26, tone: ChipTone.neutral),
                  const SizedBox(width: 8),
                  Text(t.noticeAuthor(name), style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                ]);
              },
            ),
          ]),
        ),
      ),
    );
  }
}

/// P2-RNT-03: notification centre; the bell badge updates live (ResidentSession).
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key, required this.session});

  final ResidentSession session;

  static IconData _icon(String type) => switch (type) {
        'BILL' => Icons.receipt_long_outlined,
        'PAYMENT' => Icons.check_circle_outline,
        'NOTICE' => Icons.campaign_outlined,
        'COMPLAINT' => Icons.build_outlined,
        'LEASE' => Icons.description_outlined,
        'DOCUMENT' => Icons.folder_outlined,
        _ => Icons.notifications_outlined,
      };

  /// Deep link from the notification's data.
  static String? linkOf(Rec n) {
    final d = (n['data'] as Rec?) ?? const {};
    if (d['complaint_id'] != null) return '/complaints/${d['complaint_id']}';
    if (d['invoice_id'] != null) return '/bills/${d['invoice_id']}';
    if (d['notice_id'] != null) return '/notices';
    return switch (n['type']) { 'LEASE' => '/more/lease', 'DOCUMENT' => '/more/documents', _ => null };
  }

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    return ResidentShell(
      session: session,
      title: t.notifications,
      child: Loaded(
        key: ValueKey(session.unread),
        load: () async => (await db.from('notifications').select().order('created_at', ascending: false).limit(100)).cast<Rec>(),
        builder: (context, list, reload) => list.isEmpty
            ? EmptyState(icon: Icons.notifications_none, message: t.noNotifications)
            : ListView(padding: listPadding, children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    icon: const Icon(Icons.done_all),
                    label: Text(t.markAllRead),
                    onPressed: () async {
                      await runWrite(context, () => session.api.post('/notifications/read', const {}));
                      await session.refreshUnread();
                    },
                  ),
                ),
                for (final n in list)
                  Card(
                    color: n['read_at'] == null ? AppColors.primarySoft : null,
                    child: ListTile(
                      leading: Icon(_icon(n['type'] as String), color: AppColors.primary),
                      title: Text(n['title'] as String, style: TextStyle(fontWeight: n['read_at'] == null ? FontWeight.w600 : null)),
                      subtitle: Text([if (n['body'] != null) n['body'], fmtDateTime(n['created_at'])].join('\n')),
                      isThreeLine: n['body'] != null,
                      onTap: () async {
                        if (n['read_at'] == null) {
                          await session.api.post('/notifications/read?id=${n['id']}', const {});
                          await session.refreshUnread();
                        }
                        final link = linkOf(n);
                        if (link != null && context.mounted) context.push(link);
                      },
                    ),
                  ),
              ]),
      ),
    );
  }
}
