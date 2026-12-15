import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import '../resident_session.dart';
import 'dash_data.dart';
import 'pay.dart';
import 'profile_screen.dart';
import 'upi_pay.dart';
import 'widgets.dart';

/// P2-RBL-01 resident dashboard (RWHome): greeting + Pay / Raise complaint, four KPI tiles (total due, monthly rent,
/// security deposit, paid this year), rent paid per month, unpaid bills, latest notices, my complaints, my lease.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.session});

  final ResidentSession session;

  Future<DashData> _load() async {
    final occupant = session.occupantId!;
    final kyc = loadKyc(session)..ignore(); // awaited below; if the others fail first, its own error is not a second one
    final r = await Future.wait([
      db
          .from('invoices')
          .select('id, invoice_no, kind, period, total, amount_paid, due_date, grace_days, status, invoice_items(charge_type, description, amount)')
          .eq('occupant_id', occupant)
          .neq('status', 'CANCELLED')
          .order('due_date'),
      db.from('payments').select('id, invoice_id, amount, type, paid_at, receipt_no, reverses_payment_id').eq('occupant_id', occupant),
      db
          .from('leases')
          .select('id, monthly_rent, due_day, start_date, end_date, deposits(id, amount, received, refunded, status)')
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
      db.from('org_settings').select('razorpay_key_id, upi_id').maybeSingle().then((v) => [v]),
    ]);
    final proofs = await loadProofs(occupant);
    final invoices = r[0].cast<Rec>();
    final (occ, docs) = await kyc;
    return DashData(
      invoices.where((b) => const ['UNPAID', 'PARTIAL', 'OVERDUE'].contains(b['status'])).toList(),
      invoices,
      r[1].cast<Rec>(),
      r[2].isEmpty ? null : r[2].first,
      r[3].cast<Rec>(),
      r[4].cast<Rec>(),
      occ['kyc_status'] as String? ?? 'NOT_SUBMITTED',
      kycReason: occ['kyc_reject_reason'] as String?,
      online: razorpayOn(r[5].first) || r[5].first?['upi_id'] != null,
      proofs: proofs,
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
    return ValueListenableBuilder<int>(
      valueListenable: session.moneyTick,
      builder: (context, tick, _) => _dashboard(context, t, first, flat, tick),
    );
  }

  Widget _dashboard(BuildContext context, AppLocalizations t, String first, String flat, int tick) {
    return Loaded(
      key: ValueKey('${session.flatId}:$tick'),
      cacheKey: 'dashboard:${session.flatId}',
      page: (session, _greeting(t, first)),
      load: _load,
      builder: (context, d, reload) {
        void pay() => context.go('/pay');

        Future<void> payDeposit() async {
          if (await payFlow(context, session, depositLeaseId: d.lease!['id'] as String, balance: d.depositDue, title: t.securityDeposit)) {
            reload();
          }
        }

        return ResidentShell(
          session: session,
          title: _greeting(t, first),
          subtitle: isPhone(context) ? flat : '$flat · ${DateFormat('EEEE, dd MMM yyyy').format(DateTime.now())}',
          wide: true,
          // on phones Pay is in the cards and Raise complaint in its tab
          actions: isPhone(context) ? const [] : [
            OutlinedButton.icon(
              onPressed: () => context.go('/complaints/new'),
              icon: const Icon(Icons.add, size: 18),
              label: Text(t.raiseComplaint),
            ),
            if (d.dues.isNotEmpty && d.online) FilledButton(onPressed: pay, child: Text(t.payAmount(inr(d.totalDue)))),
          ],
          child: ListView(padding: panelPaddingOf(context), children: [
              KycBanner(status: d.kycStatus, reason: d.kycReason, onTap: () => context.go('/more/profile')),
              const SizedBox(height: 16),
              _Kpis(d: d, onPay: pay),
              const SizedBox(height: 20),
              _Responsive(
                gap: 20,
                flex: const [3, 2],
                children: [_RentChart(d: d), _UnpaidBills(d: d, onPayAll: pay, onPayDeposit: payDeposit)],
              ),
              const SizedBox(height: 20),
              _Responsive(
                gap: 20,
                flex: const [1, 1, 1],
                children: [_Notices(d: d), _Complaints(d: d), _LeaseCard(d: d)],
              ),
              const SizedBox(height: 20),
              _Tracker(session: session, d: d),
            ]),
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
        builder: (context, box) => box.maxWidth >= 900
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

/// ADR-036: the resident's KYC stage. Not done → complete it; submitted → under review; rejected → the owner's reason
/// and Fix now; approved → a small green "KYC verified".
class KycBanner extends StatelessWidget {
  const KycBanner({super.key, required this.status, this.reason, this.onTap});

  final String status;
  final String? reason;

  /// Opens the profile; null on the profile page itself.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    if (status == 'APPROVED') {
      return Align(
        alignment: Alignment.centerLeft,
        child: Chip(
          avatar: const Icon(Icons.verified, color: AppColors.success, size: 18),
          label: Text(t.kycVerified, style: const TextStyle(color: AppColors.success, fontWeight: FontWeight.w600)),
          backgroundColor: AppColors.successSoft,
          side: BorderSide.none,
        ),
      );
    }
    final (Color bg, Color fg, IconData icon, String title, String body) = switch (status) {
      'SUBMITTED' => (AppColors.primarySoft, AppColors.primary, Icons.hourglass_top, t.kycUnderReview, t.kycUnderReviewBody),
      'REJECTED' => (AppColors.dangerSoft, AppColors.danger, Icons.error_outline, t.kycRejected, reason ?? ''),
      _ => (AppColors.warningSoft, AppColors.warning, Icons.verified_user_outlined, t.completeKyc, t.completeProfileBody),
    };
    final phone = isPhone(context);
    final action = onTap == null || status == 'SUBMITTED'
        ? null
        : Text(status == 'REJECTED' ? t.fixNow : t.start, style: TextStyle(color: fg, fontWeight: FontWeight.w600));
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(AppShape.lg),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppShape.lg)),
        leading: Icon(icon, color: fg),
        title: Text(title, style: TextStyle(fontWeight: FontWeight.w600, color: status == 'REJECTED' ? fg : null)),
        subtitle: body.isEmpty && !phone
            ? null
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (body.isNotEmpty) Text(body),
                if (phone && action != null) Padding(padding: const EdgeInsets.only(top: 4), child: action),
              ]),
        trailing: phone ? null : action,
        onTap: onTap,
      ),
    );
  }
}

