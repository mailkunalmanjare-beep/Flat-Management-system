/// Form rules that mirror the backend and Supabase Auth (PRD P1-AUTH AC).
/// Each returns true when the value is OK.
abstract final class Rules {
  static final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final _prefix = RegExp(r'^[A-Z0-9-]{1,10}$');
  static final _upi = RegExp(r'^[\w.\-]+@\w+$');

  static bool email(String v) => _email.hasMatch(v.trim());

  /// ≥ 8 characters with a letter and a number.
  static bool password(String v) =>
      v.length >= 8 && v.contains(RegExp(r'[A-Za-z]')) && v.contains(RegExp(r'\d'));

  static bool prefix(String v) => _prefix.hasMatch(v.trim());

  static bool upi(String v) => v.trim().isEmpty || _upi.hasMatch(v.trim());

  static bool dueDay(String v) {
    final n = int.tryParse(v.trim());
    return n != null && n >= 1 && n <= 28;
  }

  /// "98765 43210", "+91 98765-43210", "09876543210" → "+919876543210"; null if not an Indian mobile.
  static String? indianMobile(String v) {
    var digits = v.replaceAll(RegExp(r'\D'), '');
    if (digits.length == 12 && digits.startsWith('91')) digits = digits.substring(2);
    if (digits.length == 11 && digits.startsWith('0')) digits = digits.substring(1);
    return RegExp(r'^[6-9]\d{9}$').hasMatch(digits) ? '+91$digits' : null;
  }
}
