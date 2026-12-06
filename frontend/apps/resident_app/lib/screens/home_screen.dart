import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import '../resident_session.dart';
import 'dash_data.dart';
import 'pay.dart';
import 'profile_screen.dart';
import 'widgets.dart';

/// P2-RBL-01 resident dashboard (RWHome): greeting + Pay / Raise complaint, four KPI tiles (total due, monthly rent,
/// security deposit, paid this year), rent paid per month, unpaid bills, latest notices, my complaints, my lease.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.session});

  final ResidentSession session;

  Future<DashData> _load() async {
    final occupant = session.occupantId!;
    final kyc = loadKyc(session);
    final r = await Future.wait([
      db
          .from('invoices')
          .select('id, invoice_no, period, total, amount_paid, due_date, grace_days, status, invoice_items(charge_type, amount)')
          .eq('occupant_id', occupant)
          .neq('status', 'CANCELLED')
          .order('due_date'),
      db.from('payments').select('id, amount, type, paid_at, receipt_no').eq('occupant_id', occupant),
      db
          .from('leases')
          .select('monthly_rent, due_day, start_date, end_date, deposits(amount, received, refunded, status)')
          .eq('occupant_id', occupant)
          .eq('status', 'ACTIVE'),
      db.from('notices').select('id, title, body, published_at, notice_reads(user_id)').order('published_at', ascending: false).limit(3),
      db
          .from('complaints')
          .select('id, title, category, status, created_at')
          .eq('flat_id', session.flatId!)
          .neq('status', 'CLOSED')
          .order('created_at', ascending: false)
          .limit(3),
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

  String _greeting(AppLocalizations t, String name) {
    final h = DateTime.now().hour;
    return h < 12 ? t.goodMorning(name) : (h < 17 ? t.goodAfternoon(name) : t.goodEvening(name));
  }

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    final first = (session.me?.name ?? '').trim().split(' ').first;
    final flat = session.flatLabel(session.flat);
    return Loaded(
      key: ValueKey(session.flatId),
      cacheKey: 'dashboard:${session.flatId}',
      load: _load,
      builder: (context, d, reload) {
        Future<void> pay() async {
          if (await payFlow(context, session, balance: d.totalDue)) reload();
        }

        return ResidentShell(
          session: session,
          title: _greeting(t, first),
          subtitle: '$flat · ${DateFormat('EEEE, dd MMM yyyy').format(DateTime.now())}',
          wide: true,
          actions: [
            OutlinedButton.icon(
              onPressed: () => context.go('/complaints/new'),
              icon: const Icon(Icons.add, size: 18),
              label: Text(t.raiseComplaint),
            ),
            if (d.dues.isNotEmpty) FilledButton(onPressed: pay, child: Text(t.payAmount(inr(d.totalDue)))),
          ],
          child: RefreshIndicator(
            onRefresh: () async => reload(),
            child: ListView(padding: panelPadding, children: [
              if (!d.kycDone) ...[_KycBanner(onTap: () => context.go('/more/profile')), const SizedBox(height: 16)],
              _Kpis(d: d),
              const SizedBox(height: 20),
              _Responsive(
                gap: 20,
                flex: const [3, 2],
                children: [_RentChart(d: d), _UnpaidBills(d: d, onPay: pay)],
              ),
              const SizedBox(height: 20),
              _Responsive(
                gap: 20,
                flex: const [1, 1, 1],
                children: [_Notices(d: d), _Complaints(d: d), _LeaseCard(d: d)],
              ),
            ]),
          ),
        );
      },
    );
  }
}

/// Side by side from 1100 px (equal heights), stacked below.
class _Responsive extends StatelessWidget {
  const _Responsive({required this.children, required this.flex, this.gap = 16});

  final List<Widget> children;
  final List<int> flex;
  final double gap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => box.maxWidth >= 1100
            ? IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (var i = 0; i < children.length; i++) ...[
                    if (i > 0) SizedBox(width: gap),
                    Expanded(flex: flex[i], child: children[i]),
                  ],
                ]),
              )
            : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (var i = 0; i < children.length; i++) ...[if (i > 0) SizedBox(height: gap), children[i]],
              ]),
      );
}

