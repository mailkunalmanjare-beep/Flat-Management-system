/// Shared by admin_web, resident_app, guard_app: config, Supabase, Spring API, session state.
library;

export 'package:supabase_flutter/supabase_flutter.dart' show Supabase, SupabaseClient, AuthException, OAuthProvider, GoTrueClientSignInProvider, PostgrestException, PostgrestResponse, FactorType, FactorStatus, AuthMFAEnrollResponse, AuthMFAUnenrollResponse, CountOption, User, Session,
    RealtimeChannel, PostgresChangeEvent, PostgresChangeFilter, PostgresChangeFilterType, PostgresChangePayload, OtpType, GoTrueClient;

export 'src/config.dart';
export 'src/api_client.dart';
export 'src/session.dart';
