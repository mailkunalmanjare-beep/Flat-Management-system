import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import 'common.dart';
import 'occupant_dialogs.dart';
import 'shell.dart';

/// Phase 2 admin additions: resident invites (P2-ADM-01, P2-RES-01/05), lease request inbox (P2-ADM-02),
/// document review (P2-ADM-03). Lists read the Data API; actions call Spring.
class ResidentsScreen extends StatelessWidget {
  const ResidentsScreen({super.key, required this.session});

  final AppSession session;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return DefaultTabController(
      length: 3,
      child: AdminShell(
        session: session,
        title: t.navResidents,
        child: Column(children: [
          TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [
            Tab(text: t.tabInvites),
            Tab(text: t.tabLeaseRequests),
            Tab(text: t.tabDocReview),
          ]),
          Expanded(
            child: TabBarView(children: [
              _Invites(session: session),
              _LeaseRequests(session: session),
              _DocReview(session: session),
            ]),
          ),
        ]),
      ),
    );
  }
}

String _flat(Rec? f) => f == null ? '—' : flatLabel(f);

class _Invites extends StatelessWidget {
  const _Invites({required this.session});

  final AppSession session;

  /// ADR-033: invites don't expire; LOCKED = 20 wrong PINs in a row, until Reset PIN.
  static String state(Rec i) => i['revoked_at'] != null
      ? 'REVOKED'
      : i['locked_until'] == 'infinity'
          ? 'LOCKED'
          : i['accepted_at'] != null
              ? 'JOINED'
              : 'SENT';

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final api = session.api;
    return Loaded(
      load: () async => (await db
              .from('resident_invites')
              .select('*, flats(number, blocks(name), properties(name)), occupants(name)')
              .order('created_at', ascending: false)
              .limit(300))
          .cast<Rec>(),
      builder: (context, list, reload) => ListView(padding: pagePadding, children: [
        Row(children: [
          Expanded(child: Text(t.inviteHelp, style: const TextStyle(color: AppColors.textMuted))),
          const SizedBox(width: 16),
          primary(t.inviteTenant, Icons.person_add_alt, () async {
            if (await _invite(context)) reload();
          }),
        ]),
        const SizedBox(height: 16),
        if (list.isEmpty) EmptyState(icon: Icons.mark_email_unread_outlined, message: t.noInvites),
        for (final i in list)
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(i['relation'] == 'FAMILY' ? Icons.family_restroom : Icons.person_outline, color: AppColors.primary),
              title: Text('${i['name']} · ${_flat(i['flats'] as Rec?)}'),
              subtitle: Text([
                if (i['relation'] == 'FAMILY') t.familyOf((i['occupants'] as Rec?)?['name'] as String? ?? ''),
                i['phone'] as String? ?? '',
                '${t.sentCount(i['sent_count'] as int)} · ${fmtDate(i['created_at'])}',
              ].join('\n')),
              isThreeLine: true,
              trailing: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 4, children: [
                StatusChip(t.inviteState(state(i)), switch (state(i)) {
                  'JOINED' => ChipTone.success,
                  'SENT' => ChipTone.primary,
                  'LOCKED' => ChipTone.danger,
                  _ => ChipTone.neutral,
                }),
                if (state(i) != 'REVOKED' && i['phone'] != null)
                  TextButton(
                    onPressed: () async {
                      final name = i['name'] as String;
                      if (!await confirm(context, t.resetPinConfirm(name), t.resetPin) || !context.mounted) return;
                      Rec? r;
                      if (!await runWrite(context, () async => r = await api.post('/invites/${i['id']}/reset-pin', const {}))) return;
                      if (context.mounted) await showInviteCreated(context, name: name, phone: i['phone'] as String, invite: r!);
                      reload();
                    },
                    child: Text(t.resetPin),
                  ),
                if (state(i) != 'REVOKED')
                  TextButton(
                    onPressed: () async {
                      if (await runWrite(context, () => api.post('/invites/${i['id']}/revoke', const {}))) reload();
                    },
                    child: Text(state(i) == 'JOINED' ? t.removeAccess : t.revoke,
                        style: const TextStyle(color: AppColors.danger)),
                  ),
              ]),
            ),
          ),
      ]),
    );
  }

  /// P2-RES-01 / ADR-033: invite by the tenant's flat, full name (case-sensitive: what they will type) and mobile.
  /// An active occupant of that flat with the same mobile or name is reused; otherwise the occupant is added
  /// (details come later through KYC). Ends with the PIN to give the tenant.
  Future<bool> _invite(BuildContext context) async {
    final t = AppLocalizations.of(context);
    final flats = await allFlats();
    if (!context.mounted) return false;
    String? flat;
    final name = TextEditingController(), phone = TextEditingController();
    Rec? created;
    String mobile() => '+91${phone.text.replaceAll(RegExp(r'\s'), '')}';
    String who() => name.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    final ok = await showFormDialog(
      context,
      title: t.inviteTenant,
      saveLabel: t.inviteTenant,
      width: 520,
      fields: (set) => [
        Text(t.inviteHelp, style: const TextStyle(color: AppColors.textMuted)),
        const SizedBox(height: 12),
        flatPicker(context, flats, flat, (v) => set(() => flat = v)),
        textField(name, t.fullName, hint: 'Rahul Sharma', validator: (v) => requiredText(context, v)),
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 4),
          child: Text(t.nameExactHelp, style: Theme.of(context).textTheme.bodySmall),
        ),
        textField(phone, t.mobile, prefix: '+91 ', keyboard: TextInputType.phone, hint: '9876543210', validator: (v) {
          final p = (v ?? '').replaceAll(RegExp(r'\s'), '');
          return RegExp(r'^[6-9]\d{9}$').hasMatch(p) ? null : t.tenDigitMobile;
        }),
      ],
      onSave: () async {
        final existing = (await db.from('occupants').select('id, name, phone').eq('flat_id', flat!).eq('status', 'ACTIVE')
                .isFilter('deleted_at', null))
            .cast<Rec>()
            .where((o) => o['phone'] == mobile() || (o['name'] as String).trim().toLowerCase() == who().toLowerCase())
            .firstOrNull;
        final id = existing?['id'] as String? ??
            (await session.api.post('/occupants', {'flatId': flat, 'name': who(), 'phone': mobile(), 'kind': 'TENANT'}))['id'] as String;
        created = await session.api.post('/occupants/$id/invite', {'name': who(), 'phone': mobile()});
      },
    );
    if (ok && created != null && context.mounted) await showInviteCreated(context, name: who(), phone: mobile(), invite: created!);
    return ok;
  }
}