class _KycBanner extends StatelessWidget {
  const _KycBanner({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    return Material(
      color: AppColors.warningSoft,
      borderRadius: BorderRadius.circular(AppShape.lg),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppShape.lg)),
        leading: const Icon(Icons.verified_user_outlined, color: AppColors.warning),
        title: Text(t.completeProfile, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(t.completeProfileBody),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

class _Kpis extends StatelessWidget {
  const _Kpis({required this.d});

  final DashData d;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    final lease = d.lease, dep = d.deposit;
    // P2-RBL-01 hero: overdue (danger) → "₹X overdue since <date>"; due → "due by <date>";
    // nothing due → "All paid ✓" + last receipt + next rent.
    final receipt = d.lastReceipt;
    final dueCaption = d.overdue
        ? t.overdueSince(inr(d.overdueAmount), fmtDate(d.overdueSince))
        : d.dues.isNotEmpty
            ? t.dueBy(fmtDate(d.dues.first['due_date']))
            : [
                if (receipt != null) t.lastReceipt(receipt['receipt_no'] as String),
                if (d.nextRentDate != null && lease != null) t.nextRent(inr(lease['monthly_rent']), fmtDate(d.nextRentDate)),
              ].join(' · ');
    final paidBills = d.invoices.where((i) => i['status'] == 'PAID').length;
    return KpiGrid(children: [
      KpiCard(
        label: d.dues.isEmpty ? t.allPaidCheck : t.totalDue,
        value: inr(d.totalDue),
        caption: dueCaption.isEmpty ? t.allPaid : dueCaption,
        hero: !d.overdue,
        danger: d.overdue,
        onTap: () => context.go('/bills'),
      ),
      KpiCard(
        label: t.monthlyRent,
        value: lease == null ? '—' : inr(lease['monthly_rent']),
        caption: lease == null
            ? null
            : [
                d.dueDay == null ? null : t.rentLine(inr(lease['monthly_rent']), ordinal(d.dueDay!)),
                if (d.maintenance > 0) t.plusMaintenance(inr(d.maintenance)),
              ].nonNulls.join(' · '),
      ),
      KpiCard(
        label: t.securityDeposit,
        value: inr(dep?['received'] ?? 0),
        caption: dep == null ? t.noDeposit : (lease == null ? null : t.heldSince(fmtDate(lease['start_date']))),
      ),
      KpiCard(
        label: t.paidThisYear,
        value: inr(d.paidThisYear),
        caption: t.billsPaid(paidBills),
        onTap: () => context.go('/payments'),
      ),
    ]);
  }
}

/// Last day before a bill turns overdue: due date + its grace days.
DateTime graceEnd(Rec bill) => DateTime.parse(bill['due_date'] as String).add(Duration(days: (bill['grace_days'] as int?) ?? 0));

/// "Rent paid · last 12 months": one pill bar per month for that month's bill — full blue when paid,
/// light blue when part paid or late, a grey stub when nothing was paid. Hover shows the amounts.
class _RentChart extends StatelessWidget {
  const _RentChart({required this.d});

  final DashData d;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    final now = DateTime.now();
    final months = [for (var k = 11; k >= 0; k--) DateTime(now.year, now.month - k)];
    final byPeriod = {for (final i in d.invoices) i['period'] as String: i};
    final peak = d.invoices.fold<num>(0, (m, i) => num2(i['total']) > m ? num2(i['total']) : m);
    const plot = 170.0;
    Widget legend(Color c, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
        ]);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(alignment: WrapAlignment.spaceBetween, spacing: 12, runSpacing: 8, children: [
          Text(t.paymentsLast12, style: Theme.of(context).textTheme.titleMedium),
          Wrap(spacing: 14, children: [legend(AppColors.primary, t.paidOnTime), legend(AppColors.primaryMuted, t.partOrLate)]),
        ]),
        const SizedBox(height: 24),
        Semantics(
          label: months.map((m) {
            final i = byPeriod[DateFormat('yyyy-MM').format(m)];
            return '${DateFormat.yMMM().format(m)} ${i == null ? '—' : inr(i['amount_paid'])}';
          }).join(', '),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final m in months)
              Expanded(child: () {
                final i = byPeriod[DateFormat('yyyy-MM').format(m)];
                final paid = i == null ? 0 : num2(i['amount_paid']);
                final full = i != null && i['status'] == 'PAID';
                final h = peak == 0 || paid <= 0 ? 6.0 : (paid / peak * plot).clamp(12.0, plot).toDouble();
                return Tooltip(
                  message: i == null
                      ? DateFormat.yMMM().format(m)
                      : '${DateFormat.yMMM().format(m)} · ${inr(paid)} / ${inr(i['total'])}',
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    SizedBox(
                      height: plot,
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: Container(
                          width: 28,
                          height: h,
                          decoration: BoxDecoration(
                            color: paid <= 0 ? AppColors.border : (full ? AppColors.primary : AppColors.primaryMuted),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(DateFormat.MMM().format(m), style: const TextStyle(fontSize: 11, color: AppColors.textMuted), maxLines: 1),
                  ]),
                );
              }()),
          ]),
        ),
      ]),
    );
  }
}

class _UnpaidBills extends StatelessWidget {
  const _UnpaidBills({required this.d, required this.onPay});

