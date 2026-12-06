import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';

import '../resident_session.dart';
import 'widgets.dart';

/// P2-RES-02 sign-in (ADR-026, ADR-031): Google, an email sign-in link / 6-digit code, or a mobile number + SMS code
/// (Supabase Auth makes and checks the code; our API's Send SMS hook delivers it). Invites match the verified email or phone.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.session});

  final ResidentSession session;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _sent = false;
  bool _byPhone = false;
  bool _busy = false;
  String? _error;

  GoTrueClient get _auth => widget.session.app.auth;

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (e) {
      _error = errorText(context, e);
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
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            Text(t.signInTitle, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(t.signInHint, style: const TextStyle(color: AppColors.textMuted)),
            const SizedBox(height: 24),
            if (_error != null) ...[ErrorBanner(_error!), const SizedBox(height: 12)],
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _run(() => _auth.signInWithOAuth(OAuthProvider.google, redirectTo: '${Uri.base.origin}/')),
              icon: const Icon(Icons.g_mobiledata, size: 28),
              label: Text(t.continueWithGoogle),
            ),
            const SizedBox(height: 16),
            Row(children: [
              const Expanded(child: Divider()),
              Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text(t.or)),
              const Expanded(child: Divider()),
            ]),
            const SizedBox(height: 16),
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(value: false, icon: const Icon(Icons.mail_outline), label: Text(t.email)),
                ButtonSegment(value: true, icon: const Icon(Icons.smartphone), label: Text(t.mobile)),
              ],
              selected: {_byPhone},
              onSelectionChanged: (v) => setState(() {
                _byPhone = v.first;
                _error = null;
              }),
            ),
            const SizedBox(height: 16),
            if (_byPhone)
              PhoneOtpForm(
                texts: PhoneOtpTexts(
                  mobile: t.mobile,
                  invalidMobile: t.invalidMobile,
                  sendCode: t.sendCode,
                  codeSentTo: t.codeSentTo,
                  code: t.code,
                  verify: t.verify,
                  useAnotherNumber: t.useAnotherNumber,
                  resend: t.resendCode,
                ),
                send: (phone) => _auth.signInWithOtp(phone: phone),
                verify: (phone, code) => _auth.verifyOTP(phone: phone, token: code, type: OtpType.sms),
                errorText: (e) => errorText(context, e),
              )
            else if (!_sent) ...[
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(labelText: t.email),
                validator: (v) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v?.trim() ?? '') ? null : t.invalidEmail,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _busy
                    ? null
                    : () {
                        if (!_form.currentState!.validate()) return;
                        _run(() async {
                          await _auth.signInWithOtp(email: _email.text.trim(), emailRedirectTo: Uri.base.origin);
                          _sent = true;
                        });
                      },
                child: Text(t.sendCode),
              ),
            ] else ...[
              Text(t.codeSentTo(_email.text.trim())),
              const SizedBox(height: 12),
              TextFormField(
                controller: _code,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: InputDecoration(labelText: t.code),
                validator: (v) => RegExp(r'^\d{6}$').hasMatch(v?.trim() ?? '') ? null : t.code,
              ),
              FilledButton(
                onPressed: _busy
                    ? null
                    : () {
                        if (!_form.currentState!.validate()) return;
                        _run(() => _auth.verifyOTP(email: _email.text.trim(), token: _code.text.trim(), type: OtpType.email));
                      },
                child: Text(t.verify),
              ),
              TextButton(onPressed: () => setState(() => _sent = false), child: Text(t.useAnotherEmail)),
            ],
          ]),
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
