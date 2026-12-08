import 'package:ui_kit/ui_kit.dart';
import '../resident_session.dart';

/// Everything the dashboard shows, worked out from the resident's own rows (RLS: own occupancy only).
class DashData {
  DashData(this.dues, this.invoices, this.payments, this.lease, this.notices, this.complaints, this.kycStatus, {this.kycReason, this.online = true, this.proofs = const {}});

  final List<Rec> dues, invoices, payments, notices, complaints;
  final Rec? lease;
  /// ADR-036: NOT_SUBMITTED, SUBMITTED, APPROVED or REJECTED (with [kycReason]).
  final String kycStatus;
  final String? kycReason;

  /// The resident can pay: the owner connected Razorpay or set a UPI ID (ADR-037 screenshot flow).
  final bool online;

  /// ADR-037: latest UPI screenshot per invoice_id / deposit_id.
  final Map<String, Rec> proofs;

  /// Deposit still to pay (agreed − received), 0 when paid or settled.
  num get depositDue {
    final d = deposit;
    if (d == null || d['status'] == 'SETTLED') return 0;
    final left = num2(d['amount']) - num2(d['received']);
    return left > 0 ? left : 0;
  }

  /// Paid this year (reversals off, deposits not counted), Pending (not yet overdue) and Overdue, never overlapping.
  ({num paidThisYear, num pending, num overdue}) get totals => moneyTotals(DateTime.now().year, invoices, payments, DateTime.now());

  Rec? get deposit {
    final d = lease?['deposits'];
    return d is List ? (d.isEmpty ? null : d.first as Rec) : d as Rec?;
  }

  num get totalDue => dues.fold<num>(0, (s, b) => s + num2(b['total']) - num2(b['amount_paid']));
  bool get overdue => dues.any((b) => b['status'] == 'OVERDUE');
  num get overdueAmount =>
      dues.where((b) => b['status'] == 'OVERDUE').fold<num>(0, (s, b) => s + num2(b['total']) - num2(b['amount_paid']));

  /// Oldest overdue due date (dues are ordered by due date).
  Object? get overdueSince => dues.where((b) => b['status'] == 'OVERDUE').firstOrNull?['due_date'];

  int? get dueDay => lease?['due_day'] as int?;

  /// Maintenance on the latest monthly bill ("+ ₹1,000 maintenance" under the monthly rent).
  num get maintenance {
    final monthly = invoices.where((i) => i['kind'] != 'ADHOC').toList();
    return monthly.isEmpty
        ? 0
        : ((monthly.last['invoice_items'] as List?) ?? const [])
            .where((x) => x['charge_type'] == 'MAINTENANCE')
            .fold<num>(0, (a, x) => a + num2(x['amount']));
  }

  /// Latest receipt for a bill (for "All paid ✓").
  Rec? get lastReceipt => livePayments(payments).where((p) => p['receipt_no'] != null).fold<Rec?>(
      null, (a, p) => a == null || (p['paid_at'] as String).compareTo(a['paid_at'] as String) > 0 ? p : a);

  /// Next rent date: the payment day of the month after the latest bill (or the next one from today).
  DateTime? get nextRentDate {
    final day = dueDay;
    if (day == null) return null;
    final now = DateTime.now();
    var next = DateTime(now.year, now.month, day);
    if (!next.isAfter(DateTime(now.year, now.month, now.day))) next = DateTime(now.year, now.month + 1, day);
    for (final i in invoices) {
      final d = DateTime.parse(i['due_date'] as String);
      final after = DateTime(d.year, d.month + 1, day);
      if (after.isAfter(next)) next = after;
    }
    return next;
  }

  /// Paid towards bills (reversed payments taken off); deposit payments are counted separately.
  num get totalPaid => livePayments(payments).fold<num>(0, (s, p) => s + num2(p['amount']));
  num get paidThisYear => livePayments(payments)
      .where((p) => DateTime.parse(p['paid_at'] as String).toLocal().year == DateTime.now().year)
      .fold<num>(0, (s, p) => s + num2(p['amount']));

  /// Rent share of what was paid on each bill (a bill mixes rent, maintenance, water…): paid × rent ÷ total.
  num get rentPaid => invoices.fold<num>(0, (s, i) {
        final total = num2(i['total']);
        final rent = (i['invoice_items'] as List).where((x) => x['charge_type'] == 'RENT').fold<num>(0, (a, x) => a + num2(x['amount']));
        return total <= 0 ? s : s + num2(i['amount_paid']) * rent / total;
      });

  /// Bill payments per month, oldest first, for the last 12 months.
  List<(DateTime, num)> get last12 {
    final now = DateTime.now();
    return [
      for (var k = 11; k >= 0; k--)
        () {
          final m = DateTime(now.year, now.month - k);
          final sum = livePayments(payments).where((p) {
            final d = DateTime.parse(p['paid_at'] as String).toLocal();
            return d.year == m.year && d.month == m.month;
          }).fold<num>(0, (s, p) => s + num2(p['amount']));
          return (m, sum);
        }(),
    ];
  }
}
