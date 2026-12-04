import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import '../validators.dart';

/// P1-AUTH-04: organization + invoice details. The first-property step is added with the
/// property module (migration 0002) — see plans/task.md.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.session});

  final AppSession session;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _form = GlobalKey<FormState>();
  late final _meta = widget.session.auth.currentUser?.userMetadata ?? const {};
  late final _name = TextEditingController(text: _meta['name'] as String? ?? '');
  late final _phone = TextEditingController(
      text: (_meta['phone'] as String? ?? '').replaceFirst('+91', ''));
  final _org = TextEditingController();
  final _dueDay = TextEditingController(text: '5');
  final _invoicePrefix = TextEditingController(text: 'INV');
  final _receiptPrefix = TextEditingController(text: 'RCP');
  final _upi = TextEditingController();
  bool _busy = false;
  ApiFailure? _error;

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.session.api.post('/onboarding', {
        'name': _name.text.trim(),
        'phone': Rules.indianMobile(_phone.text),
        'organizationName': _org.text.trim(),
        'invoice': {
          'dueDay': int.parse(_dueDay.text.trim()),
          'invoicePrefix': _invoicePrefix.text.trim(),
          'receiptPrefix': _receiptPrefix.text.trim(),
          'upiId': _upi.text.trim(),
        },
      });
      await widget.session.refreshAfterOnboarding();
    } on ApiFailure catch (e) {
      if (e.code == 'ALREADY_ONBOARDED') {
        await widget.session.refreshAfterOnboarding();
      } else if (mounted) {
        setState(() => _error = e);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(TextEditingController c, String label,
      {String? hint, String? help, String? prefix, bool Function(String)? ok, String? bad, TextInputType? type}) {
    final t = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: c,
        keyboardType: type,
        decoration: InputDecoration(labelText: label, hintText: hint, helperText: help, prefixText: prefix),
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
                    Text(t.onboardingTitle, style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 8),
                    Text(t.onboardingIntro, style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 24),
                    _field(_org, t.organizationName, hint: t.organizationHint),
                    _field(_name, t.fullName),
                    _field(_phone, t.mobile,
                        hint: t.mobileHint,
                        prefix: '+91 ',
                        type: TextInputType.phone,
                        ok: (v) => Rules.indianMobile(v) != null,
                        bad: t.invalidMobile),
                    const SizedBox(height: 8),
                    Text(t.invoiceDetails, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 16),
                    _field(_dueDay, t.dueDay,
                        help: t.dueDayHelp, type: TextInputType.number, ok: Rules.dueDay, bad: t.invalidDueDay),
                    Row(children: [
                      Expanded(child: _field(_invoicePrefix, t.invoicePrefix, ok: Rules.prefix, bad: t.invalidPrefix)),
                      const SizedBox(width: 16),
                      Expanded(child: _field(_receiptPrefix, t.receiptPrefix, ok: Rules.prefix, bad: t.invalidPrefix)),
                    ]),
                    _field(_upi, t.upiId, hint: t.upiHint, ok: Rules.upi, bad: t.invalidUpi),
                    if (_error != null) ...[
                      ErrorBanner(_error!.message, traceId: _error!.traceId),
                      const SizedBox(height: 16),
                    ],
                    FilledButton(onPressed: _busy ? null : _submit, child: Text(t.finishSetup)),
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
