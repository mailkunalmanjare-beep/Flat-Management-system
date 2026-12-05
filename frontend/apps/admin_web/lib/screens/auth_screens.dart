import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import '../validators.dart';

/// Shared shell for the four public screens.
class _AuthPage extends StatelessWidget {
  const _AuthPage({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AuthLayout(
      productName: t.appName,
      tagline: t.tagline,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 24),
          ...children,
        ],
      ),
    );
  }
}

/// Runs [action], shows Supabase's message on failure. Returns true on success.
Future<bool> _guard(State s, void Function(String?) setError, Future<void> Function() action) async {
  setError(null);
  try {
    await action();
    return true;
  } on AuthException catch (e) {
    if (s.mounted) setError(e.message);
  } catch (_) {
    if (s.mounted) setError(AppLocalizations.of(s.context).genericError);
  }
  return false;
}

/// P1-AUTH-08: "Continue with Google" on login and signup. Supabase redirects to Google and back to this
/// site; new Google users then land on onboarding (name pre-filled, phone asked there).
class _GoogleButton extends StatefulWidget {
  const _GoogleButton({required this.session});

  final AppSession session;

  @override
  State<_GoogleButton> createState() => _GoogleButtonState();
}

class _GoogleButtonState extends State<_GoogleButton> {
  String? _error;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (_error != null) ...[ErrorBanner(_error!), const SizedBox(height: 8)],
      OutlinedButton.icon(
        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
        icon: const Text('G', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18, color: AppColors.primary)),
        label: Text(t.continueWithGoogle),
        onPressed: () => _guard(this, (e) => setState(() => _error = e),
            () => widget.session.auth.signInWithOAuth(OAuthProvider.google, redirectTo: '${Uri.base.origin}/')),
      ),
      const SizedBox(height: 16),
      Row(children: [
        const Expanded(child: Divider()),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text(t.orDivider)),
        const Expanded(child: Divider()),
      ]),
      const SizedBox(height: 16),
    ]);
  }
}

/// P1-AUTH-03.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.session});

  final AppSession session;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    await _guard(this, (e) => setState(() => _error = e), () async {
      await widget.session.auth.signInWithPassword(email: _email.text.trim(), password: _password.text);
      // Router redirect takes over via onAuthStateChange.
    });
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return _AuthPage(title: t.loginTitle, children: [
      _GoogleButton(session: widget.session),
      Form(
        key: _form,
        child: AutofillGroup(
          child: Column(children: [
            TextFormField(
              controller: _email,
              decoration: InputDecoration(labelText: t.email),
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              validator: (v) => Rules.email(v ?? '') ? null : t.invalidEmail,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _password,
              decoration: InputDecoration(labelText: t.password),
              obscureText: true,
              autofillHints: const [AutofillHints.password],
              validator: (v) => (v ?? '').isEmpty ? t.required : null,
              onFieldSubmitted: (_) => _submit(),
            ),
          ]),
        ),
      ),
      Align(
        alignment: Alignment.centerRight,
        child: TextButton(onPressed: () => context.go('/forgot-password'), child: Text(t.forgotPassword)),
      ),
      if (_error != null) ...[ErrorBanner(_error!), const SizedBox(height: 16)],
      FilledButton(onPressed: _busy ? null : _submit, child: Text(t.loginButton)),
      const SizedBox(height: 8),
      TextButton(onPressed: () => context.go('/signup'), child: Text(t.noAccount)),
    ]);
  }
}

