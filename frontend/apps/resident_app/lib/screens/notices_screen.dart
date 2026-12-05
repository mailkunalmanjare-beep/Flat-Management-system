import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../resident_session.dart';
import 'widgets.dart';

/// P2-RNT-01: notices addressed to the resident (RLS), unread ones marked New; opening one marks it read.
class NoticesScreen extends StatelessWidget {
  const NoticesScreen({super.key, required this.session});

  final ResidentSession session;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    return ResidentShell(
      session: session,
      title: t.navNotices,
      tab: 3,
      child: Loaded(
        cacheKey: 'notices',
        load: () async => (await db.from('notices').select('id, title, body, published_at, notice_reads(user_id)')
                .order('published_at', ascending: false).limit(100))
            .cast<Rec>(),
        builder: (context, list, reload) => list.isEmpty
            ? EmptyState(icon: Icons.campaign_outlined, message: t.noticesEmpty)
            : ListView(padding: listPadding, children: [
                for (final n in list)
                  Card(
                    child: ExpansionTile(
                      leading: const Icon(Icons.campaign_outlined, color: AppColors.primary),
                      title: Text(n['title'] as String),
                      subtitle: Text(fmtDateTime(n['published_at'])),
                      trailing: (n['notice_reads'] as List).isEmpty ? StatusChip(t.newBadge, ChipTone.primary) : null,
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      expandedCrossAxisAlignment: CrossAxisAlignment.start,
                      onExpansionChanged: (open) async {
                        if (open && (n['notice_reads'] as List).isEmpty) {
                          await runWrite(context, () => session.api.post('/resident/notices/${n['id']}/read', const {}));
                          reload();
                        }
                      },
                      children: [SelectableText(n['body'] as String)],
                    ),
                  ),
              ]),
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
