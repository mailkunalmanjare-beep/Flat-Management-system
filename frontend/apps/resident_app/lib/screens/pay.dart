import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:ui_kit/web_io.dart';

import '../razorpay_checkout_stub.dart' if (dart.library.js_interop) '../razorpay_checkout.dart';
import '../resident_session.dart';
import 'widgets.dart';

/// Part payments below this are refused by the server too (unless they clear the whole balance).
const minPart = 500;

/// P2-RBL-03..05 "Pay now": one bill ([invoiceId]) or all the resident's dues of the flat, oldest bill first.
/// The server sets and checks the amount; only Razorpay's verified result (or its webhook) marks anything paid.
/// Without the owner's Razorpay, the owner's UPI ID is shown instead (the owner records that payment).
/// [depositLeaseId]: pay the unpaid security deposit of that lease instead (full amount, recorded as a DEPOSIT payment).
/// Returns true when money was recorded.
/// [exact]: pay exactly [balance] (the Pay page already chose the amount); [method]: Razorpay prefill (upi, card, netbanking).
/// After a verified payment the app opens the receipt page.
Future<bool> payFlow(BuildContext context, ResidentSession session,
    {String? invoiceId, String? depositLeaseId, required num balance, bool exact = false, String? method}) async {
  final t = l10n(context);
  final settings = await db.from('org_settings').select('upi_id, allow_partial_payments, razorpay_key_id').maybeSingle();
  if (!context.mounted) return false;
  if (settings?['razorpay_key_id'] == null) {
    // no Razorpay on the owner's side: the owner's UPI ID if there is one, else "Online payment isn't set up"
    final upi = settings?['upi_id'] as String?;
    if (upi != null) {
      await _payByUpi(context, upi, balance);
    } else {
      toast(context, t.onlineNotSetUp);
    }
    return false;
  }
  num amount = balance;
  // P2-RBL-04: part payment when the organization allows it (at least ₹500).
  if (!exact && depositLeaseId == null && settings?['allow_partial_payments'] == true && balance > minPart) {
    final c = TextEditingController(text: balance.toStringAsFixed(2));
    num? chosen;
    await formDialog(
      context,
      title: t.payNow,
      saveLabel: t.payNow,
      children: [
        Text(t.partialHint),
        const SizedBox(height: 12),
        field(c, t.amountToPay, type: const TextInputType.numberWithOptions(decimal: true), validator: (v) {
          final n = num.tryParse(v?.trim() ?? '');
          if (n == null || n <= 0 || n > balance) return t.amountTooHigh(inr(balance, detail: true));
          return n < balance && n < minPart ? t.minPart(inr(minPart)) : null;
        }),
      ],
      onSave: () async {
        chosen = num.parse(c.text.trim());
        return true;
      },
    );
    if (chosen == null) return false;
    amount = chosen!;
  }
  if (!context.mounted) return false;
  final path = depositLeaseId != null
      ? '/resident/leases/$depositLeaseId/deposit'
      : invoiceId == null
          ? '/resident/flats/${session.flatId}'
          : '/resident/invoices/$invoiceId';
  try {
    final order = await session.api.post('$path/checkout', depositLeaseId != null ? const <String, dynamic>{} : {'amount': amount});
    final result = await openRazorpayCheckout(
      keyId: order['keyId'] as String,
      orderId: order['orderId'] as String,
      amountPaise: (order['amountPaise'] as num).toInt(),
      name: session.me?.brand ?? t.appName,
      image: session.me?.logoUrl,
      description: order['description'] as String,
      email: session.me?.email,
      phone: session.me?.phone,
      method: method,
    );
    if (result == null) return false;
    // Verify right away so the bill shows PAID within seconds; the webhook covers a closed app (P2-RBL AC).
    final receipt = await session.api.post('$path/verify',
        {'orderId': result.orderId, 'paymentId': result.paymentId, 'signature': result.signature});
    final paid = (receipt['payments'] as List?) ?? const [];
    if (context.mounted) {
      if (paid.isEmpty) {
        await showReceipt(context, session, receipt);
      } else {
        context.go('/payments/${(paid.first as Map)['id']}');
      }
    }
    return true;
  } on ApiFailure catch (e) {
    if (!context.mounted) return false;
    final upi = settings?['upi_id'] as String?;
    if (e.code == 'PAYMENTS_NOT_CONFIGURED' && upi != null) {
      await _payByUpi(context, upi, amount);
    } else {
      toast(context, e.code == 'PAYMENTS_NOT_CONFIGURED' ? t.payOfflineNoUpi : e.message);
    }
    return false;
  }
}

/// Owner without Razorpay: pay their UPI ID from any UPI app. The bill stays unpaid until the owner records it.
Future<void> _payByUpi(BuildContext context, String upi, num amount) {
  final t = l10n(context);
  final link = Uri(scheme: 'upi', host: 'pay', queryParameters: {
    'pa': upi,
    'pn': 'Owner',
    'am': amount.toStringAsFixed(2),
    'cu': 'INR',
    'tn': 'Rent',
  }).toString();
  return showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(t.payByUpi),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(inr(amount, detail: true), style: Theme.of(c).textTheme.headlineSmall),
        const SizedBox(height: 8),
        SelectableText(upi, style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 12),
        Text(t.upiPendingNote, style: const TextStyle(color: AppColors.textMuted)),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: Text(t.close)),
        FilledButton.icon(icon: const Icon(Icons.open_in_new), label: Text(t.openUpiApp), onPressed: () => openUrl(link, sameTab: true)),
      ],
    ),
  );
}

/// After paying: receipt number(s), amount, method, reference, new balance, and the PDF of each receipt.
Future<void> showReceipt(BuildContext context, ResidentSession session, Rec r) {
  final t = l10n(context);
  final payments = (r['payments'] as List).cast<Rec>();
  Widget row(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(k, style: const TextStyle(color: AppColors.textMuted))),
          Flexible(child: Text(v, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w600))),
        ]),
      );
  return showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      icon: const Icon(Icons.check_circle, color: AppColors.success, size: 48),
      title: Text(t.paymentDone),
      content: SizedBox(
        width: 360,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          row(t.receiptLabel, payments.map((p) => p['receiptNo'] ?? '').join(', ')),
          row(t.amountLabel, inr(r['amount'], detail: true)),
          row(t.methodLabel, r['method'] as String),
          row(t.referenceLabel, r['reference'] as String? ?? '—'),
          row(t.newBalance, inr(r['newBalance'], detail: true)),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: Text(t.close)),
        for (final p in payments)
          FilledButton.icon(
            icon: const Icon(Icons.picture_as_pdf_outlined),
            label: Text(payments.length == 1 ? t.downloadReceipt : p['receiptNo'] as String? ?? ''),
            onPressed: () => openPdf(c, session.api, '/resident/payments/${p['id']}/receipt', p['receiptNo'] as String? ?? 'receipt'),
          ),
      ],
    ),
  );
}