/// P1-AUTH-01, P1-AUTH-02.
class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key, required this.session});

  final AppSession session;

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final email = _email.text.trim();
    final ok = await _guard(this, (e) => setState(() => _error = e), () async {
      await widget.session.auth.signUp(
        email: email,
        password: _password.text,
        emailRedirectTo: Uri.base.origin,
        // Kept in Supabase user_metadata and used to pre-fill onboarding.
        data: {'name': _name.text.trim(), 'phone': Rules.indianMobile(_phone.text)},
      );
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) context.go('/check-email', extra: email);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return _AuthPage(title: t.signupTitle, children: [
      _GoogleButton(session: widget.session),
      Form(
        key: _form,
        child: AutofillGroup(
          child: Column(children: [
            TextFormField(
              controller: _name,
              decoration: InputDecoration(labelText: t.fullName),
              autofillHints: const [AutofillHints.name],
              validator: (v) => (v ?? '').trim().isEmpty ? t.required : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _email,
              decoration: InputDecoration(labelText: t.email),
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              validator: (v) => Rules.email(v ?? '') ? null : t.invalidEmail,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _phone,
              decoration: InputDecoration(labelText: t.mobile, hintText: t.mobileHint, prefixText: '+91 '),
              keyboardType: TextInputType.phone,
              autofillHints: const [AutofillHints.telephoneNumberNational],
              validator: (v) => Rules.indianMobile(v ?? '') != null ? null : t.invalidMobile,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _password,
              decoration: InputDecoration(labelText: t.password, helperText: t.passwordRule),
              obscureText: true,
              autofillHints: const [AutofillHints.newPassword],
              validator: (v) => Rules.password(v ?? '') ? null : t.passwordRule,
              onFieldSubmitted: (_) => _submit(),
            ),
          ]),
        ),
      ),
      const SizedBox(height: 24),
      if (_error != null) ...[ErrorBanner(_error!), const SizedBox(height: 16)],
      FilledButton(onPressed: _busy ? null : _submit, child: Text(t.signupButton)),
      const SizedBox(height: 8),
      TextButton(onPressed: () => context.go('/login'), child: Text(t.haveAccount)),
    ]);
  }
}

/// P1-AUTH-02: the only screen an unverified email can reach.
class CheckEmailScreen extends StatelessWidget {
  const CheckEmailScreen({super.key, required this.email});

  final String email;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return _AuthPage(title: t.checkEmailTitle, children: [
      Text(t.checkEmailBody(email)),
      const SizedBox(height: 24),
      FilledButton(onPressed: () => context.go('/login'), child: Text(t.backToLogin)),
    ]);
  }
}

/// P1-AUTH-03 "Forgot password".
class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key, required this.session});

  final AppSession session;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  bool _busy = false;
  bool _sent = false;
  String? _error;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final ok = await _guard(this, (e) => setState(() => _error = e), () async {
      await widget.session.auth.resetPasswordForEmail(_email.text.trim(), redirectTo: '${Uri.base.origin}/');
    });
    if (mounted) {
      setState(() {
        _busy = false;
        _sent = ok;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return _AuthPage(title: t.resetTitle, children: [
      if (_sent)
        Text(t.resetSent)
      else ...[
        Text(t.resetBody),
        const SizedBox(height: 16),
        Form(
          key: _form,
          child: TextFormField(
            controller: _email,
            decoration: InputDecoration(labelText: t.email),
            keyboardType: TextInputType.emailAddress,
            validator: (v) => Rules.email(v ?? '') ? null : t.invalidEmail,
            onFieldSubmitted: (_) => _submit(),
          ),
        ),
        const SizedBox(height: 24),
        if (_error != null) ...[ErrorBanner(_error!), const SizedBox(height: 16)],
        FilledButton(onPressed: _busy ? null : _submit, child: Text(t.sendLink)),
      ],
      const SizedBox(height: 8),
      TextButton(onPressed: () => context.go('/login'), child: Text(t.backToLogin)),
    ]);
  }
}

/// Opened from the reset email link (Supabase passwordRecovery event).
class NewPasswordScreen extends StatefulWidget {
  const NewPasswordScreen({super.key, required this.session});

  final AppSession session;

  @override
  State<NewPasswordScreen> createState() => _NewPasswordScreenState();
}

class _NewPasswordScreenState extends State<NewPasswordScreen> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    await _guard(this, (e) => setState(() => _error = e), () => widget.session.setNewPassword(_password.text));
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return _AuthPage(title: t.newPasswordTitle, children: [
      Form(
        key: _form,
        child: TextFormField(
          controller: _password,
          decoration: InputDecoration(labelText: t.newPassword, helperText: t.passwordRule),
          obscureText: true,
          autofillHints: const [AutofillHints.newPassword],
          validator: (v) => Rules.password(v ?? '') ? null : t.passwordRule,
          onFieldSubmitted: (_) => _submit(),
        ),
      ),
      const SizedBox(height: 24),
      if (_error != null) ...[ErrorBanner(_error!), const SizedBox(height: 16)],
      FilledButton(onPressed: _busy ? null : _submit, child: Text(t.savePassword)),
    ]);
  }
}
