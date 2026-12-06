import 'package:intl/intl.dart';

/// uiux.md §3 formats. Money: ₹ + Indian grouping; 2 decimals in detail, 0 in lists and KPIs.
final _inr0 = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
final _inr2 = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);
final _date = DateFormat('dd MMM yyyy');
final _month = DateFormat('MMM yyyy');
final _time = DateFormat('dd MMM yyyy, h:mm a');

/// Postgres numeric arrives as a number or a string; both become a double for display only (never for sums sent back).
double num2(Object? v) => v == null ? 0 : (v is num ? v.toDouble() : double.parse(v.toString()));

String inr(Object? v, {bool detail = false}) => (detail ? _inr2 : _inr0).format(num2(v));

String fmtDate(Object? v) => v == null ? '—' : _date.format(v is DateTime ? v : DateTime.parse(v.toString()));

String fmtDateTime(Object? v) => v == null ? '—' : _time.format((v is DateTime ? v : DateTime.parse(v.toString())).toLocal());

/// "2026-12" → "Dec 2026".
String fmtPeriod(String? period) => period == null ? '—' : _month.format(DateTime.parse('$period-01'));

/// yyyy-MM-dd for the API and the Data API.
String isoDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

String isoMonth(DateTime d) => DateFormat('yyyy-MM').format(d);

/// 1 → "1st", 2 → "2nd", 11 → "11th", 22 → "22nd" (payment day of month).
String ordinal(int n) {
  final s = (n % 100 >= 11 && n % 100 <= 13) ? 'th' : const ['th', 'st', 'nd', 'rd', 'th', 'th', 'th', 'th', 'th', 'th'][n % 10];
  return '$n$s';
}
