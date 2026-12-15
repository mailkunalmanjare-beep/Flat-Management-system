import 'package:admin_web/app.dart';
import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:resident_app/app.dart';
import 'package:resident_app/l10n/app_localizations.dart' as resident;
import 'package:resident_app/resident_session.dart';
import 'package:resident_app/screens/more_screen.dart' show appLocale;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ui_kit/ui_kit.dart';

/// MOB-01 (ADR-045): one app. Signed out = the shared login; after that the role decides: the tenant's app or the owner's.
class RoomsOneApp extends StatefulWidget {
  const RoomsOneApp({super.key, required this.session, required this.prefs});

  final AppSession session;
  final SharedPreferences prefs;

  @override
  State<RoomsOneApp> createState() => _RoomsOneAppState();
}

class _RoomsOneAppState extends State<RoomsOneApp> {
  static const _key = 'residentLogin';

  AppSession get _app => widget.session;
  ResidentSession? _resident;
  String? _notice;

  /// Signed in with the Resident form. A new resident has no role until their invite is joined; without this they
  /// would land on the owner's set-up page. Saved, because the app can be closed in between.
  late bool _residentLogin = widget.prefs.getBool(_key) ?? false;

  @override
  void initState() {
    super.initState();
    _app.addListener(_changed);
    _sync();
  }

  @override
  void dispose() {
    _app.removeListener(_changed);
    _resident?.dispose();
    super.dispose();
  }

  void _setResidentLogin(bool v) {
    if (_residentLogin == v) return;
    _residentLogin = v;
    widget.prefs.setBool(_key, v);
  }

  void _changed() => setState(_sync);

  void _sync() {
    final role = _app.me?.role;
    if (_app.status != SessionStatus.signedOut && (role == 'RESIDENT' || (role == null && _residentLogin))) {
      _resident ??= ResidentSession(_app);
      _notice = null;
    } else if (_resident != null) {
      // ADR-039: say why a tenant who moved out is back on the login page
      _notice = _resident!.accessEnded ? resident.lookupAppLocalizations(appLocale.value ?? const Locale('en')).accessEnded : null;
      _resident!.dispose();
      _resident = null;
      _setResidentLogin(false);
    }
  }

  Future<void> _residentSignIn(String refreshToken) async {
    _setResidentLogin(true);
    try {
      await _app.auth.setSession(refreshToken);
      await _app.reload(); // keeps the button busy until the tenant's app is there
    } catch (_) {
      _setResidentLogin(false);
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_resident != null) return ResidentApp(key: ObjectKey(_resident), session: _resident!);
    if (_app.status != SessionStatus.signedOut && _app.me?.role == 'SUPER_ADMIN') return _OperatorPage(onSignOut: _app.signOut);
    return AdminApp(session: _app, residentSignIn: _residentSignIn, notice: _notice);
  }
}

/// The operator works on the operator website only.
class _OperatorPage extends StatelessWidget {
  const _OperatorPage({required this.onSignOut});

  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) => MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: SafeArea(
            child: EmptyState(
              icon: Icons.computer_outlined,
              message: 'This is an operator account. Please use the operator website.',
              actionLabel: 'Sign out',
              onAction: onSignOut,
            ),
          ),
        ),
      );
}
