import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import '../ops_session.dart';
import 'common.dart';

const adminSiteUrl = String.fromEnvironment('ADMIN_SITE_URL', defaultValue: 'https://flatapp-admin-three.vercel.app');

/// What the operator sends on WhatsApp / SMS when there is no email, or it went to spam.
String inviteMessage(AppLocalizations t, Rec i) =>
    t.ownerInviteMessage(i['name'] as String, adminSiteUrl, [i['email'], i['phone']].whereType<String>().join(' / '));

/// P1-OPS-09 (ADR-042): only invited owners can set up an organization on the owner website.
class OwnerInvitesScreen extends StatelessWidget {
  const OwnerInvitesScreen({super.key, required this.session});

  final OpsSession session;

  void _sent(BuildContext context, Rec r) {
    final t = AppLocalizations.of(context);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(r['emailSent'] == true ? t.inviteEmailSent : (r['emailError'] as String? ?? t.inviteEmailFailed)),
      duration: const Duration(seconds: 8),
    ));
  }

  Future<void> _new(BuildContext context, VoidCallback reload) async {
    final body = await showDialog<Rec>(context: context, builder: (_) => InviteDialog(session: session));
    if (body == null || !context.mounted) return;
    Rec? r;
    if (await runWrite(context, () async => r = await session.api.post('/ops/owner-invites', body))) {
      if (context.mounted) _sent(context, r!);
      reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return OpsShell(
      session: session,
      title: t.navOwnerInvites,
      subtitle: t.ownerInvitesSubtitle,
      child: Loaded<List<dynamic>>(
        load: () => session.api.getList('/ops/owner-invites'),
        builder: (context, list, reload) => ListView(padding: pagePadding, children: [
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              key: const ValueKey('newOwnerInvite'),
              icon: const Icon(Icons.person_add_alt, size: 18),
              label: Text(t.newOwnerInvite),
              onPressed: () => _new(context, reload),
            ),
          ),
          const SizedBox(height: 16),
          if (list.isEmpty) EmptyState(icon: Icons.mail_outline, message: t.noOwnerInvites),
          for (final i in list.cast<Rec>())
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                padding: const EdgeInsets.all(16),
                child: Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  SizedBox(
                    width: 380,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(i['name'] as String, style: const TextStyle(fontWeight: FontWeight.w600)),
                      SelectableText([i['email'], i['phone']].whereType<String>().join(' · ')),
                      Text(
                          '${i['planCode']}${i['validTill'] == null ? '' : ' · ${t.validTillDate(fmtDate(i['validTill']))}'} · '
                          '${t.invitedOn(fmtDate(i['createdAt']))}${i['emailSentAt'] == null ? '' : ' · ${t.emailSent}'}',
                          style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                    ]),
                  ),
                  switch (i['status']) {
                    'ACCEPTED' => StatusChip(t.inviteAccepted, ChipTone.success),
                    'REVOKED' => StatusChip(t.inviteRevoked, ChipTone.neutral),
                    _ => StatusChip(t.invitePending, ChipTone.warning),
                  },
                  if (i['status'] == 'ACCEPTED' && i['orgId'] != null)
                    TextButton(onPressed: () => context.go('/organizations/${i['orgId']}'), child: Text(i['orgName'] as String? ?? t.organization)),
                  if (i['status'] == 'PENDING') ...[
                    TextButton.icon(
                      icon: const Icon(Icons.copy, size: 16),
                      label: Text(t.copyMessage),
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: inviteMessage(t, i)));
                        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.copied)));
                      },
                    ),
                    if (i['email'] != null)
                      TextButton(
                        onPressed: () async {
                          Rec? r;
                          if (await runWrite(context, () async => r = await session.api.post('/ops/owner-invites/${i['id']}/resend', const {}))) {
                            if (context.mounted) _sent(context, r!);
                            reload();
                          }
                        },
                        child: Text(t.resendEmail),
                      ),
                    TextButton(
                      style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                      onPressed: () async {
                        final reason = await askReason(context,
                            title: t.revokeInvite, body: t.revokeInviteBody(i['name'] as String), action: t.revokeInvite);
                        if (reason == null || !context.mounted) return;
                        if (await runWrite(context, () => session.api.post('/ops/owner-invites/${i['id']}/revoke', {'reason': reason}))) reload();
                      },
                      child: Text(t.revokeInvite),
                    ),
                  ],
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}

