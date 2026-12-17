import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import 'common.dart';
import 'occupant_dialogs.dart';

const chargeTypes = ['MAINTENANCE', 'WATER', 'ELECTRICITY', 'PARKING', 'OTHER'];

/// P1-BILL-01 flat charge: FIXED ₹/month, PER_SQFT ₹ × area, PER_UNIT (billed ad hoc).
Future<bool> chargeDialog(BuildContext context, ApiClient api, String flatId, {Rec? charge}) {
  final t = AppLocalizations.of(context);
  final rate = TextEditingController(text: charge?['rate']?.toString());
  final label = TextEditingController(text: charge?['label'] as String?);
  String? type = charge?['charge_type'] as String? ?? 'MAINTENANCE';
  String? calc = charge?['calc'] as String? ?? 'FIXED';
  DateTime? from = charge == null ? DateTime(DateTime.now().year, DateTime.now().month) : DateTime.parse(charge['active_from'] as String);
  DateTime? to = charge?['active_to'] == null ? null : DateTime.parse(charge!['active_to'] as String);
  return showFormDialog(
    context,
    title: charge == null ? t.addCharge : t.editCharge,
    fields: (set) => [
      enumField(context, t.chargeType, type, chargeTypes, (v) => set(() => type = v)),
      enumField(context, t.calculation, calc, const ['FIXED', 'PER_SQFT', 'PER_UNIT'], (v) => set(() => calc = v)),
      textField(rate, calc == 'PER_SQFT' ? t.ratePerSqft : calc == 'PER_UNIT' ? t.ratePerUnit : t.ratePerMonth,
          prefix: '₹ ', keyboard: TextInputType.number, validator: (v) => moneyText(context, v, allowZero: true)),
      textField(label, t.labelOptional),
      dateField(context, t.activeFrom, from, (d) => set(() => from = d)),
      dateField(context, t.activeToOptional, to, (d) => set(() => to = d), required: false, first: from),
    ],
    onSave: () async {
      final body = {
        'flatId': flatId,
        'chargeType': type,
        'calc': calc,
        'rate': amountOf(rate),
        'label': label.text.trim(),
        'activeFrom': isoDate(from!),
        'activeTo': to == null ? null : isoDate(to!),
      };
      charge == null ? await api.post('/charges', body) : await api.put('/charges/${charge['id']}', body);
    },
  );
}

/// P1-BILL-11 "Generate now" for a month (idempotent: already billed flats are skipped).
Future<bool> generateDialog(BuildContext context, ApiClient api, List<Rec> properties) async {
  final t = AppLocalizations.of(context);
  final now = DateTime.now();
  String? property;
  String period = isoMonth(now);
  Rec? result;
  final ok = await showFormDialog(
    context,
    title: t.generateInvoices,
    saveLabel: t.generate,
    fields: (set) => [
      Text(t.generateHelp),
      DropdownButtonFormField<String?>(
        isExpanded: true,
        initialValue: property,
        decoration: InputDecoration(labelText: t.property),
        items: [
          DropdownMenuItem(value: null, child: Text(t.allProperties)),
          for (final p in properties) DropdownMenuItem(value: p['id'] as String, child: Text(p['name'] as String)),
        ],
        onChanged: (v) => set(() => property = v),
      ),
      DropdownButtonFormField<String>(
        isExpanded: true,
        initialValue: period,
        decoration: InputDecoration(labelText: t.month),
        items: [
          for (var i = -1; i < 3; i++)
            DropdownMenuItem(value: isoMonth(DateTime(now.year, now.month - i)), child: Text(fmtPeriod(isoMonth(DateTime(now.year, now.month - i))))),
        ],
        onChanged: (v) => set(() => period = v!),
      ),
    ],
    onSave: () async => result = await api.post('/invoices/generate', {'propertyId': property, 'period': period}),
  );
  if (ok && result != null && context.mounted) {
    final errors = (result!['errors'] as List).cast<String>();
    await showDialog<void>(
      context: context,
      useSafeArea: false,
      builder: (c) => AppDialog(
        title: t.generateDone(result!['created'] as int),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t.alreadyBilled(result!['alreadyBilled'] as int)),
            for (final e in errors) Padding(padding: const EdgeInsets.only(top: 8), child: ErrorBanner(e)),
          ]),
        actions: [FilledButton(onPressed: () => Navigator.pop(c), child: Text(t.close))],
      ),
    );
  }
  return ok;
}

