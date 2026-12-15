import 'package:flutter/material.dart';

import 'format.dart';
import 'kpi.dart';
import 'phone.dart';
import 'theme.dart';
import 'widgets.dart';

/// Month-by-month rent record (P2-RBL tracker), shared by the resident dashboard and the owner's flat page.
/// Works on rows the app already reads: invoices (id, kind, period, due_date, grace_days, total, amount_paid, status)
/// and payments (id, invoice_id, type, paid_at, receipt_no, reverses_payment_id). Cancelled bills are left out.
enum MonthState { paid, partPaid, notPaid, overdue, upcoming, noBill }

class MonthRow {
  MonthRow(this.month, this.billed, this.paid, this.due, this.paidOn, this.state, this.late, this.receipt);

  final DateTime month;
  final num billed, paid;
  final DateTime? due, paidOn;
  final MonthState state;

  /// Paid in full, but after due date + grace.
  final bool late;

  /// Latest receipt (payment row) for the month, if any.
  final Map<String, dynamic>? receipt;

  num get balance => billed - paid;
}

DateTime _day(Object? iso) {
  final d = DateTime.parse(iso as String).toLocal();
  return DateTime(d.year, d.month, d.day);
}

bool _live(Map<String, dynamic> i) => i['status'] != 'CANCELLED';

/// The month a bill belongs to: its period, or (an ad hoc bill without one) its due date.
DateTime billMonth(Map<String, dynamic> i) {
  final p = i['period'] as String?;
  if (p != null && p.length == 7) return DateTime(int.parse(p.substring(0, 4)), int.parse(p.substring(5)));
  final d = _day(i['due_date']);
  return DateTime(d.year, d.month);
}

bool billOverdue(Map<String, dynamic> i, DateTime today) {
  if (i['status'] == 'OVERDUE') return true;
  if (i['status'] == 'PAID' || !_live(i)) return false;
  final graceEnd = _day(i['due_date']).add(Duration(days: (i['grace_days'] as int?) ?? 0));
  return today.isAfter(graceEnd);
}

/// Bill payments that still count: INVOICE rows not reversed later.
List<Map<String, dynamic>> livePayments(List<Map<String, dynamic>> payments) {
  final reversed = {for (final p in payments) if (p['type'] == 'REVERSAL' && p['reverses_payment_id'] != null) p['reverses_payment_id']};
  return payments.where((p) => p['type'] == 'INVOICE' && !reversed.contains(p['id'])).toList();
}

List<MonthRow> monthTracker(int year, List<Map<String, dynamic>> invoices, List<Map<String, dynamic>> payments, DateTime today) {
  final now = DateTime(today.year, today.month, today.day);
  final paid = livePayments(payments);
  return [
    for (var m = 1; m <= 12; m++)
      () {
        final month = DateTime(year, m);
        final bills = invoices.where((i) => _live(i) && billMonth(i) == month).toList();
        if (bills.isEmpty) {
          final future = month.isAfter(DateTime(now.year, now.month));
          return MonthRow(month, 0, 0, null, null, future ? MonthState.upcoming : MonthState.noBill, false, null);
        }
        final billed = bills.fold<num>(0, (s, i) => s + num2(i['total']));
        final got = bills.fold<num>(0, (s, i) => s + num2(i['amount_paid']));
        final ids = {for (final i in bills) i['id']};
        final rows = paid.where((p) => ids.contains(p['invoice_id'])).toList()
          ..sort((a, b) => (a['paid_at'] as String).compareTo(b['paid_at'] as String));
        final due = bills.map((i) => _day(i['due_date'])).reduce((a, b) => a.isBefore(b) ? a : b);
        final graceEnd = bills
            .map((i) => _day(i['due_date']).add(Duration(days: (i['grace_days'] as int?) ?? 0)))
            .reduce((a, b) => a.isAfter(b) ? a : b);
        final paidOn = rows.isEmpty ? null : _day(rows.last['paid_at']);
        final state = got >= billed
            ? MonthState.paid
            : bills.any((i) => billOverdue(i, now))
                ? MonthState.overdue
                : got > 0
                    ? MonthState.partPaid
                    : now.isAfter(due)
                        ? MonthState.notPaid
                        : MonthState.upcoming;
        final late = state == MonthState.paid && paidOn != null && paidOn.isAfter(graceEnd);
        final receipt = rows.lastWhere((p) => p['receipt_no'] != null, orElse: () => <String, dynamic>{});
        return MonthRow(month, billed, got, due, paidOn, state, late, receipt.isEmpty ? null : receipt);
      }(),
  ];
}

