import 'package:admin_web/screens/occupant_dialogs.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('first bill preview: pro-rated by days, due on the payment day or today', () {
    final today = DateTime(2026, 12, 20);
    // starts today, paid on the 5th: 12 of 31 days, due today (5 Dec has passed)
    final a = firstBillPreview(DateTime(2026, 12, 20, 15, 30), 13500, 5, today);
    expect(a.amount, 5225.81);
    expect(a.due, DateTime(2026, 12, 20));
    // starts on the 1st of next month: full rent, due on the 5th
    final b = firstBillPreview(DateTime(2027, 1, 1), 13500, 5, today);
    expect(b.amount, 13500);
    expect(b.due, DateTime(2027, 1, 5));
  });
}
