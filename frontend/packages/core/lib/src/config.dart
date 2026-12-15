import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Public settings only (CLAUDE.md rule 9), passed at build time:
/// `flutter run --dart-define-from-file=../../../.env` (see frontend/README.md).
abstract final class AppConfig {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabasePublishableKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://localhost:8080/api/v1');

  /// Where residents sign in (the admin login's "Resident" choice links there).
  static const residentAppUrl = String.fromEnvironment('RESIDENT_APP_URL', defaultValue: 'http://localhost:5001');

  /// The Android app's own link (ADR-045): Google sign-in, sign-up and password e-mails come back to the app with it.
  /// Null on the websites, which use their own address. Must be in Supabase → Auth → Redirect URLs.
  static const appLink = kIsWeb ? null : 'in.roomsone.app://login-callback';

  static Future<void> init() async {
    if (supabaseUrl.isEmpty || supabasePublishableKey.isEmpty) {
      throw StateError('SUPABASE_URL and SUPABASE_PUBLISHABLE_KEY must be set with --dart-define');
    }
    await Supabase.initialize(url: supabaseUrl, publishableKey: supabasePublishableKey);
  }
}
