import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';

import '../resident_session.dart';
import 'widgets.dart';

/// P2-RES-02 sign-in (ADR-033): full name (capitals must match) + mobile number + the 4-digit PIN from the owner.
/// Spring checks them and answers with a Supabase session; no Google, email or SMS code for residents.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.session});

  final ResidentSession session;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _pin = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _busy = false;
  String? _error;

  Future<void> _signIn() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await widget.session.api.post('/resident/login', {
        'name': _name.text.trim(),
        'phone': '+91${_phone.text.replaceAll(RegExp(r'\s'), '')}',
        'pin': _pin.text.trim(),
      });
      await widget.session.app.auth.setSession(r['refreshToken'] as String);
    } catch (e) {
      if (mounted) _error = errorText(context, e);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    return Scaffold(
      body: AuthLayout(
        productName: t.appName,
        tagline: t.tagline,
        child: Form(
          key: _form,
          child: AutofillGroup(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
              Text(t.signInTitle, style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 8),
              Text(t.signInHint, style: const TextStyle(color: AppColors.textMuted)),
              const SizedBox(height: 24),
              if (_error != null) ...[ErrorBanner(_error!), const SizedBox(height: 12)],
              TextFormField(
                key: const ValueKey('loginName'),
                controller: _name,
                textCapitalization: TextCapitalization.words,
                autofillHints: const [AutofillHints.name],
                decoration: InputDecoration(labelText: t.fullName, helperText: t.nameCaseHint),
                validator: (v) => (v ?? '').trim().isEmpty ? t.required : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const ValueKey('loginPhone'),
                controller: _phone,
                keyboardType: TextInputType.phone,
                autofillHints: const [AutofillHints.telephoneNumberNational],
                decoration: InputDecoration(labelText: t.mobile, prefixText: '+91 '),
                validator: (v) => RegExp(r'^[6-9]\d{9}$').hasMatch((v ?? '').replaceAll(RegExp(r'\s'), '')) ? null : t.invalidMobile,
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const ValueKey('loginPin'),
                controller: _pin,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 4,
                decoration: InputDecoration(labelText: t.pin, counterText: ''),
                validator: (v) => RegExp(r'^\d{4}$').hasMatch(v?.trim() ?? '') ? null : t.pinRule,
                onFieldSubmitted: (_) => _busy ? null : _signIn(),
              ),
              const SizedBox(height: 20),
              FilledButton(
                key: const ValueKey('loginButton'),
                onPressed: _busy ? null : _signIn,
                child: _busy
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(t.signInTitle),
              ),
              const SizedBox(height: 12),
              Text(t.forgotPin, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
            ]),
          ),
        ),
      ),
    );
  }
}

/// No invite / owner account / load error (P2-RES-02 AC: "Ask your owner for an invite").
class NoAccessScreen extends StatelessWidget {
  const NoAccessScreen({super.key, required this.session});

  final ResidentSession session;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    final (title, body) = switch (session.status) {
      ResidentStatus.notResident => (t.notResidentTitle, t.notResidentBody),
      ResidentStatus.error => (t.genericError, session.error ?? ''),
      _ => (t.noInviteTitle, t.noInviteBody(session.signedInAs)),
    };
    return Scaffold(
      body: AuthLayout(
        productName: t.appName,
        tagline: t.tagline,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.mark_email_unread_outlined, size: 48, color: AppColors.primary),
          const SizedBox(height: 16),
          Text(title, style: Theme.of(context).textTheme.headlineSmall, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(body, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textMuted)),
          const SizedBox(height: 24),
          FilledButton(onPressed: session.retry, child: Text(t.tryAgain)),
          TextButton(onPressed: session.signOut, child: Text(t.signOut)),
        ]),
      ),
    );
  }
}
