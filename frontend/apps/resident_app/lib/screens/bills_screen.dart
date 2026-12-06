import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../resident_session.dart';
import 'pay.dart';
import 'widgets.dart';

/// P2-RBL-02/06: bills by tab, payment history and deposit status for the selected flat.
class BillsScreen extends StatelessWidget {
  const BillsScreen({super.key, required this.session});

  final ResidentSession session;

  static const _tabs = [
    ['UNPAID', 'PARTIAL'],
    ['OVERDUE'],
    ['PAID'],
  ];

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    return DefaultTabController(
      length: 4,
      child: ResidentShell(
        session: session,
        title: t.navBills,
        tab: 1,
        child: ListenableBuilder(
          listenable: session,
          builder: (context, _) => Column(children: [
            TabBar(isScrollable: true, tabs: [
              Tab(text: t.tabUnpaid),
              Tab(text: t.tabOverdue),
              Tab(text: t.tabPaid),
              Tab(text: t.paymentHistory),
            ]),
            Expanded(
              child: TabBarView(children: [
                for (final statuses in _tabs) _BillList(key: ValueKey('${session.flatId}$statuses'), session: session, statuses: statuses),
                _PaymentHistory(key: ValueKey('pay${session.flatId}'), session: session),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _BillList extends StatelessWidget {
  const _BillList({super.key, required this.session, required this.statuses});

  final ResidentSession session;
  final List<String> statuses;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    return Loaded(
      cacheKey: 'bills:${session.flatId}:$statuses',
      load: () async => (await db
              .from('invoices')
              .select('id, invoice_no, period, kind, total, amount_paid, due_date, status')
              .eq('occupant_id', session.occupantId!)
              .inFilter('status', statuses)
              .order('due_date', ascending: statuses.first != 'PAID'))
          .cast<Rec>(),
      builder: (context, bills, reload) => bills.isEmpty
          ? EmptyState(icon: Icons.receipt_long_outlined, message: t.noBills)
          : ListView(padding: listPadding, children: [
              for (final b in bills)
                Card(
                  child: ListTile(
                    title: Text(b['period'] == null ? b['invoice_no'] as String : fmtPeriod(b['period'] as String)),
                    subtitle: Text('${b['invoice_no']} · ${t.dueOn(fmtDate(b['due_date']))}'),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text(inr(num2(b['total']) - num2(b['amount_paid'])), style: Theme.of(context).textTheme.titleMedium),
                        StatusChip(t.invoiceStatus(b['status'] as String), invoiceTone(b['status'] as String)),
                      ]),
                      if (b['status'] != 'PAID' && b['status'] != 'CANCELLED') ...[
                        const SizedBox(width: 12),
                        FilledButton(
                          onPressed: () async {
                            final balance = num2(b['total']) - num2(b['amount_paid']);
                            if (await payFlow(context, session, invoiceId: b['id'] as String, balance: balance)) reload();
                          },
                          child: Text(t.payNow),
                        ),
                      ],
                    ]),
                    onTap: () => context.push('/bills/${b['id']}'),
                  ),
                ),
            ]),
    );
  }
}

class _PaymentHistory extends StatelessWidget {
  const _PaymentHistory({super.key, required this.session});

  final ResidentSession session;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    return Loaded(
      cacheKey: 'payments:${session.flatId}',
      load: () async {
        final r = await Future.wait([
          db.from('payments').select('id, type, amount, mode, paid_at, receipt_no, invoices(invoice_no)')
              .eq('occupant_id', session.occupantId!).order('paid_at', ascending: false),
          db.from('leases').select('deposits(amount, received, refunded, status)').eq('occupant_id', session.occupantId!).eq('status', 'ACTIVE'),
        ]);
        return (r[0].cast<Rec>(), r[1].cast<Rec>());
      },
      builder: (context, data, reload) {
        final (payments, leases) = data;
        final deposit = leases.isEmpty ? null : leases.first['deposits'];
        final d = deposit is List ? (deposit.isEmpty ? null : deposit.first as Rec) : deposit as Rec?;
        return ListView(padding: listPadding, children: [
          if (d != null)
            Card(
              child: ListTile(
                leading: const Icon(Icons.savings_outlined, color: AppColors.primary),
                title: Text(t.deposit),
                subtitle: Text(t.depositLine(inr(d['received']), inr(d['amount']), inr(d['refunded']))),
              ),
            ),
          if (payments.isEmpty) EmptyState(icon: Icons.payments_outlined, message: t.noPayments),
          for (final p in payments)
            Card(
              child: ListTile(
                leading: Icon(p['type'] == 'REVERSAL' ? Icons.undo : Icons.check_circle_outline,
                    color: p['type'] == 'REVERSAL' ? AppColors.danger : AppColors.success),
                title: Text('${inr(p['amount'], detail: true)} · ${p['mode']}'),
                subtitle: Text('${fmtDateTime(p['paid_at'])}${(p['invoices'] as Rec?) == null ? '' : ' · ${(p['invoices'] as Rec)['invoice_no']}'}'),
                trailing: p['receipt_no'] == null
                    ? null
                    : IconButton(
                        tooltip: t.downloadReceipt,
                        icon: const Icon(Icons.download_outlined),
                        onPressed: () => openPdf(context, session.api, '/resident/payments/${p['id']}/receipt', p['receipt_no'] as String),
                      ),
              ),
            ),
        ]);
      },
    );
  }
}

/// P2-RBL-02..05: bill detail, PDF, pay with Razorpay (partial if allowed), receipt right after.
class BillScreen extends StatelessWidget {
  const BillScreen({super.key, required this.session, required this.invoiceId});

  final ResidentSession session;
  final String invoiceId;

  Future<(Rec, Rec?)> _load() async {
    final r = await Future.wait([
      db.from('invoices').select('*, invoice_items(description, qty, rate, amount), payments(id, amount, mode, paid_at, receipt_no, type)')
          .eq('id', invoiceId).single(),
      db.from('org_settings').select('upi_id, allow_partial_payments').maybeSingle(),
    ]);
    return (r[0]!, r[1]);
  }

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    return ResidentShell(
      session: session,
      title: t.navBills,
      child: Loaded(
        load: _load,
        builder: (context, data, reload) {
          final (inv, _) = data;
          final balance = num2(inv['total']) - num2(inv['amount_paid']);
          final payable = balance > 0 && inv['status'] != 'CANCELLED';
          Widget line(String label, Object? v, {bool bold = false}) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  Expanded(child: Text(label, style: bold ? const TextStyle(fontWeight: FontWeight.w600) : null)),
                  Text(inr(v, detail: true), style: bold ? const TextStyle(fontWeight: FontWeight.w600) : null),
                ]),
              );
          return ListView(padding: listPadding, children: [
            AppCard(
              padding: const EdgeInsets.all(20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(t.billNo(inv['invoice_no'] as String), style: Theme.of(context).textTheme.titleLarge)),
                  StatusChip(t.invoiceStatus(inv['status'] as String), invoiceTone(inv['status'] as String)),
                ]),
                const SizedBox(height: 4),
                Text('${t.issuedOn(fmtDate(inv['issue_date']))} · ${t.dueOn(fmtDate(inv['due_date']))}',
                    style: const TextStyle(color: AppColors.textMuted)),
                const Divider(height: 28),
                for (final i in (inv['invoice_items'] as List).cast<Rec>()) line(i['description'] as String, i['amount']),
                if (num2(inv['discount']) > 0) line(t.discount, -num2(inv['discount'])),
                const Divider(height: 20),
                line(t.total, inv['total'], bold: true),
                line(t.paid, inv['amount_paid']),
                line(t.balance, balance, bold: true),
              ]),
            ),
            const SizedBox(height: 16),
            if (payable)
              FilledButton.icon(
                icon: const Icon(Icons.payments_outlined),
                label: Text(t.payAmount(inr(balance, detail: true))),
                onPressed: () async {
                  if (await payFlow(context, session, invoiceId: invoiceId, balance: balance)) reload();
                },
              ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: Text(t.downloadPdf),
              onPressed: () => openPdf(context, session.api, '/resident/invoices/$invoiceId/pdf', inv['invoice_no'] as String),
            ),
            if ((inv['payments'] as List).isNotEmpty) sectionTitle(context, t.paymentHistory),
            for (final p in (inv['payments'] as List).cast<Rec>())
              Card(
                child: ListTile(
                  title: Text('${inr(p['amount'], detail: true)} · ${p['mode']}'),
                  subtitle: Text(fmtDateTime(p['paid_at'])),
                  trailing: p['receipt_no'] == null
                      ? null
                      : IconButton(
                          tooltip: t.downloadReceipt,
                          icon: const Icon(Icons.download_outlined),
                          onPressed: () => openPdf(context, session.api, '/resident/payments/${p['id']}/receipt', p['receipt_no'] as String),
                        ),
                ),
              ),
          ]);
        },
      ),
    );
  }
}
