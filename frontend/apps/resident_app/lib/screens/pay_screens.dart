import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:ui_kit/ui_kit.dart';

import '../resident_session.dart';
import 'home_screen.dart' show graceEnd;
import 'pay.dart';
import 'upi_pay.dart';
import 'widgets.dart';

/// P2-RBL-03..05 Pay page (RWPay): How much? (everything due · one bill's balance · other amount, min ₹500),
/// Pay with (UPI · Card · Net banking, passed to Razorpay as a prefill), and the Summary with one Pay button.
/// The server still sets and checks the amount; only a verified checkout or webhook marks anything paid.
class PayScreen extends StatefulWidget {
  const PayScreen({super.key, required this.session, this.invoiceId});

  final ResidentSession session;

  /// Preselect this bill (from a bill's Pay button).
  final String? invoiceId;

  @override
  State<PayScreen> createState() => _PayScreenState();
}

class _PayScreenState extends State<PayScreen> {
  /// 'all', an invoice id, or 'other'.
  String? _choice;
  String _method = 'upi';
  final _other = TextEditingController();
  bool _busy = false;

  ResidentSession get session => widget.session;

  @override
  void dispose() {
    _other.dispose();
    super.dispose();
  }

  Future<(List<Rec>, Rec?)> _load() async {
    final r = await Future.wait<dynamic>([
      db
          .from('invoices')
          .select('id, invoice_no, kind, period, total, amount_paid, due_date, grace_days, status, invoice_items(description)')
          .eq('occupant_id', session.occupantId!)
          .inFilter('status', const ['UNPAID', 'PARTIAL', 'OVERDUE'])
          .order('due_date'),
      db.from('org_settings').select('upi_id, allow_partial_payments, razorpay_key_id').maybeSingle(),
      loadProofs(session.occupantId!),
    ]);
    final waiting = r[2] as Map<String, Rec>;
    final settings = r[1] as Rec?;
    // ADR-037: with UPI screenshots each bill is paid on its own; one already sent waits for the owner
    final upiMode = !razorpayOn(settings);
    final dues = (r[0] as List).cast<Rec>().where((b) => !upiMode || !proofWaiting(waiting[b['id']])).toList();
    return (dues, settings);
  }

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    return Loaded<(List<Rec>, Rec?)>(
      page: (session, t.payTitle),
      key: ValueKey(session.flatId),
      load: _load,
      builder: (context, data, reload) {
        final (dues, settings) = data;
        num open(Rec b) => num2(b['total']) - num2(b['amount_paid']);
        final total = dues.fold<num>(0, (s, b) => s + open(b));
        final partial = settings?['allow_partial_payments'] == true;
        final online = razorpayOn(settings);
        final upiMode = !online && settings?['upi_id'] != null;
        final choice = _choice ??
            (dues.any((b) => b['id'] == widget.invoiceId)
                ? widget.invoiceId!
                : (dues.length == 1 || (upiMode && dues.isNotEmpty) ? dues.first['id'] as String : 'all'));
        final bill = dues.where((b) => b['id'] == choice).firstOrNull;
        final other = num.tryParse(_other.text.trim());
        final amount = choice == 'all' ? total : (bill != null ? open(bill) : (other ?? 0));
        final otherError = choice != 'other' || _other.text.trim().isEmpty
            ? null
            : (other == null || other <= 0 || other > total)
                ? t.amountTooHigh(inr(total, detail: true))
                : (other < total && other < minPart ? t.minPart(inr(minPart)) : null);
        final canPay = online && amount > 0 && otherError == null && !(choice == 'other' && other == null) && !_busy;
        String short(Rec b) => b['period'] == null ? billTitle(b) : DateFormat('MMM').format(DateTime.parse('${b['period']}-01'));
        final payingFor = choice == 'all'
            ? dues.map((b) => short(b)).join(' + ')
            : bill != null
                ? billTitle(bill)
                : t.otherAmount;
        final methods = [
          ('upi', Icons.play_arrow_rounded, 'UPI', t.payUpiSub),
          ('card', Icons.credit_card, t.payCard, t.payCardSub),
          ('netbanking', Icons.account_balance_outlined, t.payNetbanking, t.payNetbankingSub),
        ];

        Future<void> pay() async {
          setState(() => _busy = true);
          try {
            await payFlow(context, session,
                invoiceId: bill?['id'] as String?, balance: amount, exact: true, method: _method);
          } finally {
            if (mounted) setState(() => _busy = false);
          }
        }

        Widget option(String value, String title, String sub, num? value$) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _Choice(
                selected: choice == value,
                onTap: () => setState(() => _choice = value),
                child: Row(children: [
                  Icon(choice == value ? Icons.radio_button_checked : Icons.radio_button_off,
                      color: choice == value ? AppColors.primary : AppColors.textMuted),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
                      Text(sub, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                    ]),
                  ),
                  if (value$ != null) Text(inr(value$), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                ]),
              ),
            );

