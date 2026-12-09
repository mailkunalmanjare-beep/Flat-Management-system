import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import '../ops_session.dart';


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
