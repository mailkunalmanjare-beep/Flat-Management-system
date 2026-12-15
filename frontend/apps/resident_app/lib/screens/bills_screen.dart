import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../resident_session.dart';
import 'package:ui_kit/web_io.dart';
import 'upi_pay.dart';
import 'widgets.dart';

/// P2-RBL-02 Bills (RWBills): All / Unpaid / Paid tabs, a table of bills and, from 1100 px, the selected bill's
/// detail beside it (below that, tapping a bill opens its own page).
class BillsScreen extends StatefulWidget {
  const BillsScreen({super.key, required this.session});

  final ResidentSession session;

  @override
  State<BillsScreen> createState() => _BillsScreenState();
}

class _BillsScreenState extends State<BillsScreen> {
  int _tab = 0;
  String? _selected;

  ResidentSession get session => widget.session;

  // a new bill, charge or payment (Realtime notification) reloads the list
  void _changed() => setState(() {});

  @override
  void initState() {
    super.initState();
    session.moneyTick.addListener(_changed);
  }

  @override
  void dispose() {
    session.moneyTick.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    return Loaded(
      key: ValueKey('${session.flatId}:${session.moneyTick.value}'),
      cacheKey: 'bills:${session.flatId}',
      page: (session, t.navBills),
      load: () async => (
        (await db
                .from('invoices')
                .select('id, invoice_no, kind, period, total, amount_paid, due_date, status, invoice_items(description)')
                .eq('occupant_id', session.occupantId!)
                .neq('status', 'CANCELLED')
                .order('due_date', ascending: false))
            .cast<Rec>(),
        await loadProofs(session.occupantId!),
      ),
      builder: (context, data, reload) {
        final (all, proofs) = data;
        bool open(Rec b) => b['status'] != 'PAID';
        final dues = all.where(open).toList();
        final due = dues.fold<num>(0, (s, b) => s + num2(b['total']) - num2(b['amount_paid']));
        final bills = switch (_tab) {
          1 => dues.where((b) => b['status'] != 'OVERDUE').toList(),
          2 => dues.where((b) => b['status'] == 'OVERDUE').toList(),
          3 => all.where((b) => !open(b)).toList(),
          _ => all,
        };
        final selected = bills.where((b) => b['id'] == _selected).firstOrNull ?? dues.lastOrNull ?? bills.firstOrNull;
        return ResidentShell(
          session: session,
          title: t.navBills,
          subtitle: dues.isEmpty ? t.allPaidCheck : t.dueAcross(inr(due), dues.length),
          wide: true,
          actions: [
            PillTabs(labels: [t.tabAll, t.tabUnpaid, t.tabOverdue, t.tabPaid], selected: _tab, onSelect: (i) => setState(() => _tab = i)),
            // no Payments entry in the bottom tabs
            if (isPhone(context))
              OutlinedButton.icon(
                icon: const Icon(Icons.receipt_long_outlined, size: 18),
                label: Text(t.navPayments),
                onPressed: () => context.push('/payments'),
              ),
          ],
          child: LayoutBuilder(builder: (context, box) {
            final side = box.maxWidth >= 1100;
            final table = bills.isEmpty
                ? EmptyState(icon: Icons.receipt_long_outlined, message: t.noBills)
                : TableCard(
                    columns: [t.billColumn, t.monthColumn, t.dueColumn, t.amountLabel, t.balance, t.statusColumn, ''],
                    numeric: const {3, 4},
                    flex: const [3, 3, 2, 3, 3, 3, 3],
                    minWidth: 760,
                    phoneTitle: 1,
                    phoneTrailing: 5,
                    onTap: (i) => side ? setState(() => _selected = bills[i]['id'] as String) : context.push('/bills/${bills[i]['id']}'),
                    rows: [
                      for (final b in bills)
                        [
                          Text(b['invoice_no'] as String, style: TextStyle(fontWeight: b == selected && side ? FontWeight.w600 : null)),
                          Text(billTitle(b)),
                          Text(fmtDate(b['due_date'])),
                          Text(inr(b['total'], detail: true)),
                          Text(inr(num2(b['total']) - num2(b['amount_paid']), detail: true), style: const TextStyle(fontWeight: FontWeight.w600)),
                          Align(alignment: Alignment.centerLeft, child: StatusChip(t.invoiceStatus(b['status'] as String), invoiceTone(b['status'] as String))),
                          open(b)
                              ? Align(
                                  alignment: Alignment.centerRight,
                                  child: ProofGate(
                                    proof: proofs[b['id']],
                                    child: FilledButton(
                                      style: isPhone(context) ? null : FilledButton.styleFrom(visualDensity: VisualDensity.compact),
                                      onPressed: () => context.go('/pay?invoice=${b['id']}'),
                                      child: Text(t.payNow),
                                    ),
                                  ),
                                )
                              : const SizedBox(),
                        ],
                    ],
                  );
            if (!side || selected == null) return ListView(padding: panelPaddingOf(context), children: [table]);
            return Padding(
              padding: panelPaddingOf(context),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 3, child: SingleChildScrollView(child: table)),
                const SizedBox(width: 20),
                Expanded(
                  flex: 2,
                  child: SingleChildScrollView(
                    child: BillDetail(
                      key: ValueKey(selected['id']),
                      session: session,
                      invoiceId: selected['id'] as String,
                      onPaid: reload,
                    ),
                  ),
                ),
              ]),
            );
          }),
        );
      },
    );
  }
}