        final howMuch = AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t.howMuch, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 14),
            if (dues.isEmpty) Text(t.allPaidCheck, style: const TextStyle(color: AppColors.textMuted)),
            if (dues.length > 1 && !upiMode) option('all', t.everythingDue, dues.map((b) => billTitle(b)).join(' + '), total),
            for (final b in dues)
              option(
                b['id'] as String,
                t.billBalanceOption(billTitle(b)),
                '${t.invoiceStatus(b['status'] as String)} · ${b['invoice_no'] ?? ''}',
                open(b),
              ),
            if (partial && total > minPart && !upiMode) ...[
              option('other', t.otherAmount, t.otherAmountHint(inr(minPart)), null),
              if (choice == 'other')
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: TextField(
                    controller: _other,
                    autofocus: true,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: t.amountToPay, errorText: otherError),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
            ],
          ]),
        );

        final payWith = AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t.payWith, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 14),
            Row(children: [
              for (final (i, (key, icon, title, sub)) in methods.indexed) ...[
                if (i > 0) const SizedBox(width: 12),
                Expanded(
                  child: _Choice(
                    selected: _method == key,
                    onTap: () => setState(() => _method = key),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: _method == key ? AppColors.primary : AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(icon, size: 20, color: _method == key ? Colors.white : AppColors.primary),
                      ),
                      const SizedBox(height: 16),
                      Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text(sub, style: const TextStyle(fontSize: 12, color: AppColors.textMuted), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ]),
                  ),
                ),
              ],
            ]),
          ]),
        );

        Widget line(String k, String v) => Container(
              padding: const EdgeInsets.symmetric(vertical: 18),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border))),
              child: Row(children: [
                Text(k, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                const SizedBox(width: 16),
                Expanded(child: Text(v, textAlign: TextAlign.end, maxLines: 2, overflow: TextOverflow.ellipsis)),
              ]),
            );
        final summary = AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t.summary, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            line(t.flatLabel, session.flatLabel(session.flat)),
            line(t.payingFor, payingFor),
            line(t.methodLabel, upiMode ? 'UPI' : methods.firstWhere((m) => m.$1 == _method).$3),
            line(t.convenienceFee, inr(0, detail: true)),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Row(children: [
                Expanded(child: Text(t.youPay, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
                Text(inr(amount), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w600)),
              ]),
            ),
            if (online)
              FilledButton(onPressed: canPay ? pay : null, child: Text(t.payAmount(inr(amount))))
            else if (settings?['upi_id'] != null)
              FilledButton(
                key: const ValueKey('payByUpi'),
                onPressed: amount > 0 && bill != null
                    ? () async {
                        if (await payFlow(context, session, invoiceId: bill['id'] as String, balance: amount, title: billTitle(bill)) &&
                            context.mounted) {
                          context.go('/bills');
                        }
                      }
                    : null,
                child: Text(t.payByUpiAmount(inr(amount)), textAlign: TextAlign.center),
              )
            else
              Text(t.onlineNotSetUp, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textMuted)),
            if (online) ...[
              const SizedBox(height: 14),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.verified_user_outlined, size: 14, color: AppColors.textMuted),
                const SizedBox(width: 6),
                Text(t.securePayment, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
              ]),
            ],
          ]),
        );

        return ResidentShell(
          session: session,
          title: t.payTitle,
          back: (t.backToBills, () => context.go('/bills')),
          wide: true,
          child: LayoutBuilder(
            builder: (context, box) => box.maxWidth >= 900
                ? SingleChildScrollView(
                    padding: panelPaddingOf(context),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(flex: 5, child: Column(children: [howMuch, if (!upiMode) ...[const SizedBox(height: 16), payWith]])),
                      const SizedBox(width: 16),
                      Expanded(flex: 3, child: summary),
                    ]),
                  )
                : ListView(padding: panelPaddingOf(context), children: [howMuch, if (!upiMode) ...[const SizedBox(height: 16), payWith], const SizedBox(height: 16), summary]),
          ),
        );
      },
    );
  }
}