class _Kpis extends StatelessWidget {
  const _Kpis({required this.d, required this.onPay});

  final DashData d;
  final VoidCallback onPay;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    final lease = d.lease, dep = d.deposit;
    final totals = d.totals;
    final now = DateTime.now();
    final onTime = monthTracker(now.year, d.invoices, d.payments, now).where((m) => m.state == MonthState.paid && !m.late).length;
    // RWHome top card: "₹8,500 overdue · ₹14,850 by 12 Dec"; nothing due → "All paid ✓" + next rent.
    final notOverdue = d.dues.where((b) => !billOverdue(b, now)).toList();
    final dueCaption = [
      if (totals.overdue > 0) t.overdueAmount(inr(totals.overdue)),
      if (totals.pending > 0 && notOverdue.isNotEmpty) t.amountBy(inr(totals.pending), DateFormat('dd MMM').format(graceEnd(notOverdue.first))),
      if (d.dues.isEmpty && d.nextRentDate != null && lease != null) t.nextRent(inr(lease['monthly_rent']), fmtDate(d.nextRentDate)),
      if (d.dues.isNotEmpty && !d.online) t.onlineNotSetUp,
    ].join(' · ');
    return KpiGrid(children: [
      KpiCard(
        label: d.dues.isEmpty ? t.allPaidCheck : t.totalDue,
        value: inr(d.totalDue),
        caption: dueCaption.isEmpty ? t.allPaid : dueCaption,
        hero: true,
        onTap: d.dues.isNotEmpty && d.online ? onPay : () => context.go('/bills'),
      ),
      KpiCard(
        label: t.monthlyRent,
        value: lease == null ? '—' : inr(lease['monthly_rent']),
        caption: d.maintenance > 0 ? t.plusMaintenance(inr(d.maintenance)) : null,
        onTap: () => context.go('/more/lease'),
      ),
      KpiCard(
        label: t.securityDeposit,
        value: inr(dep?['amount'] ?? 0),
        caption: dep == null
            ? t.noDeposit
            : d.depositDue > 0
                ? t.depositToPayCaption(inr(d.depositDue))
                : (lease == null ? null : t.heldSince(fmtDate(lease['start_date']))),
        onTap: () => context.go('/payments'),
      ),
      KpiCard(
        label: t.paidThisYear,
        value: inr(d.paidThisYear),
        positive: d.paidThisYear > 0,
        caption: t.billsPaidOnTime(onTime),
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
    final byPeriod = {for (final i in d.invoices) if (i['period'] != null && i['kind'] != 'ADHOC') i['period'] as String: i};
    final late = {
      for (final y in {now.year - 1, now.year})
        for (final r in monthTracker(y, d.invoices, d.payments, now))
          if (r.late) DateFormat('yyyy-MM').format(r.month),
    };
    final peak = d.invoices.fold<num>(0, (m, i) => num2(i['total']) > m ? num2(i['total']) : m);
    const plot = 170.0;
    Widget legend(Color c, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 6),
          Text(label, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
        ]);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, runSpacing: 6, children: [
          SizedBox(
            width: isPhone(context) ? double.infinity : 300,
            child: Text(t.paymentsLast12, style: Theme.of(context).textTheme.titleMedium),
          ),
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
                final full = i != null && i['status'] == 'PAID' && !late.contains(DateFormat('yyyy-MM').format(m));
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
                          margin: const EdgeInsets.symmetric(horizontal: 2),
                          decoration: BoxDecoration(
                            color: paid <= 0 ? AppColors.border : (full ? AppColors.primary : AppColors.primaryMuted),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(isPhone(context) ? DateFormat('MMMMM').format(m) : DateFormat.MMM().format(m), style: const TextStyle(fontSize: 11, color: AppColors.textMuted), maxLines: 1),
                  ]),
                );
              }()),
          ]),
        ),
      ]),
    );
  }
}