/// P1-BILL-05 ad hoc invoice with free lines (repairs, electricity by units…).
Future<bool> adhocDialog(BuildContext context, ApiClient api, {String? flatId}) async {
  final t = AppLocalizations.of(context);
  final flats = flatId == null ? await allFlats() : const <Rec>[];
  if (!context.mounted) return false;
  String? flat = flatId;
  DateTime? due = DateTime.now().add(const Duration(days: 7));
  final lines = [(type: ValueNotifier<String?>('OTHER'), desc: TextEditingController(), qty: TextEditingController(text: '1'), rate: TextEditingController())];
  return showFormDialog(
    context,
    title: t.adhocInvoice,
    width: 640,
    fields: (set) => [
      if (flatId == null) flatPicker(context, flats, flat, (v) => set(() => flat = v)),
      dateField(context, t.dueDate, due, (d) => set(() => due = d)),
      for (final (i, l) in lines.indexed)
        () {
          const decimal = TextInputType.numberWithOptions(decimal: true);
          final type = enumField(context, t.chargeType, l.type.value, const ['RENT', ...chargeTypes], (v) => l.type.value = v);
          final desc = textField(l.desc, t.description, validator: (v) => requiredText(context, v));
          final qty = textField(l.qty, t.qty, keyboard: decimal, validator: (v) => (double.tryParse(v ?? '') ?? 0) > 0 ? null : t.invalidNumber);
          final rate = textField(l.rate, t.rate, prefix: '₹ ', keyboard: decimal, validator: (v) => moneyText(context, v, allowZero: true));
          final remove = IconButton(
              tooltip: t.remove,
              onPressed: lines.length == 1 ? null : () => set(() => lines.removeAt(i)),
              icon: const Icon(Icons.close));
          return isPhone(context)
              ? Column(spacing: 12, children: [
                  Row(children: [Expanded(child: type), if (lines.length > 1) remove]),
                  desc,
                  Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [Expanded(flex: 2, child: qty), Expanded(flex: 3, child: rate)]),
                  if (i < lines.length - 1) const Divider(),
                ])
              : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(width: 150, child: type),
                  const SizedBox(width: 8),
                  Expanded(child: desc),
                  const SizedBox(width: 8),
                  SizedBox(width: 70, child: qty),
                  const SizedBox(width: 8),
                  SizedBox(width: 110, child: rate),
                  remove,
                ]);
        }(),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => set(() => lines.add((
                type: ValueNotifier<String?>('OTHER'),
                desc: TextEditingController(),
                qty: TextEditingController(text: '1'),
                rate: TextEditingController()
              ))),
          icon: const Icon(Icons.add),
          label: Text(t.addLine),
        ),
      ),
    ],
    onSave: () => api.post('/invoices', {
      'flatId': flat,
      'dueDate': isoDate(due!),
      'items': [
        for (final l in lines) {'chargeType': l.type.value, 'description': l.desc.text.trim(), 'qty': l.qty.text.trim(), 'rate': amountOf(l.rate)},
      ],
    }),
  );
}

