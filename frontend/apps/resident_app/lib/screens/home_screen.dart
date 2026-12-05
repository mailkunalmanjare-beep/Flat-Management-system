import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:ui_kit/ui_kit.dart';

import '../resident_session.dart';
import 'profile_screen.dart';
import 'widgets.dart';

/// Everything the dashboard shows, worked out from the resident's own rows (RLS: own occupancy only).
class DashData {
  DashData(this.dues, this.invoices, this.payments, this.lease, this.notices, this.complaints, this.kycDone);

  final List<Rec> dues, invoices, payments, notices, complaints;
  final Rec? lease;
  final bool kycDone;

  Rec? get deposit {
    final d = lease?['deposits'];
    return d is List ? (d.isEmpty ? null : d.first as Rec) : d as Rec?;
  }

  num get totalDue => dues.fold<num>(0, (s, b) => s + num2(b['total']) - num2(b['amount_paid']));
  bool get overdue => dues.any((b) => b['status'] == 'OVERDUE');

  static bool _bill(Rec p) => p['type'] != 'DEPOSIT' && p['type'] != 'REFUND';

  /// Paid towards bills (reversals are negative); deposit payments are counted separately.
  num get totalPaid => payments.where(_bill).fold<num>(0, (s, p) => s + num2(p['amount']));
  num get paidThisYear => payments
      .where((p) => _bill(p) && DateTime.parse(p['paid_at'] as String).toLocal().year == DateTime.now().year)
      .fold<num>(0, (s, p) => s + num2(p['amount']));

  /// Rent share of what was paid on each bill (a bill mixes rent, maintenance, water…): paid × rent ÷ total.
  num get rentPaid => invoices.fold<num>(0, (s, i) {
        final total = num2(i['total']);
        final rent = (i['invoice_items'] as List).where((x) => x['charge_type'] == 'RENT').fold<num>(0, (a, x) => a + num2(x['amount']));
        return total <= 0 ? s : s + num2(i['amount_paid']) * rent / total;
      });

  /// Bill payments per month, oldest first, for the last 12 months.
  List<(DateTime, num)> get last12 {
    final now = DateTime.now();
    return [
      for (var k = 11; k >= 0; k--)
        () {
          final m = DateTime(now.year, now.month - k);
          final sum = payments.where((p) {
            if (!_bill(p)) return false;
            final d = DateTime.parse(p['paid_at'] as String).toLocal();
            return d.year == m.year && d.month == m.month;
          }).fold<num>(0, (s, p) => s + num2(p['amount']));
          return (m, sum);
        }(),
    ];
  }
}

