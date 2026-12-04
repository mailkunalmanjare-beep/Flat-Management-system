import 'package:flutter_test/flutter_test.dart';
import 'package:ui_kit/ui_kit.dart';

void main() {
  test('money uses ₹ and Indian grouping (uiux.md §3)', () {
    expect(inr(125000), '₹1,25,000');
    expect(inr('125000.5', detail: true), '₹1,25,000.50');
    expect(inr(null), '₹0');
  });

  test('dates and periods', () {
    expect(fmtDate('2026-12-05'), '05 Dec 2026');
    expect(fmtPeriod('2026-12'), 'Dec 2026');
    expect(isoDate(DateTime(2026, 1, 9)), '2026-01-09');
  });
}
