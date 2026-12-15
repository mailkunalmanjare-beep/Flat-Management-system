import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:ui_kit/web_io.dart';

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
      tab: 5,
      child: ListView(padding: listPadding, children: [
        Card(
          child: ListTile(
            leading: CircleAvatar(child: Text((me?.name ?? '?').characters.first.toUpperCase())),
            title: Text(me?.name ?? ''),
            subtitle: Text([me?.email, me?.phone].whereType<String>().join(isPhone(context) ? '\n' : ' · ')),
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
        // the menu's "Your owner" card is not there on phones
        if (isPhone(context))
          FutureBuilder<Rec?>(
            future: session.owner(),
            builder: (context, o) {
              final owner = o.data;
              if (owner == null) return const SizedBox();
              final phone = owner['phone'] as String?;
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                sectionTitle(context, t.yourOwner),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.person_outline),
                    title: Text((owner['name'] ?? owner['organization'] ?? t.owner) as String),
                    subtitle: Text([if (owner['name'] != null) owner['organization'], if (phone != null) phoneLabel(phone)].whereType<String>().join(' · ')),
                    trailing: phone == null ? null : const Icon(Icons.call_outlined, color: AppColors.primary),
                    onTap: phone == null ? null : () => openUrl('tel:$phone', sameTab: true),
                  ),
                ),
              ]);
            },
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
            if (session.isPrimary)
              ListTile(leading: const Icon(Icons.local_police_outlined), title: Text(t.policeVerification), trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/more/police')),
            if (session.isPrimary)
              ListTile(
                leading: Badge(isLabelVisible: session.agreementDue, child: const Icon(Icons.description_outlined)),
                title: Text(t.rentAgreement),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/more/agreement'),
              ),
            ListTile(
              leading: const Icon(Icons.translate),
              title: Text(t.language),
              trailing: ValueListenableBuilder(
                valueListenable: appLocale,
                builder: (context, locale, _) => DropdownButton<String>(
                  value: locale?.languageCode ?? Localizations.localeOf(context).languageCode,
                  underline: const SizedBox(),
                  style: Theme.of(context).textTheme.bodyLarge,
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

/// P2-RES-04 / ADR-033: the main tenant adds family members, who sign in with their name and mobile (ADR-034).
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
        load: () async => (await db.from('resident_invites').select('id, name, family_relation, phone, accepted_at, revoked_at')
                .eq('flat_id', session.flatId!).isFilter('revoked_at', null).order('created_at'))
            .cast<Rec>(),
        builder: (context, list, reload) => ListView(padding: listPadding, children: [
          if (!session.isPrimary) Text(t.familyOnlyPrimary, style: const TextStyle(color: AppColors.textMuted)),
          if (list.isEmpty) EmptyState(icon: Icons.family_restroom, message: t.familyEmpty),
          for (final f in list)
            Card(
              child: StatusTile(
                leading: const Icon(Icons.person_outline),
                title: Text('${f['name']}${f['family_relation'] == null ? '' : ' · ${f['family_relation']}'}'),
                subtitle: f['phone'] as String?,
                status: StatusChip(f['accepted_at'] == null ? t.invitePending : t.joined, f['accepted_at'] == null ? ChipTone.warning : ChipTone.success),
                action: session.isPrimary
                    ? IconButton(
                        tooltip: t.remove,
                        icon: const Icon(Icons.close),
                        onPressed: () async {
                          if (await runWrite(context, () => session.api.delete('/resident/family/${f['id']}'))) reload();
                        },
                      )
                    : null,
              ),
            ),
        ]),
      ),
    );
  }

  Future<void> _add(BuildContext context) async {
    final t = l10n(context);
    final name = TextEditingController(), relation = TextEditingController(), phone = TextEditingController();
    String who() => name.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    String mobile() => '+91${phone.text.replaceAll(RegExp(r'\s'), '')}';
    Rec? made;
    await formDialog(
      context,
      title: t.addFamily,
      saveLabel: t.send,
      children: [
        field(name, t.fullName, validator: (v) => (v ?? '').trim().isEmpty ? t.required : null),
        field(relation, t.relation),
        field(phone, t.mobile, type: TextInputType.phone,
            validator: (v) => RegExp(r'^[6-9]\d{9}$').hasMatch((v ?? '').replaceAll(RegExp(r'\s'), '')) ? null : t.invalidMobile),
      ],
      onSave: () => runWrite(context, () async {
        made = await session.api.post('/resident/family', {
          'flatId': session.flatId,
          'name': who(),
          'relation': relation.text.trim(),
          'phone': mobile(),
        });
      }),
    );
    if (made == null || !context.mounted) return;
    await _signInDetails(context, who(), mobile(), made!);
    if (context.mounted) context.pushReplacement('/more/family');
  }

  /// The new member's sign-in details, to share.
  Future<void> _signInDetails(BuildContext context, String name, String phone, Rec invite) {
    final t = l10n(context);
    final message = t.familyMessage(invite['appUrl'] as String? ?? '', name, phone);
    return showDialog<void>(
      context: context,
      useSafeArea: false,
      builder: (c) => AppDialog(
        icon: const Icon(Icons.check_circle, color: AppColors.success, size: 40),
        title: t.familyPinTitle(name),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t.familyInvited),
          const SizedBox(height: 12),
          SelectableText('${t.fullName}: $name\n${t.mobile}: $phone'),
        ]),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.copy),
            label: Text(t.copyDetails),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: message));
              toast(context, t.copied);
            },
          ),
          FilledButton.icon(
            icon: const Icon(Icons.chat_outlined),
            label: const Text('WhatsApp'),
            onPressed: () => openUrl('https://wa.me/${phone.replaceAll('+', '')}?text=${Uri.encodeComponent(message)}'),
          ),
        ],
      ),
    );
  }
}

