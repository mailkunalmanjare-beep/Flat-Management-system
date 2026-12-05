import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../resident_session.dart';
import 'widgets.dart';

/// Chosen language (P2-RNT-06); main.dart keeps it in the browser's local storage.
final appLocale = ValueNotifier<Locale?>(null);

/// "More" tab: account, flats, family, lease, documents, language, delete account.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key, required this.session});

  final ResidentSession session;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    final me = session.me;
    return ResidentShell(
      session: session,
      title: t.navMore,
      tab: 4,
      child: ListView(padding: listPadding, children: [
        Card(
          child: ListTile(
            leading: CircleAvatar(child: Text((me?.name ?? '?').characters.first.toUpperCase())),
            title: Text(me?.name ?? ''),
            subtitle: Text([me?.email, me?.phone].whereType<String>().join(' · ')),
          ),
        ),
        sectionTitle(context, t.myFlats),
        for (final f in session.flats)
          Card(
            child: ListTile(
              leading: const Icon(Icons.apartment),
              title: Text(session.flatLabel(f)),
              subtitle: Text(f['relation'] == 'PRIMARY' ? t.primaryTenant : t.familyMember),
              trailing: f['flat_id'] == session.flatId ? const Icon(Icons.check_circle, color: AppColors.primary) : null,
              onTap: () => session.selectFlat(f['flat_id'] as String),
            ),
          ),
        const SizedBox(height: 12),
        Card(
          child: Column(children: [
            ListTile(leading: const Icon(Icons.verified_user_outlined), title: Text(t.myProfile), trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/more/profile')),
            ListTile(leading: const Icon(Icons.description_outlined), title: Text(t.lease), trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/more/lease')),
            ListTile(leading: const Icon(Icons.family_restroom), title: Text(t.family), trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/more/family')),
            ListTile(leading: const Icon(Icons.folder_outlined), title: Text(t.documents), trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/more/documents')),
            ListTile(
              leading: const Icon(Icons.translate),
              title: Text(t.language),
              trailing: ValueListenableBuilder(
                valueListenable: appLocale,
                builder: (context, locale, _) => DropdownButton<String>(
                  value: locale?.languageCode ?? Localizations.localeOf(context).languageCode,
                  underline: const SizedBox(),
                  items: const [
                    DropdownMenuItem(value: 'en', child: Text('English')),
                    DropdownMenuItem(value: 'hi', child: Text('हिन्दी')),
                    DropdownMenuItem(value: 'mr', child: Text('मराठी')),
                  ],
                  onChanged: (v) => appLocale.value = Locale(v!),
                ),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        Card(
          child: Column(children: [
            ListTile(leading: const Icon(Icons.logout), title: Text(t.signOut), onTap: session.signOut),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: AppColors.danger),
              title: Text(t.deleteAccount, style: const TextStyle(color: AppColors.danger)),
              onTap: () => formDialog(
                context,
                title: t.deleteAccount,
                saveLabel: t.delete,
                children: [Text(t.deleteConfirm)],
                onSave: () async {
                  final ok = await runWrite(context, () => session.api.post('/resident/delete-account', const {}));
                  if (ok) await session.signOut();
                  return ok;
                },
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// P2-RES-04: the main tenant adds family members, who then sign in with that email or phone.
class FamilyScreen extends StatelessWidget {
  const FamilyScreen({super.key, required this.session});

  final ResidentSession session;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    return ResidentShell(
      session: session,
      title: t.family,
      fab: session.isPrimary
          ? FloatingActionButton.extended(onPressed: () => _add(context), icon: const Icon(Icons.person_add_alt), label: Text(t.addFamily))
          : null,
      child: Loaded(
        key: ValueKey(session.flatId),
        load: () async => (await db.from('resident_invites').select('id, name, family_relation, email, phone, accepted_at, revoked_at')
                .eq('flat_id', session.flatId!).isFilter('revoked_at', null).order('created_at'))
            .cast<Rec>(),
        builder: (context, list, reload) => ListView(padding: listPadding, children: [
          if (!session.isPrimary) Text(t.familyOnlyPrimary, style: const TextStyle(color: AppColors.textMuted)),
          if (list.isEmpty) EmptyState(icon: Icons.family_restroom, message: t.familyEmpty),
          for (final f in list)
            Card(
              child: ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text('${f['name']}${f['family_relation'] == null ? '' : ' · ${f['family_relation']}'}'),
                subtitle: Text([f['email'], f['phone']].whereType<String>().join(' · ')),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  StatusChip(f['accepted_at'] == null ? t.invitePending : t.joined, f['accepted_at'] == null ? ChipTone.warning : ChipTone.success),
                  if (session.isPrimary)
                    IconButton(
                      tooltip: t.remove,
                      icon: const Icon(Icons.close),
                      onPressed: () async {
                        if (await runWrite(context, () => session.api.delete('/resident/family/${f['id']}'))) reload();
                      },
                    ),
                ]),
              ),
            ),
        ]),
      ),
    );
  }

  Future<void> _add(BuildContext context) {
    final t = l10n(context);
    final name = TextEditingController(), relation = TextEditingController(), email = TextEditingController(), phone = TextEditingController();
    return formDialog(
      context,
      title: t.addFamily,
      saveLabel: t.send,
      children: [
        field(name, t.name, validator: (v) => (v ?? '').trim().isEmpty ? t.required : null),
        field(relation, t.relation),
        field(email, t.email, type: TextInputType.emailAddress),
        field(phone, t.mobile, type: TextInputType.phone, validator: (v) {
          final p = (v ?? '').trim();
          if (p.isEmpty) return email.text.trim().isEmpty ? t.emailOrPhone : null;
          return RegExp(r'^[6-9]\d{9}$').hasMatch(p) ? null : t.invalidMobile;
        }),
      ],
      onSave: () async {
        final ok = await runWrite(context, () => session.api.post('/resident/family', {
              'flatId': session.flatId,
              'name': name.text.trim(),
              'relation': relation.text.trim(),
              'email': email.text.trim().isEmpty ? null : email.text.trim(),
              'phone': phone.text.trim().isEmpty ? null : '+91${phone.text.trim()}',
            }));
        if (ok && context.mounted) {
          toast(context, t.familyInvited);
          context.pushReplacement('/more/family');
        }
        return ok;
      },
    );
  }
}

/// P2-RNT-05: lease dates, rent, deposit; request renewal or give notice to vacate.
class LeaseScreen extends StatelessWidget {
  const LeaseScreen({super.key, required this.session});

  final ResidentSession session;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    return ResidentShell(
      session: session,
      title: t.lease,
      child: Loaded(
        load: () async {
          final r = await Future.wait([
            db.from('leases').select('start_date, end_date, monthly_rent, deposit_amount').eq('occupant_id', session.occupantId!)
                .eq('status', 'ACTIVE').maybeSingle(),
            db.from('lease_requests').select('type, requested_date, status, decision_note').eq('flat_id', session.flatId!)
                .order('created_at', ascending: false).limit(10),
          ]);
          return (r[0] as Rec?, (r[1] as List).cast<Rec>());
        },
        builder: (context, data, reload) {
          final (lease, requests) = data;
          if (lease == null) return EmptyState(icon: Icons.description_outlined, message: t.noLease);
          Widget row(String k, String v) => ListTile(dense: true, title: Text(k), trailing: Text(v, style: Theme.of(context).textTheme.titleSmall));
          return ListView(padding: listPadding, children: [
            Card(
              child: Column(children: [
                row(t.leaseStart, fmtDate(lease['start_date'])),
                row(t.leaseEnd, lease['end_date'] == null ? t.noEndDate : fmtDate(lease['end_date'])),
                row(t.monthlyRent, inr(lease['monthly_rent'])),
                row(t.deposit, inr(lease['deposit_amount'])),
              ]),
            ),
            const SizedBox(height: 16),
            FilledButton.tonalIcon(icon: const Icon(Icons.autorenew), label: Text(t.requestRenewal),
                onPressed: () => _request(context, 'RENEW', t.newEndDate, reload)),
            const SizedBox(height: 8),
            OutlinedButton.icon(icon: const Icon(Icons.logout), label: Text(t.giveNotice),
                onPressed: () => _request(context, 'VACATE', t.moveOutDate, reload)),
            if (requests.isNotEmpty) sectionTitle(context, t.yourRequests),
            for (final r in requests)
              Card(
                child: ListTile(
                  title: Text(t.leaseRequest(r['type'] as String, fmtDate(r['requested_date']), r['status'] as String)),
                  subtitle: r['decision_note'] == null ? null : Text(r['decision_note'] as String),
                ),
              ),
          ]);
        },
      ),
    );
  }

  Future<void> _request(BuildContext context, String type, String dateLabel, VoidCallback reload) async {
    final t = l10n(context);
    final note = TextEditingController();
    final date = await showDatePicker(
      context: context,
      helpText: dateLabel,
      firstDate: DateTime.now().add(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 1100)),
    );
    if (date == null || !context.mounted) return;
    await formDialog(
      context,
      title: '${type == 'RENEW' ? t.requestRenewal : t.giveNotice} · ${fmtDate(date)}',
      saveLabel: t.send,
      children: [field(note, t.noteOptional, maxLines: 3)],
      onSave: () async {
        final ok = await runWrite(context, () => session.api.post('/resident/lease-requests',
            {'flatId': session.flatId, 'type': type, 'requestedDate': isoDate(date), 'note': note.text.trim()}));
        if (ok && context.mounted) toast(context, t.requestSent);
        return ok;
      },
    );
    reload();
  }
}

/// P2-RNT-04: agreement and other documents; upload own ID / police verification for review.
class DocumentsScreen extends StatelessWidget {
  const DocumentsScreen({super.key, required this.session});

  final ResidentSession session;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    return ResidentShell(
      session: session,
      title: t.documents,
      child: Loaded(
        load: () async => (await db.from('occupant_documents').select('id, doc_type, file_key, file_name, status, created_at')
                .eq('occupant_id', session.occupantId!).order('created_at', ascending: false))
            .cast<Rec>(),
        builder: (context, docs, reload) => ListView(padding: listPadding, children: [
          FilledButton.icon(
            icon: const Icon(Icons.upload_file),
            label: Text(t.uploadDocument),
            onPressed: () => _upload(context, reload),
          ),
          const SizedBox(height: 12),
          if (docs.isEmpty) EmptyState(icon: Icons.folder_outlined, message: t.noDocuments),
          for (final d in docs)
            Card(
              child: ListTile(
                leading: const Icon(Icons.insert_drive_file_outlined),
                title: Text(t.docType(d['doc_type'] as String)),
                subtitle: Text('${d['file_name'] ?? ''} · ${fmtDate(d['created_at'])}'),
                trailing: StatusChip(t.docStatus(d['status'] as String), switch (d['status']) {
                  'APPROVED' => ChipTone.success,
                  'REJECTED' => ChipTone.danger,
                  _ => ChipTone.warning,
                }),
                onTap: () => openStored(context, session.api, d['file_key'] as String),
              ),
            ),
        ]),
      ),
    );
  }

  Future<void> _upload(BuildContext context, VoidCallback reload) async {
    final t = l10n(context);
    var type = 'ID_PROOF';
    ({String key, String name})? file;
    await formDialog(
      context,
      title: t.uploadDocument,
      saveLabel: t.submit,
      children: [
        StatefulBuilder(
          builder: (c, set) => Column(children: [
            DropdownButtonFormField<String>(
              initialValue: type,
              items: [for (final d in const ['ID_PROOF', 'POLICE_VERIFICATION', 'OTHER']) DropdownMenuItem(value: d, child: Text(t.docType(d)))],
              onChanged: (v) => type = v!,
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.attach_file),
              label: Text(file?.name ?? t.uploadDocument),
              onPressed: () async {
                final f = await pickAndUpload(context, session.api, 'documents');
                if (f != null) set(() => file = f);
              },
            ),
          ]),
        ),
      ],
      onSave: () async {
        if (file == null) return false;
        return runWrite(context, () => session.api.post('/resident/documents',
            {'flatId': session.flatId, 'docType': type, 'fileKey': file!.key, 'fileName': file!.name}));
      },
    );
    reload();
  }
}