/// RWHome "Unpaid bills": each open bill (and an unpaid deposit) with its balance and status, then one Pay button
/// for everything due. Without the owner's Razorpay: "Online payment isn't set up" instead of the button.
class _UnpaidBills extends StatelessWidget {
  const _UnpaidBills({required this.d, required this.onPayAll, required this.onPayDeposit});

  final DashData d;
  final VoidCallback onPayAll, onPayDeposit;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    Widget item({required String title, required String sub, required num amount, required Widget chip, required VoidCallback onTap}) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Material(
            color: AppColors.surfaceAlt,
            borderRadius: BorderRadius.circular(AppShape.lg),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppShape.lg),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
                      const SizedBox(height: 2),
                      Text(sub, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                    ]),
                  ),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(inr(amount), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    chip,
                  ]),
                ]),
              ),
            ),
          ),
        );

    final nothing = d.dues.isEmpty && d.depositDue <= 0;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        CardHeader(t.unpaidBills, trailing: _Link(t.allBills, () => context.go('/bills'))),
        const SizedBox(height: 14),
        if (nothing)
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
        for (final b in d.dues)
          item(
            title: billTitle(b),
            sub: b['status'] == 'OVERDUE' ? t.balanceDueOn(DateFormat('dd MMM').format(DateTime.parse(b['due_date'] as String)))
                : t.graceTill(DateFormat('dd MMM').format(graceEnd(b))),
            amount: num2(b['total']) - num2(b['amount_paid']),
            chip: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              StatusChip(t.invoiceStatus(b['status'] as String), invoiceTone(b['status'] as String)),
              if (d.online) ...[
                const SizedBox(height: 6),
                ProofGate(proof: d.proofs[b['id']], child: _PayNow(() => context.go('/pay?invoice=${b['id']}'))),
              ],
            ]),
            onTap: () => context.go('/bills/${b['id']}'),
          ),
        if (d.depositDue > 0)
          item(
            title: t.securityDeposit,
            sub: t.depositLine(inr(d.deposit!['received']), inr(d.deposit!['amount']), inr(d.deposit!['refunded'])),
            amount: d.depositDue,
            chip: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              StatusChip(t.invoiceStatus(num2(d.deposit!['received']) > 0 ? 'PARTIAL' : 'UNPAID'), ChipTone.warning),
              if (d.online) ...[
                const SizedBox(height: 6),
                ProofGate(proof: d.proofs[d.deposit!['id']], child: _PayNow(onPayDeposit)),
              ],
            ]),
            onTap: !d.online
                ? () => toast(context, t.onlineNotSetUp)
                : proofWaiting(d.proofs[d.deposit!['id']])
                    ? () {}
                    : onPayDeposit,
          ),
        if (!nothing && !d.online)
          Text(t.onlineNotSetUp, style: const TextStyle(color: AppColors.textMuted))
        else if (d.dues.isNotEmpty)
          FilledButton(onPressed: onPayAll, child: Text(t.payAmount(inr(d.totalDue)))),
      ]),
    );
  }
}

