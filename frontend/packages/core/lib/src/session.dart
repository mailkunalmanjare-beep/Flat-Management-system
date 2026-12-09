import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'api_client.dart';

enum SessionStatus { loading, signedOut, needsMfa, needsOnboarding, ready }

/// The signed-in user as returned by `GET /api/v1/me`.
class Me {
  Me(this.json);

  final Map<String, dynamic> json;

  bool get onboarded => json['onboarded'] == true;
  String? get name => json['name'] as String?;
  String? get email => json['email'] as String?;
  String? get phone => json['phone'] as String?;
  String? get role => json['role'] as String?;
  String? get organizationName => (json['organization'] as Map?)?['name'] as String?;

  /// P1-OPS-09: the operator's open invite for this login (name, planCode); null before onboarding = invitation only.
  Map<String, dynamic>? get invite => (json['invite'] as Map?)?.cast<String, dynamic>();

  /// P1-SET-05: the owner's brand (or the org name) shown instead of the product name; null before onboarding.
  String? get brand => (json['organization'] as Map?)?['brand'] as String?;

  /// 15-minute link to the owner's logo; null = show the product mark.
  String? get logoUrl => (json['organization'] as Map?)?['logoUrl'] as String?;
}

/// Auth state for go_router redirects: Supabase session + whether onboarding is done.
class AppSession extends ChangeNotifier {
  AppSession({required this.api, GoTrueClient? auth}) : _auth = auth ?? Supabase.instance.client.auth {
    _sub = _auth.onAuthStateChange.listen((e) {
      if (e.event == AuthChangeEvent.passwordRecovery) {
        recoveringPassword = true;
        notifyListeners();
      } else if (e.event == AuthChangeEvent.signedIn ||
          e.event == AuthChangeEvent.signedOut ||
          e.event == AuthChangeEvent.initialSession ||
          e.event == AuthChangeEvent.userUpdated ||
          e.event == AuthChangeEvent.mfaChallengeVerified) {
        reload();
      }
    });
  }

  final ApiClient api;
  final GoTrueClient _auth;
  late final StreamSubscription<AuthState> _sub;

  SessionStatus status = SessionStatus.loading;
  Me? me;
  ApiFailure? error;

  /// True after opening a password-reset email link, until the new password is saved.
  bool recoveringPassword = false;

  Future<void> setNewPassword(String password) async {
    await _auth.updateUser(UserAttributes(password: password));
    recoveringPassword = false;
    notifyListeners();
  }

  GoTrueClient get auth => _auth;

  Future<void> reload() async {
    if (_auth.currentSession == null) {
      me = null;
      status = SessionStatus.signedOut;
      notifyListeners();
      return;
    }
    // P1-AUTH-06: a user with a verified authenticator must enter a code before anything else.
    final aal = _auth.mfa.getAuthenticatorAssuranceLevel();
    if (aal.currentLevel == AuthenticatorAssuranceLevels.aal1 && aal.nextLevel == AuthenticatorAssuranceLevels.aal2) {
      status = SessionStatus.needsMfa;
      notifyListeners();
      return;
    }
    try {
      me = Me(await api.get('/me'));
      error = null;
      status = me!.onboarded ? SessionStatus.ready : SessionStatus.needsOnboarding;
    } on ApiFailure catch (e) {
      error = e;
      // Keep the user signed in. Unknown user + API down is not "needs onboarding": stay on the
      // loading page, which shows the error and a retry (an onboarded owner was sent to set-up before).
      status = me?.onboarded == true ? SessionStatus.ready : SessionStatus.loading;
    }
    notifyListeners();
  }

  /// After onboarding: new token carries org_id + app_role from the token hook (P1-AUTH-04 AC).
  Future<void> refreshAfterOnboarding() async {
    await _auth.refreshSession();
    await reload();
  }

  Future<void> signOut() => _auth.signOut();

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}