class _LeaseRequests extends StatelessWidget {
  const _LeaseRequests({required this.session});

  final AppSession session;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Loaded(
      load: () async => (await db
              .from('lease_requests')
              .select('*, flats(number, blocks(name), properties(name)), users!lease_requests_requested_by_fkey(name)')
              .order('status', ascending: false)
              .order('created_at', ascending: false)
              .limit(200))
          .cast<Rec>(),
      builder: (context, list, reload) => list.isEmpty
          ? EmptyState(icon: Icons.inbox_outlined, message: t.noLeaseRequests)
          : ListView(padding: pagePadding, children: [
              for (final r in list)
                AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(r['type'] == 'RENEW' ? Icons.autorenew : Icons.logout, color: AppColors.primary),
                    title: Text('${_flat(r['flats'] as Rec?)} · ${t.leaseRequestLine(r['type'] as String, fmtDate(r['requested_date']))}'),
                    subtitle: Text([
                      t.requestedBy((r['users'] as Rec?)?['name'] as String? ?? '', fmtDate(r['created_at'])),
                      if (r['note'] != null) '“${r['note']}”',
                      if (r['decision_note'] != null) '→ ${r['decision_note']}',
                    ].join('\n')),
                    isThreeLine: true,
                    trailing: r['status'] != 'PENDING'
                        ? chip(context, r['status'] as String, (s) => s == 'APPROVED' ? ChipTone.success : ChipTone.neutral)
                        : Wrap(spacing: 8, children: [
                            secondary(t.reject, Icons.close, () => _decide(context, r, false, reload)),
                            primary(t.approve, Icons.check, () => _decide(context, r, true, reload)),
                          ]),
                  ),
                ),
            ]),
    );
  }

  Future<void> _decide(BuildContext context, Rec r, bool approve, VoidCallback reload) async {
    final t = AppLocalizations.of(context);
    final note = TextEditingController();
    if (await showFormDialog(
      context,
      title: approve ? t.approve : t.reject,
      saveLabel: approve ? t.approve : t.reject,
      danger: !approve,
      fields: (_) => [textField(note, t.decisionNote, maxLines: 3)],
      onSave: () => session.api.post('/lease-requests/${r['id']}/decide', {'approve': approve, 'note': note.text.trim()}),
    )) {
      reload();
    }
  }
}

class _DocReview extends StatelessWidget {
  const _DocReview({required this.session});

  final AppSession session;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Loaded(
      load: () async => (await db
              .from('occupant_documents')
              .select('*, occupants(name, flats(number, blocks(name), properties(name)))')
              .eq('status', 'PENDING')
              .isFilter('deleted_at', null)
              .order('created_at'))
          .cast<Rec>(),
      builder: (context, list, reload) => list.isEmpty
          ? EmptyState(icon: Icons.task_alt, message: t.noDocsToReview)
          : ListView(padding: pagePadding, children: [
              for (final d in list)
                AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.insert_drive_file_outlined, color: AppColors.primary),
                    title: Text('${t.enumLabel(d['doc_type'] as String)} · ${(d['occupants'] as Rec?)?['name'] ?? ''}'),
                    subtitle: Text('${_flat((d['occupants'] as Rec?)?['flats'] as Rec?)} · ${d['file_name'] ?? ''} · ${fmtDate(d['created_at'])}'),
                    onTap: () => openStored(context, session.api, d['file_key'] as String),
                    trailing: Wrap(spacing: 8, children: [
                      secondary(t.reject, Icons.close, () async {
                        if (await runWrite(context, () => session.api.post('/documents/${d['id']}/review', {'approve': false}))) reload();
                      }),
                      primary(t.approve, Icons.check, () async {
                        if (await runWrite(context, () => session.api.post('/documents/${d['id']}/review', {'approve': true}))) reload();
                      }),
                    ]),
                  ),
                ),
            ]),
    );
  }
}

/// Rebuilds [builder]'s widget with a new key whenever a row is inserted into [table] where [column] = [value]
/// (Supabase Realtime under RLS). Used for the live complaint chat (P2-ADM-04).
class LiveRefresh extends StatefulWidget {
  const LiveRefresh({super.key, required this.table, required this.column, required this.value, required this.builder});

  final String table;
  final String column;
  final String value;
  final Widget Function(Key key) builder;

  @override
  State<LiveRefresh> createState() => _LiveRefreshState();
}

class _LiveRefreshState extends State<LiveRefresh> {
  Key _key = UniqueKey();
  RealtimeChannel? _channel;

  @override
  void initState() {
    super.initState();
    _channel = db
        .channel('${widget.table}-${widget.value}')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: widget.table,
          filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: widget.column, value: widget.value),
          callback: (_) {
            if (mounted) setState(() => _key = UniqueKey());
          },
        )
        .subscribe();
  }

  @override
  void dispose() {
    if (_channel != null) db.removeChannel(_channel!);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(_key);
}