/// P1-PAY-01..03 record payment (uiux.md "Record payment"): balance panel, mode, reference, date; amount > balance blocked.
Future<bool> recordPaymentDialog(BuildContext context, ApiClient api, Rec invoice) {
  final t = AppLocalizations.of(context);
  final balance = num2(invoice['total']) - num2(invoice['amount_paid']);
  final amount = TextEditingController(text: balance.toStringAsFixed(2));
  final reference = TextEditingController();
  final note = TextEditingController();
  final key = newIdempotencyKey(); // one per dialog: a double click records once
  String? mode = 'UPI';
  DateTime? paidOn = DateTime.now();
  return showFormDialog(
    context,
    title: t.recordPayment,
    saveLabel: t.savePayment,
    fields: (set) {
      final entered = double.tryParse(amountOf(amount)) ?? 0;
      return [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: AppColors.primarySoft, borderRadius: BorderRadius.circular(AppShape.md)),
          child: Row(children: [
            Expanded(child: Text('${invoice['invoice_no']} · ${t.balance}')),
            Text(inr(balance, detail: true), style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.primary)),
          ]),
        ),
        TextFormField(
          controller: amount,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
              labelText: t.amount, prefixText: '₹ ', helperText: t.newBalance(inr((balance - entered).clamp(0, balance), detail: true))),
          onChanged: (_) => set(() {}),
          validator: (v) {
            final m = moneyText(context, v);
            if (m != null) return m;
            return double.parse(amountOf(amount)) > balance + 0.001 ? t.amountExceedsDue(inr(balance, detail: true)) : null;
          },
        ),
        // four words do not fit beside each other on a phone
        if (isPhone(context))
          enumField(context, t.mode, mode, const ['CASH', 'UPI', 'CHEQUE', 'BANK'], (v) => set(() => mode = v))
        else
        SegmentedButton<String>(
          segments: [for (final m in const ['CASH', 'UPI', 'CHEQUE', 'BANK']) ButtonSegment(value: m, label: Text(t.enumLabel(m)))],
          selected: {mode!},
          onSelectionChanged: (s) => set(() => mode = s.first),
        ),
        textField(reference, mode == 'CHEQUE' ? t.chequeNo : t.reference),
        dateField(context, t.paidOn, paidOn, (d) => set(() => paidOn = d), last: DateTime.now()),
        textField(note, t.noteOptional),
      ];
    },
    onSave: () => api.post(
      '/payments',
      {
        'invoiceId': invoice['id'],
        'amount': amountOf(amount),
        'mode': mode,
        'reference': reference.text,
        'paidOn': isoDate(paidOn!),
        'note': note.text,
      },
      idempotencyKey: key,
    ),
  );
}

/// P1-BILL-10 cancel with a reason (only when nothing is paid).
Future<bool> cancelInvoiceDialog(BuildContext context, ApiClient api, Rec invoice) {
  final t = AppLocalizations.of(context);
  final reason = TextEditingController();
  return showFormDialog(
    context,
    title: t.cancelInvoiceTitle(invoice['invoice_no'] as String),
    saveLabel: t.cancelInvoice,
    danger: true,
    fields: (_) => [textField(reason, t.reason, validator: (v) => (v ?? '').trim().length < 3 ? t.reasonRule : null)],
    onSave: () => api.post('/invoices/${invoice['id']}/cancel', {'reason': reason.text.trim()}),
  );
}

/// P1-PAY-08 reverse a wrong offline payment (a REVERSAL row; nothing is deleted).
Future<bool> reverseDialog(BuildContext context, ApiClient api, Rec payment) {
  final t = AppLocalizations.of(context);
  final reason = TextEditingController();
  return showFormDialog(
    context,
    title: t.reverseTitle(inr(payment['amount'], detail: true)),
    saveLabel: t.reverse,
    danger: true,
    fields: (_) => [
      Text(t.reverseHelp),
      textField(reason, t.reason, validator: (v) => (v ?? '').trim().length < 3 ? t.reasonRule : null),
    ],
    onSave: () => api.post('/payments/${payment['id']}/reverse', {'reason': reason.text.trim()}),
  );
}

/// P1-PAY-04 Razorpay link for the balance; optionally sent by SMS / WhatsApp. Shows the link to copy.
Future<void> paymentLinkDialog(BuildContext context, ApiClient api, Rec invoice) async {
  final t = AppLocalizations.of(context);
  final send = <String>{'SMS'};
  Rec? link;
  final ok = await showFormDialog(
    context,
    title: t.sendPaymentLink,
    saveLabel: t.createLink,
    fields: (set) => [
      Text(t.paymentLinkHelp(inr(num2(invoice['total']) - num2(invoice['amount_paid']), detail: true))),
      for (final ch in const ['SMS', 'WHATSAPP'])
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: send.contains(ch),
          title: Text(t.enumLabel(ch)),
          onChanged: (v) => set(() => v! ? send.add(ch) : send.remove(ch)),
        ),
    ],
    onSave: () async => link = await api.post('/invoices/${invoice['id']}/payment-link', {'sendBy': send.toList()}),
  );
  if (ok && link != null && context.mounted) {
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t.linkCreated),
        content: SelectableText(link!['url'] as String),
        actions: [FilledButton(onPressed: () => Navigator.pop(c), child: Text(t.close))],
      ),
    );
  }
}