/// Totals: what was paid this year (reversals taken off, deposits not counted), and what is open, split so that
/// Pending (not yet overdue) and Overdue never count the same rupee twice.
({num paidThisYear, num pending, num overdue}) moneyTotals(
    int year, List<Map<String, dynamic>> invoices, List<Map<String, dynamic>> payments, DateTime today) {
  final now = DateTime(today.year, today.month, today.day);
  final paidThisYear = livePayments(payments)
      .where((p) => DateTime.parse(p['paid_at'] as String).toLocal().year == year)
      .fold<num>(0, (s, p) => s + num2(p['amount']));
  num pending = 0, overdue = 0;
  for (final i in invoices.where((i) => _live(i) && i['status'] != 'PAID')) {
    final open = num2(i['total']) - num2(i['amount_paid']);
    if (open <= 0) continue;
    if (billOverdue(i, now)) {
      overdue += open;
    } else {
      pending += open;
    }
  }
  return (paidThisYear: paidThisYear, pending: pending, overdue: overdue);
}

ChipTone monthTone(MonthState s) => switch (s) {
      MonthState.paid => ChipTone.success,
      MonthState.partPaid => ChipTone.warning,
      MonthState.overdue => ChipTone.danger,
      MonthState.notPaid => ChipTone.warning,
      MonthState.upcoming => ChipTone.primary,
      MonthState.noBill => ChipTone.neutral,
    };

/// Column titles and status words (each app passes its own translations).
class TrackerLabels {
  const TrackerLabels({
    required this.month,
    required this.billed,
    required this.paid,
    required this.balance,
    required this.dueDate,
    required this.paidOn,
    required this.status,
    required this.receipt,
    required this.state,
    required this.late,
  });

  final String month, billed, paid, balance, dueDate, paidOn, status, receipt, late;
  final String Function(MonthState) state;
}

/// Month · Billed · Paid · Balance · Due date · Paid on · Status · Receipt.
class MonthTrackerTable extends StatelessWidget {
  const MonthTrackerTable({super.key, required this.rows, required this.labels, this.onReceipt});

  final List<MonthRow> rows;
  final TrackerLabels labels;
  final void Function(Map<String, dynamic> payment)? onReceipt;

  @override
  Widget build(BuildContext context) {
    String money(num v, bool show) => show ? inr(v, detail: true) : '—';
    // twelve cards would be a long page: on phones only the months that have a bill
    final rows = isPhone(context) ? this.rows.where((r) => r.billed > 0).toList() : this.rows;
    if (rows.isEmpty) return Text(labels.state(MonthState.noBill), style: const TextStyle(color: AppColors.textMuted));
    return TableCard(
      phoneTrailing: 6,
      minWidth: 860,
      numeric: const {1, 2, 3},
      flex: const [2, 2, 2, 2, 2, 2, 3, 2],
      columns: [labels.month, labels.billed, labels.paid, labels.balance, labels.dueDate, labels.paidOn, labels.status, labels.receipt],
      dimmed: (r) => rows[r].state == MonthState.noBill,
      rows: [
        for (final r in rows)
          [
            Text(fmtPeriod('${r.month.year}-${r.month.month.toString().padLeft(2, '0')}')),
            Text(money(r.billed, r.billed > 0)),
            Text(money(r.paid, r.billed > 0)),
            Text(money(r.balance, r.billed > 0),
                style: TextStyle(color: r.state == MonthState.overdue ? AppColors.danger : null, fontWeight: r.balance > 0 ? FontWeight.w600 : null)),
            Text(r.due == null ? '—' : fmtDate(isoDate(r.due!))),
            Text(r.paidOn == null ? '—' : fmtDate(isoDate(r.paidOn!))),
            Wrap(spacing: 4, runSpacing: 4, children: [
              StatusChip(labels.state(r.state), monthTone(r.state)),
              if (r.late) StatusChip(labels.late, ChipTone.warning),
            ]),
            r.receipt == null || onReceipt == null
                ? const Text('—')
                : TextButton(onPressed: () => onReceipt!(r.receipt!), child: Text(r.receipt!['receipt_no'] as String, overflow: TextOverflow.ellipsis)),
          ],
      ],
    );
  }
}