/// Name, email and/or mobile, plan and its end date. Returns the request body, or null when cancelled.
class InviteDialog extends StatefulWidget {
  const InviteDialog({super.key, required this.session});

  final OpsSession session;

  @override
  State<InviteDialog> createState() => _InviteDialogState();
}

class _InviteDialogState extends State<InviteDialog> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(), _email = TextEditingController(), _phone = TextEditingController();
  late final _plans = widget.session.api.getList('/ops/plans');
  String _plan = 'FREE';
  DateTime? _till;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    bool noContact() => _email.text.trim().isEmpty && _phone.text.trim().isEmpty;
    return AlertDialog(
      title: Text(t.newOwnerInvite),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _form,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextFormField(
              key: const ValueKey('inviteName'),
              controller: _name,
              decoration: InputDecoration(labelText: t.ownerName),
              validator: (v) => (v ?? '').trim().isEmpty ? t.required : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const ValueKey('inviteEmail'),
              controller: _email,
              decoration: InputDecoration(labelText: t.email),
              validator: (v) {
                final s = (v ?? '').trim();
                if (s.isEmpty) return noContact() ? t.emailOrMobile : null;
                return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s) ? null : t.invalidEmail;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              key: const ValueKey('invitePhone'),
              controller: _phone,
              decoration: InputDecoration(labelText: t.mobile, prefixText: '+91 '),
              validator: (v) {
                final s = (v ?? '').trim();
                if (s.isEmpty) return noContact() ? t.emailOrMobile : null;
                return indianMobile(s) == null ? t.invalidMobile : null;
              },
            ),
            const SizedBox(height: 12),
            FutureBuilder<List<dynamic>>(
              future: _plans,
              builder: (context, s) => DropdownButtonFormField<String>(
                initialValue: _plan,
                decoration: InputDecoration(labelText: t.plan),
                items: [
                  for (final p in (s.data ?? const [{'code': 'FREE', 'name': 'Free'}]).cast<Rec>())
                    DropdownMenuItem(value: p['code'] as String, child: Text('${p['name']} (${p['code']})')),
                ],
                onChanged: (v) => setState(() => _plan = v ?? _plan),
              ),
            ),
            const SizedBox(height: 12),
            if (_plan != 'FREE')
              OutlinedButton.icon(
                icon: const Icon(Icons.event, size: 18),
                label: Text(_till == null ? t.pickValidTill : t.validTillDate(fmtDate(_till))),
                onPressed: () async {
                  final now = DateTime.now();
                  final p = await showDatePicker(
                      context: context, firstDate: now, lastDate: DateTime(now.year + 5), initialDate: _till ?? now.add(const Duration(days: 30)));
                  if (p != null) setState(() => _till = p);
                },
              ),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(t.cancel)),
        FilledButton(
          key: const ValueKey('sendInvite'),
          onPressed: () {
            if (!_form.currentState!.validate()) return;
            Navigator.pop<Rec>(context, {
              'name': _name.text.trim(),
              'email': _email.text.trim().isEmpty ? null : _email.text.trim().toLowerCase(),
              'phone': _phone.text.trim().isEmpty ? null : indianMobile(_phone.text),
              'planCode': _plan,
              'validTill': _plan == 'FREE' || _till == null ? null : isoDate(_till!),
            });
          },
          child: Text(t.sendInvite),
        ),
      ],
    );
  }
}
