import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import 'common.dart';
import 'occupant_kyc.dart';
import 'shell.dart';

const agreementSelect = 'id, flat_id, status, reject_reason, fix_by, agreement_key, owner_seen_at, sent_at, owner_part, tenant_part, '
    'occupants(name, phone), flats(number, blocks(name), properties(name))';

/// The owner may change a request until the tenant submits, or when the operator sent it back to the owner.
bool agreementEditable(Object? status, Object? fixBy) => status == 'WAITING_TENANT' || (status == 'REJECTED' && fixBy == 'OWNER');

Future<void> _seen(ApiClient api, Rec a) async {
  if (a['owner_seen_at'] != null) return;
  try {
    await api.post('/rent-agreements/${a['id']}/seen', const {});
  } on ApiFailure {
    // the badge just stays until the next time
  }
  refreshShellCounts();
}

Future<void> downloadAgreement(BuildContext context, ApiClient api, Rec a) async {
  final key = a['agreement_key'] as String;
  final name = 'rent-agreement-${(a['occupants'] as Map?)?['name'] ?? 'tenant'}.${key.split('.').last}';
  await downloadStored(context, api, key, name.replaceAll(' ', '-'));
  await _seen(api, a);
}

/// P1-ADM-13 (ADR-044): the owner starts rent agreements and follows them; the operator registers them.
class AgreementsScreen extends StatelessWidget {
  const AgreementsScreen({super.key, required this.session});

  final AppSession session;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AdminShell(
      session: session,
      title: t.rentAgreement,
      subtitle: t.rentAgreementSubtitle(productName),
      actions: [
        secondary(t.agrOwnerDetails, Icons.badge_outlined, () => openPage(context, '/agreements/owner')),
        primary(t.agrApply, Icons.add, () => openPage(context, '/agreements/apply')),
      ],
      child: Loaded<List<Rec>>(
        cacheKey: 'agreements',
        load: () async => (await db.from('rent_agreements').select(agreementSelect).order('sent_at', ascending: false)).cast<Rec>(),
        builder: (context, list, reload) => list.isEmpty
            ? EmptyState(icon: Icons.description_outlined, message: t.agrNone)
            : ListView(padding: panelPaddingOf(context), children: [AgreementTable(list: list, api: session.api, onChanged: reload)]),
      ),
    );
  }
}

class AgreementTable extends StatelessWidget {
  const AgreementTable({super.key, required this.list, required this.api, required this.onChanged});

  final List<Rec> list;
  final ApiClient api;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return TableCard(
      phoneTitle: 1,
      phoneTrailing: 3,
      columns: [t.flat, t.tenant, t.mobile, t.status, t.agrSentOn, t.rentAgreement],
      flex: const [2, 2, 2, 3, 2, 3],
      minWidth: 960,
      onTap: (i) => showAgreement(context, api, list[i]).then((_) => onChanged()),
      rows: [
        for (final a in list)
          [
            Text(flatLabel(a['flats'] as Rec?)),
            Text((a['occupants'] as Map?)?['name'] as String? ?? '—', style: const TextStyle(fontWeight: FontWeight.w600)),
            Text((a['occupants'] as Map?)?['phone'] as String? ?? '—'),
            Padding(
              padding: EdgeInsets.only(right: isPhone(context) && a['owner_seen_at'] == null ? 14 : 0), // room for the label inside the card
              child: Badge(
                isLabelVisible: a['owner_seen_at'] == null,
                label: Text(t.newLabel),
                child: StatusChip(t.agr(a['status'] as String), agreementTone(a['status'] as String)),
              ),
            ),
            Text(fmtDate(a['sent_at'])),
            a['status'] != 'REGISTERED'
                ? const Text('—')
                : OutlinedButton.icon(
                    key: ValueKey('download-${a['id']}'),
                    icon: const Icon(Icons.download, size: 16),
                    label: Text(t.download),
                    onPressed: () => downloadAgreement(context, api, a).then((_) => onChanged()),
                  ),
          ],
      ],
    );
  }
}