/// One bill (right panel of Bills and the /bills/:id page): Total / Paid / Balance tiles, line items, total,
/// the latest payment, PDF and Pay.
class BillDetail extends StatelessWidget {
  const BillDetail({super.key, required this.session, required this.invoiceId, this.onPaid});

  final ResidentSession session;
  final String invoiceId;
  final VoidCallback? onPaid;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    return Loaded(
      cacheKey: 'bill:$invoiceId',
      load: () async => (
        await db
            .from('invoices')
            .select('*, invoice_items(description, charge_type, qty, rate, amount), payments(id, amount, mode, paid_at, receipt_no, type)')
            .eq('id', invoiceId)
            .single(),
        (await db
                .from('payment_proofs')
                .select('amount, status, reject_reason')
                .eq('invoice_id', invoiceId)
                .order('created_at', ascending: false)
                .limit(1))
            .cast<Rec>()
            .firstOrNull,
      ),
      builder: (context, data, reload) {
        final (inv, proof) = data;
        final balance = num2(inv['total']) - num2(inv['amount_paid']);
        final payable = balance > 0 && inv['status'] != 'CANCELLED';
        final payments = (inv['payments'] as List).cast<Rec>()..sort((a, b) => (b['paid_at'] as String).compareTo(a['paid_at'] as String));
        final last = payments.where((p) => num2(p['amount']) > 0).firstOrNull;
        Widget tile(String label, Object? v, Color fg, Color bg) => Expanded(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppShape.md)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(label, style: TextStyle(fontSize: 12, color: fg)),
                  const SizedBox(height: 2),
                  FittedBox(child: Text(inr(v, detail: true), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: fg))),
                ]),
              ),
            );
        Widget line(String label, Object? v, {bool bold = false}) => Container(
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border))),
              child: Row(children: [
                Expanded(child: Text(label, style: TextStyle(fontSize: 15, fontWeight: bold ? FontWeight.w600 : null))),
                Text(inr(v, detail: true), style: TextStyle(fontSize: 15, fontWeight: bold ? FontWeight.w600 : FontWeight.w500)),
              ]),
            );
        return AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(billTitle(inv), style: Theme.of(context).textTheme.titleMedium),
                  Text('${inv['invoice_no']} · ${t.dueOn(fmtDate(inv['due_date']))}', style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                ]),
              ),
              StatusChip(t.invoiceStatus(inv['status'] as String), invoiceTone(inv['status'] as String)),
            ]),
            const SizedBox(height: 16),
            Row(children: [
              tile(t.total, inv['total'], AppColors.text, AppColors.surfaceAlt),
              const SizedBox(width: 8),
              tile(t.paid, inv['amount_paid'], AppColors.success, AppColors.successSoft),
              const SizedBox(width: 8),
              tile(t.balance, balance, AppColors.danger, AppColors.dangerSoft),
            ]),
            const SizedBox(height: 8),
            for (final i in (inv['invoice_items'] as List).cast<Rec>()) line(i['description'] as String, i['amount']),
            if (num2(inv['discount']) > 0) line(t.discount, -num2(inv['discount'])),
            line(t.total, inv['total'], bold: true),
            if (last != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: AppColors.surfaceAlt, borderRadius: BorderRadius.circular(AppShape.md)),
                child: Text(
                  t.paidByOn(inr(last['amount']), last['mode'] as String, fmtDate(last['paid_at'])) +
                      (last['receipt_no'] == null ? '' : ' · ${last['receipt_no']}'),
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                flex: 2,
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.download_outlined, size: 18),
                  label: Text(t.pdf),
                  onPressed: () => openPdf(context, session.api, '/resident/invoices/$invoiceId/pdf', inv['invoice_no'] as String),
                ),
              ),
              if (payable) ...[
                const SizedBox(width: 10),
                Expanded(
                  flex: 3,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: ProofGate(
                      proof: proof,
                      child: FilledButton(
                        onPressed: () => context.go('/pay?invoice=$invoiceId'),
                        child: Text(t.payAmount(inr(balance, detail: true))),
                      ),
                    ),
                  ),
                ),
              ],
            ]),
          ]),
        );
      },
    );
  }
}

