import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import '../web_io.dart';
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

  static String state(Rec i) => i['revoked_at'] != null
      ? 'REVOKED'
      : i['accepted_at'] != null
          ? 'JOINED'
          : DateTime.parse(i['expires_at'] as String).isBefore(DateTime.now())
              ? 'EXPIRED'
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
                [i['email'], i['phone']].whereType<String>().join(' · '),
                '${t.sentCount(i['sent_count'] as int)} · ${fmtDate(i['created_at'])}',
              ].join('\n')),
              isThreeLine: true,
              trailing: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 4, children: [
                StatusChip(t.inviteState(state(i)), switch (state(i)) {
                  'JOINED' => ChipTone.success,
                  'SENT' => ChipTone.primary,
                  'EXPIRED' => ChipTone.warning,
                  _ => ChipTone.neutral,
                }),
                if (i['phone'] != null && state(i) == 'SENT')
                  IconButton(
                    tooltip: t.shareWhatsapp,
                    icon: const Icon(Icons.chat_outlined, color: AppColors.success),
                    onPressed: () => _whatsapp(context, i['phone'] as String, i['name'] as String, _appUrl),
                  ),
                if (state(i) == 'SENT' || state(i) == 'EXPIRED')
                  TextButton(
                    onPressed: () async {
                      if (await runWrite(context, () => api.post('/invites/${i['id']}/resend', const {}))) reload();
                    },
                    child: Text(t.resend),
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

  /// Resident app address; the API returns the configured one with each invite.
  static String _appUrl = 'http://localhost:5001';

  static void _whatsapp(BuildContext context, String phone, String name, String url) => openUrl(
      'https://wa.me/${phone.replaceAll('+', '')}?text=${Uri.encodeComponent(AppLocalizations.of(context).inviteMessage(name, url))}');

  /// P2-RES-01: invite by typing the tenant's name, 10-digit mobile and email for a flat. An active occupant of that
  /// flat with the same mobile or name is reused; otherwise the occupant is added (details come later through KYC).
  Future<bool> _invite(BuildContext context) async {
    final t = AppLocalizations.of(context);
    final flats = await allFlats();
    if (!context.mounted) return false;
    String? flat;
    final name = TextEditingController(), email = TextEditingController(), phone = TextEditingController();
    Map<String, dynamic>? created;
    final ok = await showFormDialog(
      context,
      title: t.inviteTenant,
      saveLabel: t.inviteTenant,
      width: 520,
      fields: (set) => [
        Text(t.inviteHelp, style: const TextStyle(color: AppColors.textMuted)),
        const SizedBox(height: 12),
        flatPicker(context, flats, flat, (v) => set(() => flat = v)),
        textField(name, t.fullName, validator: (v) => requiredText(context, v)),
        textField(phone, t.mobile, prefix: '+91 ', keyboard: TextInputType.phone, hint: '9876543210', validator: (v) {
          final p = (v ?? '').replaceAll(RegExp(r'\s'), '');
          return RegExp(r'^[6-9]\d{9}$').hasMatch(p) ? null : t.tenDigitMobile;
        }),
        textField(email, t.email, keyboard: TextInputType.emailAddress, validator: (v) {
          final e = (v ?? '').trim();
          return e.isEmpty || RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e) ? null : t.invalidEmail;
        }),
      ],
      onSave: () async {
        final mobile = '+91${phone.text.replaceAll(RegExp(r'\s'), '')}';
        final mail = email.text.trim().isEmpty ? null : email.text.trim();
        final existing = (await db.from('occupants').select('id, name, phone').eq('flat_id', flat!).eq('status', 'ACTIVE')
                .isFilter('deleted_at', null))
            .cast<Rec>()
            .where((o) => o['phone'] == mobile || (o['name'] as String).trim().toLowerCase() == name.text.trim().toLowerCase())
            .firstOrNull;
        final id = existing?['id'] as String? ??
            (await session.api.post('/occupants', {'flatId': flat, 'name': name.text.trim(), 'phone': mobile, 'email': mail, 'kind': 'TENANT'}))['id']
                as String;
        created = await session.api.post('/occupants/$id/invite', {'email': mail, 'phone': mobile});
      },
    );
    if (!ok || !context.mounted || created == null) return ok;
    _appUrl = created!['appUrl'] as String? ?? _appUrl;
    final invitedName = name.text.trim();
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.check_circle, color: AppColors.success, size: 40),
        title: Text(t.inviteCreated),
        content: SelectableText(_appUrl),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.copy),
            label: Text(t.copyLink),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: t.inviteMessage(invitedName, _appUrl)));
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.linkCopied)));
            },
          ),
          if (phone.text.trim().isNotEmpty)
            FilledButton.icon(
              icon: const Icon(Icons.chat_outlined),
              label: Text(t.shareWhatsapp),
              onPressed: () => _whatsapp(context, '+91${phone.text.replaceAll(RegExp(r'\s'), '')}', invitedName, _appUrl),
            ),
        ],
      ),
    );
    return true;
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