/// P1-BILL-01/05 "Add charge" for a flat, one dialog, two kinds:
/// - One-time (repair, electricity…): amount, description, due date → an ADHOC bill now; the tenant can pay it at once.
/// - Monthly (maintenance, parking…): a flat charge on every bill from the chosen month. Months whose rent bill is already
///   made get a separate bill for it at once (server, ADR-040); issued bills are never edited.
/// The tenant gets a notification and their dashboard updates live (invoice → notification trigger → Realtime).
Future<bool> addChargeDialog(BuildContext context, ApiClient api, String flatId) async {
  final t = AppLocalizations.of(context);
  var monthly = false;
  String type = 'OTHER';
  final amount = TextEditingController(), description = TextEditingController();
  final now = DateTime.now();
  DateTime? due = now.add(const Duration(days: 7));
  DateTime from = DateTime(now.year, now.month);
  String period(DateTime m) => '${m.year}-${m.month.toString().padLeft(2, '0')}';
  final months = [for (var k = -1; k <= 6; k++) DateTime(now.year, now.month + k)];
  List<String> billedNow = const [];
  final ok = await showFormDialog(
    context,
    title: t.addCharge,
    width: 560,
    fields: (set) => [
      SegmentedButton<bool>(
        segments: [
          ButtonSegment(value: false, label: Text(t.oneTimeCharge), icon: isPhone(context) ? null : const Icon(Icons.receipt_outlined)),
          ButtonSegment(value: true, label: Text(t.monthlyCharge), icon: isPhone(context) ? null : const Icon(Icons.event_repeat)),
        ],
        selected: {monthly},
        onSelectionChanged: (v) => set(() {
          monthly = v.first;
          if (monthly && type == 'OTHER') type = 'MAINTENANCE';
        }),
      ),
      const SizedBox(height: 12),
      KeyedSubtree(
          key: ValueKey(type), child: enumField(context, t.chargeType, type, chargeTypes, (v) => set(() => type = v ?? type))),
      textField(description, monthly ? t.labelOptional : t.description,
          validator: (v) => monthly ? null : requiredText(context, v)),
      textField(amount, monthly ? t.amountPerMonth : t.amount, prefix: '₹ ', keyboard: TextInputType.number, validator: (v) {
        final n = num.tryParse(v?.trim() ?? '');
        return n == null || n <= 0 ? t.invalidNumber : null;
      }),
      if (monthly)
        DropdownButtonFormField<DateTime>(
          isExpanded: true,
          initialValue: from,
          decoration: InputDecoration(labelText: t.fromMonth),
          items: [for (final m in months) DropdownMenuItem(value: m, child: Text(fmtPeriod(period(m))))],
          onChanged: (m) => set(() => from = m ?? from),
        )
      else
        dateField(context, t.dueDate, due, (d) => set(() => due = d), first: DateTime(now.year, now.month, now.day)),
    ],
    onSave: () async {
      final n = num.parse(amount.text.trim());
      final label = description.text.trim();
      if (!monthly) {
        await api.post('/invoices', {
          'flatId': flatId,
          'dueDate': isoDate(due!),
          'items': [
            {'chargeType': type, 'description': label, 'qty': 1, 'rate': n},
          ],
        });
        return;
      }
      final r = await api.post('/charges', {
        'flatId': flatId,
        'chargeType': type,
        'calc': 'FIXED',
        'rate': n,
        'label': label.isEmpty ? null : label,
        'activeFrom': isoDate(from),
      });
      billedNow = ((r['billedNow'] as List?) ?? const []).cast<String>();
    },
  );
  if (ok && billedNow.isNotEmpty && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.chargeBilledNow(billedNow.map(fmtPeriod).join(', ')))));
  }
  return ok;
}
