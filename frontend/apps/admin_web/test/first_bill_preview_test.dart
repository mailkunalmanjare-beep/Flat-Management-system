import 'package:admin_web/screens/occupant_dialogs.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('first bill due date follows the server rule (ADR-040)', () {
    final today = DateTime(2026, 12, 20, 15, 30);
    // moves in today, after the payment day: due on the move-in day
    expect(firstBillDue(today, 5, today), DateTime(2026, 12, 20));
    // moves in later this month, after the payment day: due on the move-in day
    expect(firstBillDue(DateTime(2026, 12, 25), 5, today), DateTime(2026, 12, 25));
    // starts next month before the payment day: due on the payment day
    expect(firstBillDue(DateTime(2027, 1, 1), 5, today), DateTime(2027, 1, 5));
    // has lived there for months: this month's bill, not an old one
    expect(firstBillDue(DateTime(2026, 8, 1), 28, today), DateTime(2026, 12, 28));
    expect(firstBillDue(DateTime(2026, 8, 1), 5, today), DateTime(2026, 12, 20));
  });
}
