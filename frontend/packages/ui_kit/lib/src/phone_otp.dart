import 'package:flutter/material.dart';

import 'theme.dart';
import 'card.dart';

/// "98765 43210", "+91 98765-43210", "09876543210" → "+919876543210" (E.164, Indian mobile); null when not valid.
String? indianMobile(String input) {
  var d = input.replaceAll(RegExp(r'[\s()-]'), '');
  if (d.startsWith('+91')) {
    d = d.substring(3);
  } else if (d.length == 12 && d.startsWith('91')) {
    d = d.substring(2);
  } else if (d.length == 11 && d.startsWith('0')) {
    d = d.substring(1);
  }
  return RegExp(r'^[6-9]\d{9}$').hasMatch(d) ? '+91$d' : null;
}

/// Texts for [PhoneOtpForm], from the app's ARB file.
class PhoneOtpTexts {
  const PhoneOtpTexts({
    required this.mobile,
    required this.invalidMobile,
    required this.sendCode,
    required this.codeSentTo,
    required this.code,
    required this.verify,
    required this.useAnotherNumber,
    required this.resend,
  });

  final String mobile, invalidMobile, sendCode, code, verify, useAnotherNumber, resend;
  final String Function(String phone) codeSentTo;
}

/// Phone sign-in (ADR-031): Supabase Auth makes and checks the code; our API only delivers the SMS.
/// [send] and [verify] are the app's Supabase calls; errors they throw are shown with [errorText].
class PhoneOtpForm extends StatefulWidget {
  const PhoneOtpForm({super.key, required this.texts, required this.send, required this.verify, required this.errorText});

  final PhoneOtpTexts texts;
  final Future<void> Function(String e164) send;
  final Future<void> Function(String e164, String code) verify;
  final String Function(Object error) errorText;

  @override
  State<PhoneOtpForm> createState() => _PhoneOtpFormState();
}

class _PhoneOtpFormState extends State<PhoneOtpForm> {
  final _form = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _code = TextEditingController();
  String? _sentTo, _error;
  bool _busy = false;

  Future<void> _run(Future<void> Function() action) async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (e) {
      _error = widget.errorText(e);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _send() => _run(() async {
        final p = indianMobile(_phone.text)!;
        await widget.send(p);
        _sentTo = p;
        _code.clear();
      });

  @override
  Widget build(BuildContext context) {
    final t = widget.texts;
    return Form(
      key: _form,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        if (_error != null) ...[ErrorBanner(_error!), const SizedBox(height: 12)],
        if (_sentTo == null) ...[
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            autofillHints: const [AutofillHints.telephoneNumber],
            decoration: InputDecoration(labelText: t.mobile, prefixText: '+91 '),
            validator: (v) => indianMobile(v ?? '') == null ? t.invalidMobile : null,
            onFieldSubmitted: (_) => _busy ? null : _send(),
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: _busy ? null : _send, child: Text(t.sendCode)),
        ] else ...[
          Text(t.codeSentTo(_sentTo!)),
          const SizedBox(height: 12),
          TextFormField(
            controller: _code,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            maxLength: 6,
            decoration: InputDecoration(labelText: t.code),
            validator: (v) => RegExp(r'^\d{6}$').hasMatch(v?.trim() ?? '') ? null : t.code,
          ),
          FilledButton(
            onPressed: _busy ? null : () => _run(() => widget.verify(_sentTo!, _code.text.trim())),
            child: Text(t.verify),
          ),
          Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: [
            TextButton(onPressed: _busy ? null : _send, child: Text(t.resend)),
            const Text('·', style: TextStyle(color: AppColors.textMuted)),
            TextButton(onPressed: _busy ? null : () => setState(() => _sentTo = null), child: Text(t.useAnotherNumber)),
          ]),
        ],
      ]),
    );
  }
}
