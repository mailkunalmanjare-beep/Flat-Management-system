import 'package:core/core.dart';
import 'package:flutter/foundation.dart';

enum OpsStatus { loading, signedOut, needsMfa, setupMfa, notOperator, ready }

/// Where the operator stands (pure, unit-tested): signed in as SUPER_ADMIN with an authenticator code (aal2), or why not.
/// [aal]: current level, [nextAal]: aal2 when an authenticator is set up.
OpsStatus opsStatus(SessionStatus s, String? role, String aal, String nextAal) => switch (s) {
      SessionStatus.loading => OpsStatus.loading,
      SessionStatus.signedOut => OpsStatus.signedOut,
      SessionStatus.needsMfa => OpsStatus.needsMfa,
      SessionStatus.needsOnboarding => OpsStatus.notOperator,
      SessionStatus.ready when role != 'SUPER_ADMIN' => OpsStatus.notOperator,
      SessionStatus.ready when aal == 'aal2' => OpsStatus.ready,
      SessionStatus.ready when nextAal == 'aal2' => OpsStatus.needsMfa,
      SessionStatus.ready => OpsStatus.setupMfa, // ADR-041: an authenticator is required before anything else
    };

/// Where the router may go (pure, unit-tested).
String? redirectFor(OpsStatus status, String path) {
  const gates = {
    OpsStatus.loading: '/loading',
    OpsStatus.signedOut: '/login',
    OpsStatus.needsMfa: '/mfa',
    OpsStatus.setupMfa: '/mfa-setup',
    OpsStatus.notOperator: '/not-operator',
  };
  final gate = gates[status];
  if (gate != null) return path == gate ? null : gate;
  return gates.containsValue(path) ? '/' : null;
}

/// The operator's session on top of the shared [AppSession].
class OpsSession extends ChangeNotifier {
  OpsSession(this.app) {
    app.addListener(_sync);
    _sync();
  }

  final AppSession app;
  OpsStatus status = OpsStatus.loading;

  ApiClient get api => app.api;

  void _sync() {
    var aal = 'aal1', next = 'aal1';
    if (app.auth.currentSession != null) {
      final a = app.auth.mfa.getAuthenticatorAssuranceLevel();
      aal = a.currentLevel?.name ?? 'aal1';
      next = a.nextLevel?.name ?? 'aal1';
    }
    status = opsStatus(app.status, app.me?.role, aal, next);
    notifyListeners();
  }

  Future<void> signOut() => app.signOut();

  @override
  void dispose() {
    app.removeListener(_sync);
    super.dispose();
  }
}