/// P2-RBL-01 resident dashboard: dues, money spent on rent and bills, deposit given, lease, payments chart,
/// latest notices and open complaints — for the selected flat.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.session});

  final ResidentSession session;

  Future<DashData> _load() async {
    final occupant = session.occupantId!;
    final kyc = loadKyc(session);
    final r = await Future.wait([
      db.from('invoices').select('id, total, amount_paid, due_date, status, invoice_items(charge_type, amount)').eq('occupant_id', occupant).order('due_date'),
      db.from('payments').select('amount, type, paid_at').eq('occupant_id', occupant),
      db.from('leases').select('monthly_rent, start_date, end_date, deposits(amount, received, refunded, status)').eq('occupant_id', occupant).eq('status', 'ACTIVE'),
      db.from('notices').select('id, title, body, published_at, notice_reads(user_id)').order('published_at', ascending: false).limit(3),
      db.from('complaints').select('id, title, category, status, created_at').eq('flat_id', session.flatId!)
          .neq('status', 'CLOSED').order('created_at', ascending: false).limit(5),
    ]);
    final invoices = r[0].cast<Rec>();
    final (occ, docs) = await kyc;
    return DashData(
      invoices.where((b) => const ['UNPAID', 'PARTIAL', 'OVERDUE'].contains(b['status'])).toList(),
      invoices,
      r[1].cast<Rec>(),
      r[2].isEmpty ? null : r[2].first,
      r[3].cast<Rec>(),
      r[4].cast<Rec>(),
      kycComplete(occ, docs),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    return ResidentShell(
      session: session,
      title: t.hello(session.me?.name ?? ''),
      tab: 0,
      wide: true,
      child: Loaded(
        key: ValueKey(session.flatId),
        cacheKey: 'dashboard:${session.flatId}',
        load: _load,
        builder: (context, d, reload) {
          final deposit = d.deposit;
          return RefreshIndicator(
            onRefresh: () async => reload(),
            child: ListView(padding: listPadding, children: [
              if (!d.kycDone) ...[
                Card(
                  color: AppColors.warningSoft,
                  child: ListTile(
                    leading: const Icon(Icons.verified_user_outlined, color: AppColors.warning),
                    title: Text(t.completeProfile, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(t.completeProfileBody),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.go('/more/profile'),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              GridView.extent(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                maxCrossAxisExtent: 280,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.6,
                children: [
                  KpiCard(
                    icon: Icons.account_balance_wallet_outlined,
                    label: t.totalDue,
                    value: inr(d.totalDue),
                    caption: d.dues.isEmpty ? t.allPaid : t.nextDue(fmtDate(d.dues.first['due_date'])),
                    hero: !d.overdue,
                    danger: d.overdue,
                    onTap: () => context.go('/bills'),
                  ),
                  KpiCard(
                    icon: Icons.home_outlined,
                    label: t.rentPaid,
                    value: inr(d.rentPaid),
                    caption: d.lease == null ? null : '${t.monthlyRent}: ${inr(d.lease!['monthly_rent'])}',
                  ),
                  KpiCard(
                    icon: Icons.payments_outlined,
                    label: t.totalPaid,
                    value: inr(d.totalPaid),
                    caption: '${t.thisYear}: ${inr(d.paidThisYear)}',
                    onTap: () => context.go('/bills'),
                  ),
                  KpiCard(
                    icon: Icons.savings_outlined,
                    label: t.depositGiven,
                    value: inr(deposit?['received'] ?? 0),
                    caption: deposit == null ? t.noDeposit : t.ofAmount(inr(deposit['amount'])),
                  ),
                ],
              ),
              if (d.dues.isNotEmpty) ...[
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.icon(
                    onPressed: () => context.go(d.dues.length == 1 ? '/bills/${d.dues.first['id']}' : '/bills'),
                    icon: const Icon(Icons.payments_outlined),
                    label: Text(t.payNow),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              LayoutBuilder(builder: (context, box) {
                final chart = _PaymentsChart(months: d.last12, title: t.paymentsLast12);
                final lease = _LeaseCard(d: d);
                return box.maxWidth >= 760
                    ? IntrinsicHeight(
                        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Expanded(flex: 3, child: chart),
                          const SizedBox(width: 12),
                          Expanded(flex: 2, child: lease),
                        ]),
                      )
                    : Column(children: [chart, const SizedBox(height: 12), lease]);
              }),
              sectionTitle(context, t.latestNotices, action: TextButton(onPressed: () => context.go('/notices'), child: Text(t.seeAll))),
              if (d.notices.isEmpty) Text(t.noNotices, style: const TextStyle(color: AppColors.textMuted)),
              for (final n in d.notices)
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
              if (d.complaints.isEmpty) Text(t.noOpenComplaints, style: const TextStyle(color: AppColors.textMuted)),
              for (final c in d.complaints)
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
    );
  }
}

/// Lease and deposit facts.
class _LeaseCard extends StatelessWidget {
  const _LeaseCard({required this.d});

  final DashData d;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    final l = d.lease, dep = d.deposit;
    Widget row(String k, String v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            Expanded(child: Text(k, style: const TextStyle(color: AppColors.textMuted))),
            Text(v, style: const TextStyle(fontWeight: FontWeight.w600)),
          ]),
        );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t.leaseAndDeposit, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          if (l == null)
            Text(t.noLease, style: const TextStyle(color: AppColors.textMuted))
          else ...[
            row(t.monthlyRent, inr(l['monthly_rent'])),
            row(t.leaseStart, fmtDate(l['start_date'])),
            row(t.leaseEnd, l['end_date'] == null ? '—' : fmtDate(l['end_date'])),
          ],
          if (dep != null) ...[
            const Divider(height: 20),
            row(t.depositAgreed, inr(dep['amount'])),
            row(t.depositGiven, inr(dep['received'])),
            row(t.depositRefunded, inr(dep['refunded'])),
            row(t.depositHeld, inr(num2(dep['received']) - num2(dep['refunded']))),
          ],
        ]),
      ),
    );
  }
}

/// One series: bill payments per month. Thin bars with rounded tops and gaps, a recessive baseline,
/// the peak as the only scale label, a tooltip per month (hit area = the whole column) and a screen-reader summary.
class _PaymentsChart extends StatelessWidget {
  const _PaymentsChart({required this.months, required this.title});

  final List<(DateTime, num)> months;
  final String title;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    final peak = months.fold<num>(0, (m, e) => e.$2 > m ? e.$2 : m);
    final small = Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textMuted);
    const plot = 150.0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(peak == 0 ? t.noPaymentsYet : '${t.highestMonth}: ${inr(peak)}', style: small),
          const SizedBox(height: 12),
          Semantics(
            label: months.map((e) => '${DateFormat.yMMM().format(e.$1)} ${inr(e.$2)}').join(', '),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (final (m, v) in months)
                Expanded(
                  child: Tooltip(
                    message: '${DateFormat.yMMM().format(m)} · ${inr(v)}',
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      SizedBox(
                        height: plot,
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Container(
                            height: peak == 0 || v <= 0 ? 0 : (v / peak * plot).clamp(3.0, plot).toDouble(),
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: const BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.vertical(top: Radius.circular(4)),
                            ),
                          ),
                        ),
                      ),
                      Container(height: 1, color: AppColors.border),
                      const SizedBox(height: 4),
                      Text(DateFormat.MMM().format(m), style: small?.copyWith(fontSize: 10), maxLines: 1, overflow: TextOverflow.clip),
                    ]),
                  ),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}