/// P2-RNT-05: lease dates, rent, deposit; request renewal or give notice to vacate.
int _months(DateTime a, DateTime b) => (b.year - a.year) * 12 + b.month - a.month;

class LeaseScreen extends StatelessWidget {
  const LeaseScreen({super.key, required this.session});

  final ResidentSession session;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    num maintenance = 0;
    Rec? agreement;
    return Loaded(
      key: ValueKey(session.flatId),
      page: (session, t.myLease),
      load: () async {
        final r = await Future.wait([
          db
              .from('leases')
              .select('start_date, end_date, monthly_rent, deposit_amount, due_day, grace_days, rent_increase_pct, deposits(received, refunded)')
              .eq('occupant_id', session.occupantId!)
              .eq('status', 'ACTIVE')
              .maybeSingle(),
          db
              .from('lease_requests')
              .select('type, requested_date, status, decision_note')
              .eq('flat_id', session.flatId!)
              .order('created_at', ascending: false)
              .limit(10),
          // maintenance on the latest monthly bill, and the signed agreement if the owner uploaded one
          db
              .from('invoices')
              .select('invoice_items(charge_type, amount)')
              .eq('occupant_id', session.occupantId!)
              .neq('kind', 'ADHOC')
              .neq('status', 'CANCELLED')
              .order('due_date', ascending: false)
              .limit(1),
          db
              .from('occupant_documents')
              .select('file_key, file_name')
              .eq('occupant_id', session.occupantId!)
              .eq('doc_type', 'AGREEMENT')
              .isFilter('deleted_at', null)
              .order('created_at', ascending: false)
              .limit(1),
        ]);
        final items = (r[2] as List).isEmpty ? const [] : ((r[2] as List).first['invoice_items'] as List? ?? const []);
        maintenance = items.where((x) => x['charge_type'] == 'MAINTENANCE').fold<num>(0, (s, x) => s + num2(x['amount']));
        agreement = (r[3] as List).isEmpty ? null : (r[3] as List).first as Rec;
        return (r[0] as Rec?, (r[1] as List).cast<Rec>());
      },
      builder: (context, data, reload) {
        final (lease, requests) = data;
        final flat = session.flatLabel(session.flat);
        if (lease == null) {
          return ResidentShell(session: session, title: t.myLease, subtitle: flat, child: EmptyState(icon: Icons.description_outlined, message: t.noLease));
        }
        final start = DateTime.parse(lease['start_date'] as String);
        final end = lease['end_date'] == null ? null : DateTime.parse(lease['end_date'] as String);
        final now = DateTime.now();
        final dep = lease['deposits'];
        final deposit = dep is List ? (dep.isEmpty ? null : dep.first as Rec) : dep as Rec?;
        final held = deposit == null ? null : num2(deposit['received']) - num2(deposit['refunded']);

        final dates = TextStyle(color: Colors.white, fontSize: isPhone(context) ? 17 : 22, fontWeight: FontWeight.w600);
        final period = AppCard(
          hero: true,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text(t.leasePeriod, style: const TextStyle(color: Colors.white, fontSize: 14))),
              StatusChip(t.active, ChipTone.success),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: Text(fmtDate(start), style: dates)),
              Text(end == null ? t.noEndDate : fmtDate(end), style: dates),
            ]),
            if (end != null) ...[
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: (now.difference(start).inDays / end.difference(start).inDays).clamp(0.0, 1.0),
                  minHeight: 8,
                  color: Colors.white,
                  backgroundColor: Colors.white30,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                  '${t.monthsOf(_months(start, now).clamp(0, _months(start, end.add(const Duration(days: 1)))), _months(start, end.add(const Duration(days: 1))))} · '
                  '${t.daysLeft(end.difference(now).inDays.clamp(0, 99999))}',
                  style: const TextStyle(color: Colors.white, fontSize: 13)),
            ],
          ]),
        );
        Widget term(String k, String v) => Container(
              padding: const EdgeInsets.symmetric(vertical: 14),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border))),
              child: Row(children: [
                Expanded(child: Text(k, style: const TextStyle(fontSize: 12, color: AppColors.textMuted))),
                Text(v, style: const TextStyle(fontWeight: FontWeight.w500)),
              ]),
            );
        final terms = [
          term(t.monthlyRent, inr(lease['monthly_rent'])),
          term(t.maintenance, maintenance > 0 ? t.perMonth(inr(maintenance)) : '—'),
          term(t.securityDeposit, held == null ? inr(lease['deposit_amount']) : '${inr(held)} · ${t.held.toLowerCase()}'),
          term(t.rentDueOn, lease['due_day'] == null ? '—' : t.everyMonth(ordinal(lease['due_day'] as int))),
          term(t.gracePeriod, t.daysCount((lease['grace_days'] as int?) ?? 0)),
          term(t.yearlyIncrease, num2(lease['rent_increase_pct']) > 0 ? t.onRenewal('${num2(lease['rent_increase_pct'])}') : '—'),
          term(t.leaseStart, fmtDate(start)),
        ];
        final termsCard = AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t.terms, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            LayoutBuilder(
              builder: (context, box) => box.maxWidth >= 520
                  ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(child: Column(children: [for (var i = 0; i < terms.length; i += 2) terms[i]])),
                      const SizedBox(width: 24),
                      Expanded(child: Column(children: [for (var i = 1; i < terms.length; i += 2) terms[i]])),
                    ])
                  : Column(children: terms),
            ),
          ]),
        );
        Widget person(String name, String role, {bool dark = false}) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(children: [
                Initials(name, size: 42, tone: dark ? ChipTone.neutral : ChipTone.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(name, style: const TextStyle(fontWeight: FontWeight.w500)),
                    Text(role, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                  ]),
                ),
              ]),
            );
        final people = AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t.peopleOnLease, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            person(session.me?.name ?? session.signedInAs, session.isPrimary ? t.primaryTenant : t.familyMember),
            const Divider(height: 1),
            FutureBuilder<Rec?>(
              future: session.owner(),
              builder: (_, o) => person(
                (o.data?['name'] ?? o.data?['organization'] ?? t.owner) as String,
                o.data?['name'] == null ? t.owner : '${t.owner} · ${o.data!['organization']}',
                dark: true,
              ),
            ),
          ]),
        );
        final moving = AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t.movingOut, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(t.movingOutBody, style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
            const SizedBox(height: 14),
            OutlinedButton(
              style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger, side: const BorderSide(color: AppColors.danger)),
              onPressed: session.isPrimary ? () => _request(context, 'VACATE', t.moveOutDate, reload) : null,
              child: Text(t.giveNotice),
            ),
          ]),
        );
        final history = [
          if (requests.isNotEmpty) sectionTitle(context, t.yourRequests),
          for (final r in requests)
            Card(
              child: ListTile(
                title: Text(t.leaseRequest(r['type'] as String, fmtDate(r['requested_date']), r['status'] as String)),
                subtitle: r['decision_note'] == null ? null : Text(r['decision_note'] as String),
              ),
            ),
        ];
        return ResidentShell(
          session: session,
          title: t.myLease,
          subtitle: flat,
          wide: true,
          actions: [
            if (agreement != null)
              OutlinedButton.icon(
                icon: const Icon(Icons.download_outlined, size: 18),
                label: Text(t.rentAgreement),
                onPressed: () => openStored(context, session.api, agreement!['file_key'] as String),
              ),
            if (session.isPrimary)
              FilledButton(onPressed: () => _request(context, 'RENEW', t.newEndDate, reload), child: Text(t.requestRenewal)),
          ],
          child: LayoutBuilder(
            builder: (context, box) => ListView(padding: panelPaddingOf(context), children: [
              if (box.maxWidth >= 1000)
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(flex: 3, child: Column(children: [period, const SizedBox(height: 16), termsCard, ...history])),
                  const SizedBox(width: 20),
                  Expanded(flex: 2, child: Column(children: [people, const SizedBox(height: 16), moving])),
                ])
              else ...[period, const SizedBox(height: 16), termsCard, const SizedBox(height: 16), people, const SizedBox(height: 16), moving, ...history],
            ]),
          ),
        );
      },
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

/// P2-RNT-04: agreement and other documents; upload own ID for review (police verification: its own page, ADR-043).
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
        cacheKey: 'documents:${session.occupantId}',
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
              child: StatusTile(
                leading: const Icon(Icons.insert_drive_file_outlined),
                title: Text(t.docType(d['doc_type'] as String)),
                subtitle: '${d['file_name'] ?? ''} · ${fmtDate(d['created_at'])}',
                status: StatusChip(t.docStatus(d['status'] as String), switch (d['status']) {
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
              style: Theme.of(context).textTheme.bodyLarge,
              items: [for (final d in const ['ID_PROOF', 'OTHER']) DropdownMenuItem(value: d, child: Text(t.docType(d)))],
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