/// /bills/:id on phones and small windows.
class BillScreen extends StatelessWidget {
  const BillScreen({super.key, required this.session, required this.invoiceId});

  final ResidentSession session;
  final String invoiceId;

  @override
  Widget build(BuildContext context) => ResidentShell(
        session: session,
        title: l10n(context).navBills,
        child: ListView(padding: panelPaddingOf(context), children: [BillDetail(session: session, invoiceId: invoiceId)]),
      );
}

/// P2-RBL-06 Payments & deposit (RWPayments): receipts table with PDFs, the security deposit, this year's totals.
class PaymentsScreen extends StatelessWidget {
  const PaymentsScreen({super.key, required this.session});

  final ResidentSession session;

  Future<(List<Rec>, Rec?, List<Rec>)> _load() async {
    final r = await Future.wait([
      db
          .from('payments')
          .select('id, invoice_id, type, amount, mode, paid_at, receipt_no, reverses_payment_id, invoices(invoice_no, period)')
          .eq('occupant_id', session.occupantId!)
          .order('paid_at', ascending: false),
      db.from('leases').select('start_date, deposits(amount, received, refunded, status)').eq('occupant_id', session.occupantId!).eq('status', 'ACTIVE'),
      db.from('invoices').select('total, amount_paid, period, status').eq('occupant_id', session.occupantId!).neq('status', 'CANCELLED'),
    ]);
    return (r[0].cast<Rec>(), r[1].isEmpty ? null : r[1].first, r[2].cast<Rec>());
  }

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    return Loaded(
      key: ValueKey(session.flatId),
      cacheKey: 'payments:${session.flatId}',
      page: (session, t.paymentsTitle),
      load: _load,
      builder: (context, data, reload) {
        final (payments, lease, invoices) = data;
        final year = DateTime.now().year;
        final receipts = payments; // every payment and deposit; the PDF only when a receipt was issued
        // bill payments not reversed; deposits and refunds are not "paid this year"
        final thisYear = livePayments(payments).where((p) => DateTime.parse(p['paid_at'] as String).toLocal().year == year);
        final paidYear = thisYear.fold<num>(0, (s, p) => s + num2(p['amount']));
        final billed = invoices.where((i) => (i['period'] as String? ?? '').startsWith('$year')).fold<num>(0, (s, i) => s + num2(i['total']));
        final due = invoices.where((i) => i['status'] != 'PAID').fold<num>(0, (s, i) => s + num2(i['total']) - num2(i['amount_paid']));
        final dep = lease?['deposits'];
        final deposit = dep is List ? (dep.isEmpty ? null : dep.first as Rec) : dep as Rec?;

        final table = receipts.isEmpty
            ? EmptyState(icon: Icons.payments_outlined, message: t.noPayments)
            : TableCard(
                columns: [t.receiptLabel, t.dateColumn, t.forColumn, t.methodLabel, t.amountLabel, ''],
                numeric: const {4},
                flex: const [4, 3, 3, 2, 3, 3],
                minWidth: 640,
                phoneTitle: 2,
                phoneTrailing: 4,
                onTap: (r) => context.go('/payments/${receipts[r]['id']}'),
                rows: [
                  for (final p in receipts)
                    [
                      Text(p['receipt_no'] as String? ?? t.pendingReceipt,
                          style: TextStyle(color: p['receipt_no'] == null ? AppColors.textMuted : AppColors.link, fontWeight: FontWeight.w500)),
                      Text(fmtDate(p['paid_at'])),
                      Text(switch (p['type']) {
                        'DEPOSIT' => t.deposit,
                        'REFUND' => t.depositRefunded,
                        'REVERSAL' => t.reversal,
                        _ => (p['invoices'] as Rec?)?['period'] == null ? '—' : fmtPeriod((p['invoices'] as Rec)['period'] as String),
                      }),
                      Text(p['mode'] as String? ?? '—'),
                      Text(inr(p['amount'], detail: true), style: const TextStyle(fontWeight: FontWeight.w600)),
                      if (p['receipt_no'] == null)
                        const SizedBox()
                      else
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          style: TextButton.styleFrom(backgroundColor: AppColors.surfaceAlt),
                          icon: const Icon(Icons.download_outlined, size: 16),
                          label: Text(t.pdf),
                          onPressed: () => openPdf(context, session.api, '/resident/payments/${p['id']}/receipt', p['receipt_no'] as String),
                        ),
                      ),
                    ],
                ],
              );