/// Selectable tile: blue border and tint when chosen.
class _Choice extends StatelessWidget {
  const _Choice({required this.selected, required this.onTap, required this.child});

  final bool selected;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? AppColors.primarySoft : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppShape.lg),
          side: BorderSide(color: selected ? AppColors.primary : AppColors.border, width: selected ? 1.5 : 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppShape.lg),
          onTap: onTap,
          child: Padding(padding: const EdgeInsets.all(16), child: child),
        ),
      );
}

/// P2-RBL-06 Payment receipt (RWReceipt): amount, date and method; who paid, flat, bill and month, method and reference,
/// the bill's balance before and after this payment; what is still due; Download PDF.
class ReceiptScreen extends StatelessWidget {
  const ReceiptScreen({super.key, required this.session, required this.paymentId});

  final ResidentSession session;
  final String paymentId;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    return Loaded<(Rec, List<Rec>)>(
      page: (session, t.paymentReceipt),
      cacheKey: 'receipt:$paymentId',
      load: () async {
        final r = await Future.wait<dynamic>([
          db
              .from('payments')
              .select('id, type, amount, mode, source, reference, gateway_payment_id, paid_at, receipt_no, reverses_payment_id, '
                  'occupants(name), flats(number, blocks(name), properties(name)), '
                  'invoices(invoice_no, kind, period, total, due_date, invoice_items(description), payments(id, type, amount, paid_at, reverses_payment_id))')
              .eq('id', paymentId)
              .single(),
          db
              .from('invoices')
              .select('total, amount_paid, period, due_date, grace_days, status')
              .eq('occupant_id', session.occupantId!)
              .inFilter('status', const ['UNPAID', 'PARTIAL', 'OVERDUE'])
              .order('due_date'),
        ]);
        return (r[0] as Rec, (r[1] as List).cast<Rec>());
      },
      builder: (context, data, reload) {
        final (p, dues) = data;
        final inv = p['invoices'] as Rec?;
        final flat = p['flats'] as Rec?;
        final amount = num2(p['amount']);
        final paidAt = DateTime.parse(p['paid_at'] as String).toLocal();
        final method = switch (p['mode']) {
          'ONLINE' => p['source'] == 'RAZORPAY' ? 'Online · Razorpay' : 'Online',
          final String m => p['source'] == 'RAZORPAY' ? '$m · Razorpay' : m,
          _ => '—',
        };
        // the bill's balance just before and after this payment (later payments not counted)
        num? before;
        if (inv != null) {
          final all = ((inv['payments'] as List?) ?? const []).cast<Rec>();
          final earlier = livePayments(all).where((x) => x['id'] != p['id'] && (x['paid_at'] as String).compareTo(p['paid_at'] as String) < 0);
          before = num2(inv['total']) - earlier.fold<num>(0, (s, x) => s + num2(x['amount']));
        }
        final stillDue = dues.fold<num>(0, (s, b) => s + num2(b['total']) - num2(b['amount_paid']));
        final flatName = flat == null
            ? session.flatLabel(session.flat)
            : '${(flat['blocks'] as Rec?)?['name'] == null ? '' : '${(flat['blocks'] as Rec)['name']}-'}${flat['number']} · ${(flat['properties'] as Rec?)?['name'] ?? ''}';

        final hero = AppCard(
          child: Column(children: [
            const SizedBox(height: 8),
            Container(
              width: 72,
              height: 72,
              decoration: const BoxDecoration(color: AppColors.successSoft, shape: BoxShape.circle),
              child: const Icon(Icons.check, size: 36, color: AppColors.success),
            ),
            const SizedBox(height: 18),
            Text(t.paymentSuccessful, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            FittedBox(fit: BoxFit.scaleDown, child: Text(inr(amount, detail: true), style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w700))),
            const SizedBox(height: 8),
            Text('${DateFormat('dd MMM yyyy · h:mm a').format(paidAt)} · ${p['mode'] ?? ''}',
                style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
            if (stillDue > 0) ...[
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(color: AppColors.primarySoft, borderRadius: BorderRadius.circular(AppShape.md)),
                child: Text(
                  t.stillDueLine(inr(stillDue), DateFormat('dd MMM').format(graceEnd(dues.first))),
                  style: const TextStyle(color: AppColors.primary, fontSize: 13),
                ),
              ),
            ],
            const SizedBox(height: 8),
          ]),
        );

        Widget fact(String k, String v) => Container(
              padding: const EdgeInsets.symmetric(vertical: 16),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border))),
              child: Row(children: [
                Text(k, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                const SizedBox(width: 12),
                Expanded(child: Text(v, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w500))),
              ]),
            );
        final facts = <(String, String)>[
          (t.paidBy, (p['occupants'] as Rec?)?['name'] as String? ?? session.me?.name ?? '—'),
          (t.flatLabel, flatName),
          (t.forBill, inv?['invoice_no'] as String? ?? switch (p['type']) { 'DEPOSIT' => t.deposit, _ => '—' }),
          (t.billMonth, inv == null ? '—' : billTitle(inv)),
          (t.methodLabel, method),
          (t.referenceLabel, (p['reference'] ?? p['gateway_payment_id'] ?? '—') as String),
          if (before != null) (t.balanceBefore, inr(before, detail: true)),
          if (before != null) (t.balanceNow, inr(before - amount < 0 ? 0 : before - amount, detail: true)),
        ];
        final details = AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p['receipt_no'] as String? ?? t.pendingReceipt, style: Theme.of(context).textTheme.titleMedium),
                  FutureBuilder<Rec?>(
                    future: session.owner(),
                    builder: (_, o) => Text((o.data?['organization'] ?? '') as String, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                  ),
                ]),
              ),
              StatusChip(t.paid, ChipTone.success),
            ]),
            const SizedBox(height: 8),
            LayoutBuilder(builder: (context, box) {
              final two = box.maxWidth >= 520;
              if (!two) return Column(children: [for (final (k, v) in facts) fact(k, v)]);
              return Column(children: [
                for (var i = 0; i < facts.length; i += 2)
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: fact(facts[i].$1, facts[i].$2)),
                    const SizedBox(width: 24),
                    Expanded(child: i + 1 < facts.length ? fact(facts[i + 1].$1, facts[i + 1].$2) : const SizedBox()),
                  ]),
              ]);
            }),
          ]),
        );

        return ResidentShell(
          session: session,
          title: t.paymentReceipt,
          back: (t.allPayments, () => context.go('/payments')),
          wide: true,
          actions: [
            if (p['receipt_no'] != null)
              OutlinedButton.icon(
                icon: const Icon(Icons.download_outlined, size: 18),
                label: Text(t.downloadPdf),
                onPressed: () => openPdf(context, session.api, '/resident/payments/${p['id']}/receipt', p['receipt_no'] as String),
              ),
            if (!isPhone(context)) FilledButton(onPressed: () => context.go('/'), child: Text(t.backToDashboard)),
          ],
          child: LayoutBuilder(
            builder: (context, box) => box.maxWidth >= 900
                ? SingleChildScrollView(
                    padding: panelPaddingOf(context),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(flex: 2, child: hero),
                      const SizedBox(width: 16),
                      Expanded(flex: 3, child: details),
                    ]),
                  )
                : ListView(padding: panelPaddingOf(context), children: [hero, const SizedBox(height: 16), details]),
          ),
        );
      },
    );
  }
}
