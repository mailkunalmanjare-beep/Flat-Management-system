import 'package:core/core.dart';
import 'package:flutter/foundation.dart';

enum OpsStatus { loading, signedOut, notOperator, ready }

/// Where the operator stands (pure, unit-tested): signed in as SUPER_ADMIN (email + password, no authenticator), or why not.
OpsStatus opsStatus(SessionStatus s, String? role) => switch (s) {
      SessionStatus.loading => OpsStatus.loading,
      // ponytail: only an account with a verified authenticator lands here; the ops site no longer enrols one
      SessionStatus.signedOut || SessionStatus.needsMfa => OpsStatus.signedOut,
      SessionStatus.needsOnboarding => OpsStatus.notOperator,
      SessionStatus.ready when role != 'SUPER_ADMIN' => OpsStatus.notOperator,
      SessionStatus.ready => OpsStatus.ready,
    };

/// Where the router may go (pure, unit-tested).
String? redirectFor(OpsStatus status, String path) {
  const gates = {
    OpsStatus.loading: '/loading',
    OpsStatus.signedOut: '/login',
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
    status = opsStatus(app.status, app.me?.role);
    notifyListeners();
  }

  Future<void> signOut() => app.signOut();

  @override
  void dispose() {
    app.removeListener(_sync);
    super.dispose();
  }
}
