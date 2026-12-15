import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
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

  /// ADR-034: invites don't expire; LOCKED = 15 minutes after every 5th wrong try.
  static String state(Rec i) => i['revoked_at'] != null
      ? 'REVOKED'
      : DateTime.tryParse(i['locked_until'] as String? ?? '')?.isAfter(DateTime.now()) == true
          ? 'LOCKED'
          : i['accepted_at'] != null
              ? 'JOINED'
              : 'SENT';

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final api = session.api;
    return Loaded(
      cacheKey: 'invites',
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
            if (await onboardDialog(context, api, inviteTenant: true)) reload();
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
}

class _LeaseRequests extends StatelessWidget {
  const _LeaseRequests({required this.session});

  final AppSession session;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Loaded(
      cacheKey: 'leaseRequests',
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

/// ADR-036: tenants whose whole KYC waits for the owner; a row opens the tenant page to approve or reject.
class _DocReview extends StatelessWidget {
  const _DocReview({required this.session});

  final AppSession session;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Loaded(
      cacheKey: 'kycReview',
      load: () async => (await db
              .from('occupants')
              .select('id, name, phone, profile_submitted_at, flats(number, blocks(name), properties(name))')
              .eq('kyc_status', 'SUBMITTED')
              .eq('status', 'ACTIVE')
              .isFilter('deleted_at', null)
              .order('profile_submitted_at'))
          .cast<Rec>(),
      builder: (context, list, reload) => list.isEmpty
          ? EmptyState(icon: Icons.task_alt, message: t.noDocsToReview)
          : ListView(padding: pagePadding, children: [
              for (final o in list)
                AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.verified_user_outlined, color: AppColors.warning),
                    title: Text('${o['name']} · ${_flat(o['flats'] as Rec?)}'),
                    subtitle: Text([o['phone'] ?? '', if (o['profile_submitted_at'] != null) fmtDate(o['profile_submitted_at'])]
                        .where((s) => s != '').join(' · ')),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.push('/occupants/${o['id']}').then((_) => reload()),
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
