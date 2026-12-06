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

  test('payment day ordinals', () {
    expect([1, 2, 3, 4, 11, 12, 13, 21, 22, 28].map(ordinal), ['1st', '2nd', '3rd', '4th', '11th', '12th', '13th', '21st', '22nd', '28th']);
  });

  test('Indian mobile numbers become E.164', () {
    expect(indianMobile('98765 43210'), '+919876543210');
    expect(indianMobile('+91 98765-43210'), '+919876543210');
    expect(indianMobile('919876543210'), '+919876543210');
    expect(indianMobile('09876543210'), '+919876543210');
    expect(indianMobile('12345 67890'), isNull);
    expect(indianMobile('98765'), isNull);
  });
}
