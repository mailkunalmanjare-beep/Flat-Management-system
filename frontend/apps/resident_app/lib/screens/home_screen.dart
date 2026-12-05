import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../resident_session.dart';
import 'profile_screen.dart';
import 'widgets.dart';

/// P2-RBL-01: total due, next due date, Pay, latest notices, open complaints — for the selected flat.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.session});

  final ResidentSession session;

  Future<(List<Rec>, List<Rec>, List<Rec>, bool)> _load() async {
    final occupant = session.occupantId!;
    final kyc = loadKyc(session);
    final results = await Future.wait([
      db.from('invoices').select('id, total, amount_paid, due_date, status').eq('occupant_id', occupant)
          .inFilter('status', ['UNPAID', 'PARTIAL', 'OVERDUE']).order('due_date'),
      db.from('notices').select('id, title, body, published_at, notice_reads(user_id)').order('published_at', ascending: false).limit(3),
      db.from('complaints').select('id, title, category, status, created_at').eq('flat_id', session.flatId!)
          .neq('status', 'CLOSED').order('created_at', ascending: false).limit(5),
    ]);
    final (occ, docs) = await kyc;
    return (results[0].cast<Rec>(), results[1].cast<Rec>(), results[2].cast<Rec>(), kycComplete(occ, docs));
  }

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    return ResidentShell(
      session: session,
      title: t.hello(session.me?.name ?? ''),
      tab: 0,
      child: ListenableBuilder(
        listenable: session,
        builder: (context, _) => Loaded(
          key: ValueKey(session.flatId),
          load: _load,
          builder: (context, data, reload) {
            final (bills, notices, complaints, kycDone) = data;
            final due = bills.fold<num>(0, (s, b) => s + num2(b['total']) - num2(b['amount_paid']));
            final overdue = bills.any((b) => b['status'] == 'OVERDUE');
            return RefreshIndicator(
              onRefresh: () async => reload(),
              child: ListView(padding: listPadding, children: [
                if (!kycDone) ...[
                  Card(
                    color: AppColors.warningSoft,
                    child: ListTile(
                      leading: const Icon(Icons.verified_user_outlined, color: AppColors.warning),
                      title: Text(t.completeProfile, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(t.completeProfileBody),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push('/more/profile'),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                KpiCard(
                  icon: Icons.account_balance_wallet_outlined,
                  label: t.totalDue,
                  value: inr(due),
                  caption: bills.isEmpty ? t.allPaid : t.nextDue(fmtDate(bills.first['due_date'])),
                  hero: !overdue,
                  danger: overdue,
                ),
                if (bills.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: () => context.go(bills.length == 1 ? '/bills/${bills.first['id']}' : '/bills'),
                    icon: const Icon(Icons.payments_outlined),
                    label: Text(t.payNow),
                  ),
                ],
                sectionTitle(context, t.latestNotices, action: TextButton(onPressed: () => context.go('/notices'), child: Text(t.seeAll))),
                if (notices.isEmpty) Text(t.noNotices, style: const TextStyle(color: AppColors.textMuted)),
                for (final n in notices)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.campaign_outlined, color: AppColors.primary),
                      title: Text(n['title'] as String),
                      subtitle: Text(n['body'] as String, maxLines: 2, overflow: TextOverflow.ellipsis),
                      trailing: (n['notice_reads'] as List).isEmpty ? StatusChip(t.newBadge, ChipTone.primary) : null,
                      onTap: () => context.go('/notices'),
                    ),
                  ),
                sectionTitle(context, t.openComplaints,
                    action: TextButton(onPressed: () => context.push('/complaints/new'), child: Text(t.newComplaint))),
                if (complaints.isEmpty) Text(t.noOpenComplaints, style: const TextStyle(color: AppColors.textMuted)),
                for (final c in complaints)
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.build_outlined),
                      title: Text(c['title'] as String),
                      subtitle: Text('${t.complaintCategory(c['category'] as String)} · ${fmtDate(c['created_at'])}'),
                      trailing: StatusChip(t.complaintStatus(c['status'] as String), complaintTone(c['status'] as String)),
                      onTap: () => context.push('/complaints/${c['id']}'),
                    ),
                  ),
              ]),
            );
          },
        ),
      ),
    );
  }
}
