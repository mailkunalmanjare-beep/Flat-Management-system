import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/ui_kit.dart';

Map<String, dynamic> bill(String id, String period, String due, num total, num paid, String status, {String kind = 'MONTHLY'}) =>
    {'id': id, 'kind': kind, 'period': period, 'due_date': due, 'grace_days': 3, 'total': total, 'amount_paid': paid, 'status': status};

Map<String, dynamic> pay(String id, String inv, String at, num amt, {String type = 'INVOICE', String? reverses, String? receipt}) =>
    {'id': id, 'invoice_id': inv, 'type': type, 'paid_at': at, 'amount': amt, 'receipt_no': receipt ?? 'R-$id', 'reverses_payment_id': reverses};

void main() {
  final today = DateTime(2026, 12, 20);
  final bills = [
    bill('jan', '2026-01', '2026-01-05', 13500, 13500, 'PAID'),
    bill('feb', '2026-02', '2026-02-05', 13500, 13500, 'PAID'),
    bill('mar', '2026-03', '2026-03-05', 13500, 5000, 'OVERDUE'),
    bill('nov', '2026-11', '2026-11-05', 13500, 4000, 'PARTIAL'), // status not refreshed yet: still overdue by date
    bill('dec', '2026-12', '2026-12-25', 13500, 0, 'UNPAID'),
    bill('fix', '', '2026-12-28', 2000, 0, 'UNPAID', kind: 'ADHOC')..['period'] = null,
    bill('old', '2026-04', '2026-04-05', 9000, 0, 'CANCELLED'),
  ];
  final pays = [
    pay('p1', 'jan', '2026-01-04T10:00:00Z', 13500),
    pay('p2', 'feb', '2026-02-20T10:00:00Z', 13500), // after 5 Feb + 3 days grace: late
    pay('p3', 'mar', '2026-03-04T10:00:00Z', 5000),
    pay('p4', 'nov', '2026-11-04T10:00:00Z', 4000),
    pay('p5', 'nov', '2026-11-06T10:00:00Z', 1000),
    pay('r5', 'nov', '2026-11-07T10:00:00Z', 1000, type: 'REVERSAL', reverses: 'p5'),
    {'id': 'd1', 'invoice_id': null, 'type': 'DEPOSIT', 'paid_at': '2026-01-01T10:00:00Z', 'amount': 27000, 'receipt_no': 'R-d1'},
  ];

  test('month states, late payment, cancelled bills and ad hoc bills', () {
    final rows = monthTracker(2026, bills, pays, today);
    expect(rows[0].state, MonthState.paid);
    expect(rows[0].late, isFalse);
    expect(rows[1].state, MonthState.paid);
    expect(rows[1].late, isTrue);
    expect(rows[2].state, MonthState.overdue);
    expect(rows[2].balance, 8500);
    expect(rows[3].state, MonthState.noBill, reason: 'cancelled April bill is left out');
    expect(rows[10].state, MonthState.overdue, reason: 'Nov past due + grace');
    expect(rows[10].paidOn, DateTime(2026, 11, 4), reason: 'reversed payment does not count');
    expect(rows[11].billed, 15500, reason: 'ad hoc bill without a period goes to its due month');
    expect(rows[11].state, MonthState.upcoming);
    expect(monthTracker(2027, bills, pays, today).first.state, MonthState.upcoming);
  });

  test('totals: deposit and reversals not paid rent; pending and overdue never overlap', () {
    final t = moneyTotals(2026, bills, pays, today);
    expect(t.paidThisYear, 13500 + 13500 + 5000 + 4000);
    expect(t.overdue, 8500 + 9500);
    expect(t.pending, 13500 + 2000);
  });
}