        final depositCard = AppCard(
          dark: true,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(t.securityDeposit, style: Theme.of(context).textTheme.titleMedium?.copyWith(color: Colors.white))),
              if (deposit != null) StatusChip(t.held, ChipTone.success),
            ]),
            const SizedBox(height: 10),
            Text(inr(deposit == null ? 0 : num2(deposit['received']) - num2(deposit['refunded']), detail: true),
                style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w600, color: Colors.white)),
            const SizedBox(height: 8),
            Text(
              deposit == null ? t.noDeposit : t.depositNote(fmtDate(lease?['start_date'])),
              style: const TextStyle(color: AppColors.navyMuted, fontSize: 13),
            ),
          ]),
        );
        Widget row(String k, num v, {Color? color, bool bold = false}) => Container(
              padding: const EdgeInsets.symmetric(vertical: 16),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border))),
              child: Row(children: [
                Expanded(child: Text(k, style: TextStyle(fontSize: bold ? 15 : 12, fontWeight: bold ? FontWeight.w600 : null, color: bold ? null : AppColors.textMuted))),
                Text(inr(v, detail: true), style: TextStyle(fontSize: 15, fontWeight: bold ? FontWeight.w600 : null, color: color)),
              ]),
            );
        final yearCard = AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t.thisYear, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            row(t.billed, billed),
            row(t.paid, paidYear, color: AppColors.success),
            row(t.stillDue, due, color: due > 0 ? AppColors.danger : null, bold: true),
            if (due > 0) ...[
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => context.go('/pay'),
                child: Text(t.payAmount(inr(due))),
              ),
            ],
          ]),
        );

        return ResidentShell(
          session: session,
          title: t.paymentsTitle,
          subtitle: t.paidThisYearReceipts(inr(paidYear), thisYear.length),
          wide: true,
          actions: [
            if (receipts.any((p) => p['receipt_no'] != null))
              OutlinedButton.icon(
                icon: const Icon(Icons.download_outlined, size: 18),
                label: Text(t.downloadAllReceipts),
                onPressed: () => runWrite(
                  context,
                  () async => saveBytes('receipts.zip', await session.api.getBytes('/resident/flats/${session.flatId}/receipts.zip'), 'application/zip'),
                ),
              ),
          ],
          child: LayoutBuilder(
            builder: (context, box) => box.maxWidth >= 1100
                ? Padding(
                    padding: panelPaddingOf(context),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(flex: 5, child: SingleChildScrollView(child: table)),
                      const SizedBox(width: 20),
                      Expanded(flex: 3, child: SingleChildScrollView(child: Column(children: [depositCard, const SizedBox(height: 16), yearCard]))),
                    ]),
                  )
                : ListView(padding: panelPaddingOf(context), children: [depositCard, const SizedBox(height: 16), yearCard, const SizedBox(height: 20), table]),
          ),
        );
      },
    );
  }
}
