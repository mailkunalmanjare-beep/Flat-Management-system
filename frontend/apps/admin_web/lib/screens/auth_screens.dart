import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import '../validators.dart';
import '../web_io.dart';

/// Shared frame for the public screens (Login.dc.html): blue brand panel + white form panel.
class _AuthPage extends StatelessWidget {
  const _AuthPage({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AuthLayout(
      productName: productName,
      tagline: t.authHeadline,
      body: t.authBody,
      title: title,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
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

/// White pill with a light #E3E2E7 outline (`.btn2` variant).
Widget _choice(Widget icon, String label, VoidCallback? onPressed) => OutlinedButton.icon(
  style: OutlinedButton.styleFrom(
    minimumSize: const Size(0, 50),
    side: const BorderSide(color: AppColors.inputBorder, width: 1.5),
  ),
  icon: icon,
  label: Text(label),
  onPressed: onPressed,
);

/// P1-AUTH-08: "Continue with Google". Supabase redirects to Google and back to this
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null) ...[ErrorBanner(_error!), const SizedBox(height: 8)],
        _choice(
          const GoogleLogo(),
          t.continueWithGoogle,
          () => _guard(
            this,
            (e) => setState(() => _error = e),
            () => widget.session.auth.signInWithOAuth(OAuthProvider.google, redirectTo: AppConfig.appLink ?? '${Uri.base.origin}/'),
          ),
        ),
      ],
    );
  }
}

/// "Log in as" radio cards: Owner / admin or Resident.
class _RoleCard extends StatelessWidget {
  const _RoleCard({required this.on, required this.icon, required this.label, required this.caption, required this.onTap});

  final bool on;
  final String icon;
  final String label;
  final String caption;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    inMutuallyExclusiveGroup: true,
    checked: on,
    button: true,
    child: Material(
      color: on ? AppColors.primarySoft : AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: on ? AppColors.primary : AppColors.inputBorder, width: 1.5),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: on ? AppColors.primary : AppColors.chip, borderRadius: BorderRadius.circular(11)),
                child: LineIcon(icon, size: 18, color: on ? Colors.white : AppColors.textSecondary, stroke: 1.8),
              ),
              const SizedBox(height: 10),
              Text(
                label,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.text),
              ),
              Text(caption, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
            ],
          ),
        ),
      ),
    ),
  );
}

/// P1-AUTH-03, ADR-046: owners sign in with Google or a mobile number, residents with name + mobile.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.session, this.residentSignIn, this.notice});

  final AppSession session;

  /// Android app (ADR-045): signs the resident in here, with the refresh token. Null = hand over to the resident website.
  final Future<void> Function(String refreshToken)? residentSignIn;

  /// Why the person was signed out, shown above the form.
  final String? notice;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _resident = false;
  bool _byPhone = false;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return _AuthPage(
      title: t.welcomeBack,
      children: [
        if (widget.notice != null) ...[ErrorBanner(widget.notice!), const SizedBox(height: 12)],
        IntrinsicHeight(child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: _RoleCard(
                on: !_resident,
                icon: DIcons.properties,
                label: t.roleOwner,
                caption: t.roleOwnerCaption,
                onTap: () => setState(() => _resident = false),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _RoleCard(
                on: _resident,
                icon: DIcons.person,
                label: t.roleResident,
                caption: t.roleResidentCaption,
                onTap: () => setState(() => _resident = true),
              ),
            ),
          ],
        )),
        const SizedBox(height: 16),
        if (_resident)
          _ResidentSignIn(api: widget.session.api, onToken: widget.residentSignIn)
        else ...[
          _GoogleButton(session: widget.session),
          const SizedBox(height: 12),
          // ADR-031: mobile number + SMS code (Supabase Auth makes and checks it; our API's Send SMS hook delivers it)
          if (_byPhone)
            PhoneOtpForm(
              texts: PhoneOtpTexts(
                mobile: t.mobile,
                invalidMobile: t.invalidMobile,
                sendCode: t.sendSmsCode,
                codeSentTo: t.smsCodeSentTo,
                code: t.smsCode,
                verify: t.verify,
                useAnotherNumber: t.useAnotherNumber,
                resend: t.resendCode,
              ),
              send: (phone) => widget.session.auth.signInWithOtp(phone: phone),
              verify: (phone, code) => widget.session.auth.verifyOTP(phone: phone, token: code, type: OtpType.sms),
              errorText: (e) => e is AuthException ? e.message : t.genericError,
            )
          else
            _choice(const Icon(Icons.smartphone, size: 18), t.signInWithMobile, () => setState(() => _byPhone = true)),
        ],
      ],
    );
  }
}

/// ADR-033: a resident signs in here with full name (capitals must match) + mobile (ADR-034). The API answers with a
/// session; the resident app (another site) gets its refresh token in the URL fragment (never sent to a server),
/// uses it once and removes it from the address bar.
class _ResidentSignIn extends StatefulWidget {
  const _ResidentSignIn({required this.api, this.onToken});

  final ApiClient api;
  final Future<void> Function(String refreshToken)? onToken;

  @override
  State<_ResidentSignIn> createState() => _ResidentSignInState();
}

class _ResidentSignInState extends State<_ResidentSignIn> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  bool _busy = false;
  String? _error;

  Future<void> _signIn() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await widget.api.post('/resident/login', {
        'name': _name.text.trim(),
        'phone': '+91${_phone.text.replaceAll(RegExp(r'\s'), '')}',
      });
      final token = r['refreshToken'] as String;
      widget.onToken == null
          ? openUrl('${AppConfig.residentAppUrl}/#rt=${Uri.encodeComponent(token)}', sameTab: true)
          : await widget.onToken!(token);
    } on ApiFailure catch (e) {
      _error = e.message;
    } catch (_) {
      if (mounted) _error = AppLocalizations.of(context).genericError;
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Form(
      key: _form,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(color: AppColors.surfaceAlt, borderRadius: BorderRadius.circular(AppShape.md)),
          child: Text(t.residentSignInHint, style: const TextStyle(fontSize: 13, color: AppColors.textLabel)),
        ),
        const SizedBox(height: 16),
        LabeledField(
          label: t.fullName,
          child: TextFormField(
            key: const ValueKey('residentName'),
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(hintText: 'Rahul Sharma', helperText: t.nameCaseHint),
            validator: (v) => (v ?? '').trim().isEmpty ? t.required : null,
          ),
        ),
        const SizedBox(height: 12),
        LabeledField(
          label: t.mobile,
          child: TextFormField(
            key: const ValueKey('residentPhone'),
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(prefixText: '+91 ', hintText: '9876543210'),
            validator: (v) => RegExp(r'^[6-9]\d{9}$').hasMatch((v ?? '').replaceAll(RegExp(r'\s'), '')) ? null : t.invalidMobile,
            onFieldSubmitted: (_) => _busy ? null : _signIn(),
          ),
        ),
        const SizedBox(height: 16),
        if (_error != null) ...[ErrorBanner(_error!), const SizedBox(height: 16)],
        FilledButton(key: const ValueKey('residentSignIn'), onPressed: _busy ? null : _signIn, child: Text(t.loginAsResident)),
      ]),
    );
  }
}

/// Not linked from the login page (ADR-046): the way in for an owner with neither Google nor a linked mobile number.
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
      await widget.session.auth.resetPasswordForEmail(_email.text.trim(), redirectTo: AppConfig.appLink ?? '${Uri.base.origin}/');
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
    return _AuthPage(
      title: t.resetTitle,
      children: [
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
      ],
    );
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
    return _AuthPage(
      title: t.newPasswordTitle,
      children: [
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
      ],
    );
  }
}
