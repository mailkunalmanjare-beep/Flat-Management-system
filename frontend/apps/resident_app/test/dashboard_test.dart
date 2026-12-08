import 'package:flutter_test/flutter_test.dart';
import 'package:resident_app/screens/dash_data.dart';

void main() {
  test('rent paid is the rent share of each paid bill; deposits are not bill payments', () {
    final now = DateTime.now().toUtc().toIso8601String();
    final d = DashData(
      [],
      [
        // ₹12,000 rent + ₹3,000 maintenance, fully paid → ₹12,000 rent paid
        {'total': '15000', 'amount_paid': '15000', 'invoice_items': [{'charge_type': 'RENT', 'amount': '12000'}, {'charge_type': 'MAINTENANCE', 'amount': '3000'}]},
        // half paid → half of the rent
        {'total': '10000', 'amount_paid': '5000', 'invoice_items': [{'charge_type': 'RENT', 'amount': '10000'}]},
      ],
      [
        {'id': 'p1', 'type': 'INVOICE', 'amount': '15000', 'paid_at': now},
        {'id': 'p2', 'type': 'INVOICE', 'amount': '5000', 'paid_at': now},
        {'id': 'p3', 'type': 'INVOICE', 'amount': '1000', 'paid_at': now},
        // a reversal is a positive row pointing at the payment it cancels
        {'id': 'r3', 'type': 'REVERSAL', 'amount': '1000', 'paid_at': now, 'reverses_payment_id': 'p3'},
        {'type': 'DEPOSIT', 'amount': '50000', 'paid_at': now},
      ],
      {'deposits': [{'amount': '50000', 'received': '50000', 'refunded': '0'}]},
      [],
      [],
      'APPROVED',
    );
    expect(d.rentPaid, 17000);
    expect(d.totalPaid, 20000);
    expect(d.paidThisYear, 20000);
    expect(d.last12.last.$2, 20000);
    expect(d.deposit!['received'], '50000');
  });

  test('hero card: overdue amount and date, last receipt, next rent on the lease payment day', () {
    final d = DashData(
      [
        {'status': 'OVERDUE', 'total': '14400', 'amount_paid': '7200', 'due_date': '2026-11-05'},
        {'status': 'UNPAID', 'total': '14400', 'amount_paid': '0', 'due_date': '2026-12-05'},
      ],
      [
        {'due_date': '2026-11-05', 'total': '14400', 'amount_paid': '7200', 'invoice_items': []},
        {'due_date': '2026-12-05', 'total': '14400', 'amount_paid': '0', 'invoice_items': []},
      ],
      [
        {'id': 'a', 'type': 'INVOICE', 'amount': '14400', 'paid_at': '2026-10-04T10:00:00Z', 'receipt_no': 'RCP/1'},
        {'id': 'b', 'type': 'INVOICE', 'amount': '7200', 'paid_at': '2026-11-06T10:00:00Z', 'receipt_no': 'RCP/2'},
        {'id': 'c', 'type': 'DEPOSIT', 'amount': '28800', 'paid_at': '2026-12-01T10:00:00Z', 'receipt_no': 'RCP/3'},
      ],
      {'monthly_rent': '14400', 'due_day': 5, 'deposits': []},
      [],
      [],
      'APPROVED',
    );
    expect(d.totalDue, 21600);
    expect(d.overdueAmount, 7200);
    expect(d.overdueSince, '2026-11-05');
    expect(d.lastReceipt!['receipt_no'], 'RCP/2', reason: 'deposit receipts are not bill receipts');
    expect(d.nextRentDate!.day, 5);
    expect(d.nextRentDate!.isAfter(DateTime(2026, 12, 5)), isTrue, reason: 'after the latest bill');
  });
}
