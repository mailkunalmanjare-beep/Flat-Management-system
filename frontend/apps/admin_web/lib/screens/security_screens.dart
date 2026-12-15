import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import 'common.dart';
import 'shell.dart';

String? _codeError(BuildContext context, String? v) =>
    RegExp(r'^\d{6}$').hasMatch((v ?? '').trim()) ? null : AppLocalizations.of(context).codeRule;

/// P1-AUTH-06 login step: enter the 6-digit code from the authenticator app.
class MfaScreen extends StatefulWidget {
  const MfaScreen({super.key, required this.session});

  final AppSession session;

  @override
  State<MfaScreen> createState() => _MfaScreenState();
}

class _MfaScreenState extends State<MfaScreen> {
  final _form = GlobalKey<FormState>();
  final _code = TextEditingController();
  String? _error;
  bool _busy = false;

  Future<void> _verify() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final mfa = widget.session.auth.mfa;
      final factor = (await mfa.listFactors()).totp.first;
      await mfa.challengeAndVerify(factorId: factor.id, code: _code.text.trim());
      // mfaChallengeVerified → session reloads → router leaves this page
    } on AuthException catch (e) {
      setState(() {
        _busy = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AuthLayout(
      productName: productName,
      tagline: t.tagline,
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(t.mfaTitle, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(t.mfaBody),
          const SizedBox(height: 16),
          TextFormField(
            controller: _code,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: t.mfaCode),
            validator: (v) => _codeError(context, v),
            onFieldSubmitted: (_) => _verify(),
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

/// P1-AUTH-06 set up / remove the authenticator (optional for owners, required for Super Admin).
class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key, required this.session});

  final AppSession session;

  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen> {
  late Future<List<dynamic>> Function() _load = _factors;

  Future<List<dynamic>> _factors() async => (await widget.session.auth.mfa.listFactors()).totp;

  void _reload() => setState(() => _load = () => _factors());

  Future<void> _enroll() async {
    final t = AppLocalizations.of(context);
    final mfa = widget.session.auth.mfa;
    final AuthMFAEnrollResponse res;
    try {
      res = await mfa.enroll(factorType: FactorType.totp, issuer: productName, friendlyName: 'Authenticator ${DateTime.now().millisecondsSinceEpoch}');
    } on AuthException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      return;
    }
    if (!mounted) return;
    final code = TextEditingController();
    String? error;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: Text(t.mfaSetupTitle),
          content: SizedBox(
            width: 440,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.mfaSetupBody),
              const SizedBox(height: 12),
              Text(t.mfaSecret, style: Theme.of(context).textTheme.bodySmall),
              SelectableText(res.totp!.secret, style: const TextStyle(fontFamily: 'monospace', fontSize: 16, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Text(t.mfaUri, style: Theme.of(context).textTheme.bodySmall),
              SelectableText(res.totp!.uri, style: const TextStyle(fontSize: 11)),
              const SizedBox(height: 12),
              TextField(controller: code, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: t.mfaCode)),
              if (error != null) ...[const SizedBox(height: 8), ErrorBanner(error!)],
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t.cancel)),
            FilledButton(
              onPressed: () async {
                if (_codeError(context, code.text) != null) return set(() => error = t.codeRule);
                try {
                  await mfa.challengeAndVerify(factorId: res.id, code: code.text.trim());
                  if (c.mounted) Navigator.pop(c, true);
                } on AuthException catch (e) {
                  set(() => error = e.message);
                }
              },
              child: Text(t.verify),
            ),
          ],
        ),
      ),
    );
    if (ok != true) await mfa.unenroll(res.id).catchError((_) => AuthMFAUnenrollResponse(id: res.id)); // drop the half-made factor
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final superAdmin = widget.session.me?.role == 'SUPER_ADMIN';
    return AdminShell(
      session: widget.session,
      title: t.security,
      child: Loaded<List<dynamic>>(
        load: _load,
        builder: (context, factors, reload) {
          final verified = factors.where((f) => f.status == FactorStatus.verified).toList();
          return ListView(padding: pagePadding, children: [
            AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t.mfaHeading, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Text(superAdmin ? t.mfaRequiredSuperAdmin : t.mfaOptional),
                const SizedBox(height: 16),
                if (verified.isEmpty)
                  primary(t.mfaEnable, Icons.lock_outline, _enroll)
                else ...[
                  StatusChip(t.mfaOn, ChipTone.success),
                  const SizedBox(height: 12),
                  for (final f in verified)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const IconTile(Icons.phonelink_lock_outlined),
                      title: Text(f.friendlyName ?? t.mfaHeading),
                      subtitle: Text(fmtDateTime(f.createdAt)),
                      trailing: superAdmin
                          ? null
                          : TextButton(
                              onPressed: () async {
                                if (!await confirm(context, t.mfaRemoveConfirm, t.remove)) return;
                                try {
                                  await widget.session.auth.mfa.unenroll(f.id);
                                } on AuthException catch (e) {
                                  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
                                }
                                _reload();
                              },
                              child: Text(t.remove),
                            ),
                    ),
                ],
              ]),
            ),
          ]);
        },
      ),
    );
  }
}
