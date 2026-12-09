import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import '../ops_session.dart';

bool _isCode(String v) => RegExp(r'^\d{6}$').hasMatch(v.trim());

/// Email + password (operators only; no sign-up, no Google).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.session});

  final OpsSession session;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController(), _password = TextEditingController();
  String? _error;
  bool _busy = false;

  Future<void> _signIn() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.session.app.auth.signInWithPassword(email: _email.text.trim(), password: _password.text);
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      body: AuthLayout(
        productName: t.appName,
        tagline: t.tagline,
        child: Form(
          key: _form,
          child: AutofillGroup(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Text(t.signInTitle, style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 24),
              if (_error != null) ...[ErrorBanner(_error!), const SizedBox(height: 12)],
              TextFormField(
                key: const ValueKey('email'),
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: InputDecoration(labelText: t.email),
                validator: (v) => (v ?? '').contains('@') ? null : t.invalidEmail,
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const ValueKey('password'),
                controller: _password,
                obscureText: true,
                autofillHints: const [AutofillHints.password],
                decoration: InputDecoration(labelText: t.password),
                validator: (v) => (v ?? '').isEmpty ? t.required : null,
                onFieldSubmitted: (_) => _busy ? null : _signIn(),
              ),
              const SizedBox(height: 20),
              FilledButton(key: const ValueKey('signIn'), onPressed: _busy ? null : _signIn, child: Text(t.signInTitle)),
            ]),
          ),
        ),
      ),
    );
  }
}

/// The 6-digit code from the authenticator app, on every sign-in.
class MfaScreen extends StatefulWidget {
  const MfaScreen({super.key, required this.session});

  final OpsSession session;

  @override
  State<MfaScreen> createState() => _MfaScreenState();
}

class _MfaScreenState extends State<MfaScreen> {
  final _code = TextEditingController();
  String? _error;
  bool _busy = false;

  Future<void> _verify() async {
    final t = AppLocalizations.of(context);
    if (!_isCode(_code.text)) return setState(() => _error = t.codeRule);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final mfa = widget.session.app.auth.mfa;
      final factor = (await mfa.listFactors()).totp.firstWhere((f) => f.status == FactorStatus.verified);
      await mfa.challengeAndVerify(factorId: factor.id, code: _code.text.trim()); // → session reloads, router moves on
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      body: AuthLayout(
        productName: t.appName,
        tagline: t.tagline,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(t.mfaTitle, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(t.mfaBody),
          const SizedBox(height: 16),
          TextField(
            key: const ValueKey('code'),
            controller: _code,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: t.mfaCode),
            onSubmitted: (_) => _verify(),
          ),
          if (_error != null) ...[const SizedBox(height: 12), ErrorBanner(_error!)],
          const SizedBox(height: 16),
          FilledButton(onPressed: _busy ? null : _verify, child: Text(t.verify)),
          TextButton(onPressed: widget.session.signOut, child: Text(t.signOut)),
        ]),
      ),
    );
  }
}

/// ADR-041 first sign-in: an authenticator is required before any operator page opens.
class MfaSetupScreen extends StatefulWidget {
  const MfaSetupScreen({super.key, required this.session});

  final OpsSession session;

  @override
  State<MfaSetupScreen> createState() => _MfaSetupScreenState();
}

class _MfaSetupScreenState extends State<MfaSetupScreen> {
  AuthMFAEnrollResponse? _factor;
  final _code = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final mfa = widget.session.app.auth.mfa;
    try {
      // drop half-made factors from an earlier try, then start a fresh one
      for (final f in (await mfa.listFactors()).all.where((f) => f.status == FactorStatus.unverified)) {
        await mfa.unenroll(f.id);
      }
      final r = await mfa.enroll(factorType: FactorType.totp, issuer: 'FlatDesk Ops');
      if (mounted) setState(() => _factor = r);
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _verify() async {
    final t = AppLocalizations.of(context);
    if (!_isCode(_code.text)) return setState(() => _error = t.codeRule);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.session.app.auth.mfa.challengeAndVerify(factorId: _factor!.id, code: _code.text.trim()); // → aal2, router opens the dashboard
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final f = _factor;
    return Scaffold(
      body: AuthLayout(
        productName: t.appName,
        tagline: t.tagline,
        formWidth: 460,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(t.mfaSetupTitle, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(t.mfaSetupBody),
          const SizedBox(height: 16),
          if (f == null && _error == null) const Center(child: CircularProgressIndicator()),
          if (f != null) ...[
            Text(t.mfaSecret, style: Theme.of(context).textTheme.bodySmall),
            Row(children: [
              Expanded(
                child: SelectableText(f.totp!.secret,
                    key: const ValueKey('secret'), style: const TextStyle(fontFamily: 'monospace', fontSize: 16, fontWeight: FontWeight.w600)),
              ),
              IconButton(
                tooltip: t.copy,
                icon: const Icon(Icons.copy, size: 18),
                onPressed: () => Clipboard.setData(ClipboardData(text: f.totp!.secret)),
              ),
            ]),
            const SizedBox(height: 16),
            TextField(
              key: const ValueKey('code'),
              controller: _code,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: t.mfaCode),
              onSubmitted: (_) => _verify(),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: _busy ? null : _verify, child: Text(t.verify)),
          ],
          if (_error != null) ...[const SizedBox(height: 12), ErrorBanner(_error!)],
          TextButton(onPressed: widget.session.signOut, child: Text(t.signOut)),
        ]),
      ),
    );
  }
}

/// An owner or resident opened the operator site.
class NotOperatorScreen extends StatelessWidget {
  const NotOperatorScreen({super.key, required this.session});

  final OpsSession session;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      body: AuthLayout(
        productName: t.appName,
        tagline: t.tagline,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(t.notOperatorTitle, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(t.notOperatorBody),
          const SizedBox(height: 20),
          FilledButton(onPressed: session.signOut, child: Text(t.signOut)),
        ]),
      ),
    );
  }
}