/// Month-by-month record for a chosen year: Month · Billed · Paid · Balance · Due date · Paid on · Status · Receipt.
class _Tracker extends StatefulWidget {
  const _Tracker({required this.session, required this.d});

  final ResidentSession session;
  final DashData d;

  @override
  State<_Tracker> createState() => _TrackerState();
}

class _TrackerState extends State<_Tracker> {
  int _year = DateTime.now().year;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    final start = DateTime.tryParse(widget.d.lease?['start_date'] as String? ?? '')?.year ?? _year;
    final first = [start, ...widget.d.invoices.map((i) => billMonth(i).year)].reduce((a, b) => a < b ? a : b);
    final years = [for (var y = DateTime.now().year; y >= first; y--) y];
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        CardHeader(t.monthlyRecord,
            trailing: DropdownButton<int>(
              value: _year,
              underline: const SizedBox(),
              items: [for (final y in years) DropdownMenuItem(value: y, child: Text('$y'))],
              onChanged: (y) => setState(() => _year = y ?? _year),
            )),
        const SizedBox(height: 12),
        MonthTrackerTable(
          rows: monthTracker(_year, widget.d.invoices, widget.d.payments, DateTime.now()),
          labels: trackerLabels(t),
          onReceipt: (p) => openPdf(context, widget.session.api, '/resident/payments/${p['id']}/receipt', p['receipt_no'] as String),
        ),
      ]),
    );
  }
}

TrackerLabels trackerLabels(AppLocalizations t) => TrackerLabels(
      month: t.monthColumn,
      billed: t.billed,
      paid: t.paid,
      balance: t.balance,
      dueDate: t.dueDateColumn,
      paidOn: t.paidOnColumn,
      status: t.statusColumn,
      receipt: t.receiptColumn,
      late: t.lateTag,
      state: (s) => switch (s) {
        MonthState.paid => t.paid,
        MonthState.partPaid => t.stPartPaid,
        MonthState.notPaid => t.stNotPaid,
        MonthState.overdue => t.tabOverdue,
        MonthState.upcoming => t.stUpcoming,
        MonthState.noBill => t.stNoBill,
      },
    );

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
        child: Padding(
          padding: isPhone(context) ? const EdgeInsets.symmetric(horizontal: 4, vertical: 14) : EdgeInsets.zero,
          child: Text(label, style: const TextStyle(color: AppColors.link, fontSize: 13, fontWeight: FontWeight.w500)),
        ),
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

/// Compact Pay now on a dashboard row (ADR-037: hidden by [ProofGate] while the owner checks a screenshot).
class _PayNow extends StatelessWidget {
  const _PayNow(this.onPressed);

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
        style: isPhone(context) ? null : FilledButton.styleFrom(visualDensity: VisualDensity.compact),
        onPressed: onPressed,
        child: Text(l10n(context).payNow),
      );
}