/// Both parts with their documents (the owner may open the tenant's), and what the owner can do now.
Future<void> showAgreement(BuildContext context, ApiClient api, Rec a) async {
  final t = AppLocalizations.of(context);
  final status = a['status'] as String;
  final own = a['owner_part'] as Map, ten = a['tenant_part'] as Map?;
  final seen = _seen(api, a);
  await showDialog<void>(
    context: context,
    useSafeArea: false,
    builder: (c) {
      void open(String key) => openStored(c, api, key);
      return AppDialog(
        title: '${t.rentAgreement} · ${flatLabel(a['flats'] as Rec?)}',
        width: 640,
        content: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Align(alignment: Alignment.centerLeft, child: StatusChip(t.agr(status), agreementTone(status))),
              if (status == 'REJECTED') ...[
                const SizedBox(height: 8),
                Text(t.reasonWas(a['reject_reason'] as String? ?? '')),
                Text(a['fix_by'] == 'OWNER' ? t.agrFixOwner : t.agrFixTenant, style: const TextStyle(fontWeight: FontWeight.w600)),
              ],
              const SizedBox(height: 12),
              AgreementPartCard(title: t.agr('terms'), part: own['terms'] as Map?, l: t.agr),
              if (ten == null)
                Padding(padding: const EdgeInsets.only(bottom: 16), child: Text(t.agrTenantPending))
              else ...[
                AgreementPartCard(title: t.agr('tenantPart'), part: ten['tenant'] as Map?, l: t.agr, onOpen: open),
                AgreementPartCard(title: t.agr('witness2'), part: ten['witness'] as Map?, l: t.agr, onOpen: open),
              ],
              AgreementPartCard(title: t.agr('owner'), part: own['owner'] as Map?, l: t.agr, onOpen: open),
              AgreementPartCard(title: t.agr('witness1'), part: own['witness'] as Map?, l: t.agr, onOpen: open),
              AgreementPartCard(title: t.agrDocs, part: own['property'] as Map?, l: t.agr, onOpen: open),
            ]),
        actions: [
          if (status == 'WAITING_TENANT')
            TextButton(
              key: const ValueKey('cancelAgreement'),
              style: TextButton.styleFrom(foregroundColor: AppColors.danger),
              onPressed: () async {
                if (!await confirm(c, t.agrCancelConfirm, t.agrCancel) || !c.mounted) return;
                if (await runWrite(c, () => api.post('/rent-agreements/${a['id']}/cancel', const {})) && c.mounted) Navigator.pop(c);
              },
              child: Text(t.agrCancel),
            ),
          if (agreementEditable(status, a['fix_by']))
            OutlinedButton(
              key: const ValueKey('editAgreement'),
              onPressed: () {
                Navigator.pop(c);
                context.go('/agreements/apply?flat=${a['flat_id']}');
              },
              child: Text(status == 'REJECTED' ? t.agrResubmit : t.edit),
            ),
          if (status == 'REGISTERED')
            FilledButton.icon(
              icon: const Icon(Icons.download, size: 18),
              label: Text(t.agrDownload),
              onPressed: () => downloadAgreement(c, api, a),
            ),
          TextButton(onPressed: () => Navigator.pop(c), child: Text(t.close)),
        ],
      );
    },
  );
  await seen; // so the list reloads without the "New" badge
}

/// On the tenant page: the latest agreement's status.
class AgreementStatusLine extends StatefulWidget {
  const AgreementStatusLine({super.key, required this.api, required this.occupantId});

  final ApiClient api;
  final String occupantId;

  @override
  State<AgreementStatusLine> createState() => _AgreementStatusLineState();
}

class _AgreementStatusLineState extends State<AgreementStatusLine> {
  late Future<List<Rec>> _latest = _load();

  Future<List<Rec>> _load() async => (await db
          .from('rent_agreements')
          .select(agreementSelect)
          .eq('occupant_id', widget.occupantId)
          .neq('status', 'CANCELLED')
          .order('sent_at', ascending: false)
          .limit(1))
      .cast<Rec>();

  void _reload() {
    if (!mounted) return;
    setState(() {
      _latest = _load();
    });
  }

  @override
  void didUpdateWidget(AgreementStatusLine old) {
    super.didUpdateWidget(old);
    if (old.occupantId != widget.occupantId) _latest = _load(); // another tenant picked in the list
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return FutureBuilder<List<Rec>>(
      future: _latest,
      builder: (context, s) {
        if (s.connectionState != ConnectionState.done || s.hasError) return const SizedBox.shrink();
        final a = s.data!.firstOrNull;
        return Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(t.rentAgreement, style: Theme.of(context).textTheme.titleSmall),
          if (a == null)
            StatusChip(t.agrNotStarted, ChipTone.neutral)
          else ...[
            StatusChip(t.agr(a['status'] as String), agreementTone(a['status'] as String)),
            TextButton(onPressed: () => showAgreement(context, widget.api, a).then((_) => _reload()), child: Text(t.viewDetails)),
          ],
        ]);
      },
    );
  }
}