  final DashData d;
  final VoidCallback onPay;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
       Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        CardHeader(t.unpaidBills, trailing: _Link(t.allBills, () => context.go('/bills'))),
        const SizedBox(height: 14),
        if (d.dues.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Column(children: [
              const Icon(Icons.check_circle, color: AppColors.success, size: 36),
              const SizedBox(height: 8),
              Text(t.allPaidCheck, style: const TextStyle(fontWeight: FontWeight.w600)),
              if (d.lastReceipt != null)
                Text(t.lastReceipt(d.lastReceipt!['receipt_no'] as String), style: const TextStyle(color: AppColors.textMuted, fontSize: 12)),
            ]),
          ),
        for (final b in d.dues.reversed.take(3)) ...[
          Material(
            color: AppColors.surfaceAlt,
            borderRadius: BorderRadius.circular(AppShape.lg),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppShape.lg),
              onTap: () => context.go('/bills/${b['id']}'),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(fmtPeriod(b['period'] as String?), style: const TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(
                        b['status'] == 'OVERDUE' ? t.balanceDueOn(fmtDate(b['due_date'])) : t.graceTill(fmtDate(graceEnd(b))),
                        style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                      ),
                    ]),
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(inr(num2(b['total']) - num2(b['amount_paid'])), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    StatusChip(t.invoiceStatus(b['status'] as String), invoiceTone(b['status'] as String)),
                  ]),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
       ]),
        if (d.dues.isNotEmpty) FilledButton(onPressed: onPay, child: Text(t.payAmount(inr(d.totalDue)))),
      ]),
    );
  }
}

class _Notices extends StatelessWidget {
  const _Notices({required this.d});

  final DashData d;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        CardHeader(t.latestNotices, trailing: _Link(t.seeAll, () => context.go('/notices'))),
        const SizedBox(height: 8),
        if (d.notices.isEmpty) Text(t.noNotices, style: const TextStyle(color: AppColors.textMuted)),
        for (final (i, n) in d.notices.indexed) ...[
          if (i > 0) const Divider(height: 1),
          _Row(
            icon: Icons.campaign_outlined,
            title: n['title'] as String,
            sub: fmtDate(n['published_at']),
            trailing: (n['notice_reads'] as List).isEmpty
                ? Container(width: 8, height: 8, decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle))
                : null,
            onTap: () => context.go('/notices'),
          ),
        ],
      ]),
    );
  }
}

class _Complaints extends StatelessWidget {
  const _Complaints({required this.d});

  final DashData d;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        CardHeader(t.myComplaints, trailing: _Link(t.seeAll, () => context.go('/complaints'))),
        const SizedBox(height: 8),
        if (d.complaints.isEmpty) Text(t.noOpenComplaints, style: const TextStyle(color: AppColors.textMuted)),
        for (final (i, c) in d.complaints.indexed) ...[
          if (i > 0) const Divider(height: 1),
          _Row(
            icon: Icons.build_outlined,
            tone: ChipTone.warning,
            title: c['title'] as String,
            sub: '${t.complaintCategory(c['category'] as String)} · ${fmtDate(c['created_at'])}',
            trailing: StatusChip(t.complaintStatus(c['status'] as String), complaintTone(c['status'] as String)),
            onTap: () => context.go('/complaints/${c['id']}'),
          ),
        ],
      ]),
    );
  }
}

class _LeaseCard extends StatelessWidget {
  const _LeaseCard({required this.d});

  final DashData d;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    final l = d.lease;
    final start = l == null ? null : DateTime.parse(l['start_date'] as String);
    final end = l?['end_date'] == null ? null : DateTime.parse(l!['end_date'] as String);
    final today = DateTime.now();
    final progress = start == null || end == null ? null : (today.difference(start).inDays / end.difference(start).inDays).clamp(0.0, 1.0);
    final left = end?.difference(today).inDays;
    return AppCard(
      dark: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
       Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(t.myLease, style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Colors.white))),
          if (l != null) StatusChip(t.active, ChipTone.success),
        ]),
        const SizedBox(height: 12),
        if (l == null)
          Text(t.noLease, style: const TextStyle(color: AppColors.navyMuted))
        else ...[
          Text('${fmtDate(start)} – ${end == null ? t.noEndDate : fmtDate(end)}', style: const TextStyle(color: AppColors.navyMuted)),
          if (progress != null) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(value: progress, minHeight: 6, color: AppColors.primaryMuted, backgroundColor: Colors.white24),
            ),
            const SizedBox(height: 10),
            Text(t.daysLeft(left! < 0 ? 0 : left), style: const TextStyle(color: AppColors.navyMuted, fontSize: 13)),
          ],
        ],
        const SizedBox(height: 24),
       ]),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.primaryMuted, foregroundColor: AppColors.navy),
          onPressed: () => context.go('/more/lease'),
          child: Text(t.viewLease),
        ),
      ]),
    );
  }
}

class _Link extends StatelessWidget {
  const _Link(this.label, this.onTap);

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Text(label, style: const TextStyle(color: AppColors.link, fontSize: 13, fontWeight: FontWeight.w500)),
      );
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.title, required this.sub, this.trailing, this.onTap, this.tone});

  final IconData icon;
  final String title, sub;
  final Widget? trailing;
  final VoidCallback? onTap;
  final ChipTone? tone;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(children: [
            IconTile(icon, tone: tone),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w500), maxLines: 2, overflow: TextOverflow.ellipsis),
                Text(sub, style: const TextStyle(fontSize: 12, color: AppColors.textMuted), maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
            ),
            if (trailing != null) ...[const SizedBox(width: 8), trailing!],
          ]),
        ),
      );
}
