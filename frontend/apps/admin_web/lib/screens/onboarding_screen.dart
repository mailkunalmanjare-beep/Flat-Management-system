import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import '../validators.dart';

/// P1-AUTH-04: organization name, owner name and mobile. Invoice settings (due day, prefixes, UPI) are not asked
/// here: the organization starts with defaults and the owner edits them in Settings → Billing.
/// P1-OPS-09 (ADR-042): only a login the operator invited gets the form; anyone else sees "by invitation only".
/// Someone who came from the invite email also chooses a password for next time.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.session});

  final AppSession session;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _form = GlobalKey<FormState>();
  late final _meta = widget.session.auth.currentUser?.userMetadata ?? const {};
  late final _invite = widget.session.me?.invite;
  late final _name = TextEditingController(
    text: _meta['name'] as String? ?? _meta['full_name'] as String? ?? _invite?['name'] as String? ?? '',
  );
  // came from the invite email: signed in by the link, no password yet
  late final _needsPassword = widget.session.auth.currentUser?.invitedAt != null;
  final _password = TextEditingController();
  late final _phone = TextEditingController(text: (_meta['phone'] as String? ?? '').replaceFirst('+91', ''));
  final _org = TextEditingController();
  bool _busy = false;
  ApiFailure? _error;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_needsPassword) await widget.session.setNewPassword(_password.text);
      await widget.session.api.post('/onboarding', {
        'name': _name.text.trim(),
        'phone': Rules.indianMobile(_phone.text),
        'organizationName': _org.text.trim(),
      });
      await widget.session.refreshAfterOnboarding();
    } on ApiFailure catch (e) {
      if (e.code == 'ALREADY_ONBOARDED') {
        await widget.session.refreshAfterOnboarding();
      } else if (e.code == 'INVITE_REQUIRED') {
        await widget.session.reload(); // invite revoked meanwhile: show "by invitation only"
      } else if (mounted) {
        setState(() => _error = e);
      }
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = ApiFailure('AUTH', e.message));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(
    TextEditingController c,
    String label, {
    String? hint,
    String? prefix,
    bool Function(String)? ok,
    String? bad,
    TextInputType? type,
  }) {
    final t = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: c,
        keyboardType: type,
        decoration: InputDecoration(labelText: label, hintText: hint, prefixText: prefix),
        validator: (v) {
          final value = v ?? '';
          if (ok == null) return value.trim().isEmpty ? t.required : null;
          return ok(value) ? null : bad;
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: AppCard(
              padding: const EdgeInsets.all(32),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_invite == null) ...[
                      Text(t.inviteOnlyTitle, key: const ValueKey('inviteOnly'), style: Theme.of(context).textTheme.headlineSmall),
                      const SizedBox(height: 8),
                      Text(t.inviteOnlyBody(productName)),
                    ] else ...[
                      Text(t.onboardingTitle, style: Theme.of(context).textTheme.headlineSmall),
                      const SizedBox(height: 8),
                      Text(t.onboardingIntro, style: Theme.of(context).textTheme.bodySmall),
                      const SizedBox(height: 24),
                      _field(_org, t.organizationName, hint: t.organizationHint),
                      _field(_name, t.fullName),
                      _field(
                        _phone,
                        t.mobile,
                        hint: t.mobileHint,
                        prefix: '+91 ',
                        type: TextInputType.phone,
                        ok: (v) => Rules.indianMobile(v) != null,
                        bad: t.invalidMobile,
                      ),
                      if (_needsPassword)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: TextFormField(
                            key: const ValueKey('choosePassword'),
                            controller: _password,
                            obscureText: true,
                            decoration: InputDecoration(labelText: t.choosePassword, helperText: t.passwordRule),
                            validator: (v) => Rules.password(v ?? '') ? null : t.passwordRule,
                          ),
                        ),
                      const SizedBox(height: 8),
                      if (_error != null) ...[ErrorBanner(_error!.message, traceId: _error!.traceId), const SizedBox(height: 16)],
                      FilledButton(onPressed: _busy ? null : _submit, child: Text(t.finishSetup)),
                    ],
                    const SizedBox(height: 16),
                    // Someone who signed in earlier lands here on their next visit: show who, and a way out.
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          t.signedInAs(widget.session.auth.currentUser?.email ?? widget.session.auth.currentUser?.phone ?? ''),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        TextButton(
                          key: const ValueKey('useAnotherAccount'),
                          onPressed: _busy ? null : widget.session.signOut,
                          child: Text(t.useAnotherAccount),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
