import 'package:flutter_test/flutter_test.dart';
import 'package:resident_app/screens/home_screen.dart';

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
        {'type': 'INVOICE', 'amount': '15000', 'paid_at': now},
        {'type': 'INVOICE', 'amount': '6000', 'paid_at': now},
        {'type': 'REVERSAL', 'amount': '-1000', 'paid_at': now},
        {'type': 'DEPOSIT', 'amount': '50000', 'paid_at': now},
      ],
      {'deposits': [{'amount': '50000', 'received': '50000', 'refunded': '0'}]},
      [],
      [],
      true,
    );
    expect(d.rentPaid, 17000);
    expect(d.totalPaid, 20000);
    expect(d.paidThisYear, 20000);
    expect(d.last12.last.$2, 20000);
    expect(d.deposit!['received'], '50000');
  });
}
