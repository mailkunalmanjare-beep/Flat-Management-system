import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import 'common.dart';
import 'occupant_kyc.dart';
import 'shell.dart';

const policeSelect = 'id, status, reject_reason, submitted_at, reviewed_at, certificate_key, owner_seen_at, details, '
    'occupants(name, phone), flats(number, blocks(name), properties(name))';

ChipTone policeTone(String s) => switch (s) {
      'APPROVED' => ChipTone.success,
      'REJECTED' => ChipTone.danger,
      _ => ChipTone.warning,
    };

/// Saves the certificate under a readable name and clears the "new certificate" badge.
Future<void> downloadPoliceCertificate(BuildContext context, ApiClient api, Rec v) async {
  final key = v['certificate_key'] as String;
  final name = 'police-verification-${(v['occupants'] as Map?)?['name'] ?? 'tenant'}.${key.split('.').last}';
  await downloadStored(context, api, key, name.replaceAll(' ', '-'));
  if (v['owner_seen_at'] == null) {
    try {
      await api.post('/police-verifications/${v['id']}/seen', const {});
    } on ApiFailure {
      // the badge just stays until the next download
    }
    refreshShellCounts();
  }
}

/// P1-ADM-12 (ADR-043): the owner follows their tenants' police verification; the operator decides.
class PoliceScreen extends StatelessWidget {
  const PoliceScreen({super.key, required this.session});

  final AppSession session;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AdminShell(
      session: session,
      title: t.policeVerification,
      subtitle: t.policeOwnerSubtitle(productName),
      child: Loaded(
        cacheKey: 'police',
        load: () async => (await db.from('police_verifications').select(policeSelect).order('submitted_at', ascending: false)).cast<Rec>(),
        builder: (context, list, reload) => list.isEmpty
            ? EmptyState(icon: Icons.local_police_outlined, message: t.noPoliceApplications)
            : ListView(padding: pagePadding, children: [PoliceTable(list: list, session: session, onChanged: reload)]),
      ),
    );
  }
}

class PoliceTable extends StatelessWidget {
  const PoliceTable({super.key, required this.list, required this.session, required this.onChanged});

  final List<Rec> list;
  final AppSession session;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return TableCard(
      columns: [t.flat, t.tenant, t.mobile, t.status, t.submittedOn, t.certificate],
      flex: const [2, 2, 2, 3, 2, 3],
      minWidth: 960,
      onTap: (i) => showPoliceDetails(context, list[i]),
      rows: [
        for (final v in list)
          [
            Text(flatLabel(v['flats'] as Rec?)),
            Text((v['occupants'] as Map?)?['name'] as String? ?? '—', style: const TextStyle(fontWeight: FontWeight.w600)),
            Text((v['occupants'] as Map?)?['phone'] as String? ?? '—'),
            Tooltip(
              message: v['reject_reason'] as String? ?? '',
              child: StatusChip(t.policeAppStatus(v['status'] as String), policeTone(v['status'] as String)),
            ),
            Text(fmtDate(v['submitted_at'])),
            v['certificate_key'] == null
                ? const Text('—')
                : Align(
                    alignment: Alignment.centerLeft,
                    child: Badge(
                      isLabelVisible: v['owner_seen_at'] == null,
                      label: Text(t.newLabel),
                      child: OutlinedButton.icon(
                        key: ValueKey('download-${v['id']}'),
                        icon: const Icon(Icons.download, size: 16),
                        label: Text(t.download),
                        onPressed: () => downloadPoliceCertificate(context, session.api, v).then((_) => onChanged()),
                      ),
                    ),
                  ),
          ],
      ],
    );
  }
}

/// Read-only: what the tenant sent (the owner has no actions here).
Future<void> showPoliceDetails(BuildContext context, Rec v) {
  final t = AppLocalizations.of(context);
  final d = (v['details'] as Map).cast<String, dynamic>();
  final p = (d['personal'] as Map).cast<String, dynamic>();
  String addr(Object? a) => a == null
      ? '—'
      : [for (final k in const ['houseNo', 'street', 'colony', 'city', 'tehsil', 'district', 'state', 'pincode']) (a as Map)[k]]
          .whereType<String>()
          .where((s) => s.isNotEmpty)
          .join(', ');
  final family = (d['family'] as List? ?? const []).map((f) => '${f['firstName']} (${f['relationship']})').join(', ');
  return showDialog(
    context: context,
    builder: (c) => AlertDialog(
      title: Text('${t.policeVerification} · ${flatLabel(v['flats'] as Rec?)}'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Align(alignment: Alignment.centerLeft, child: StatusChip(t.policeAppStatus(v['status'] as String), policeTone(v['status'] as String))),
            if (v['reject_reason'] != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(t.reasonWas(v['reject_reason'] as String))),
            const SizedBox(height: 8),
            fact(context, t.name, [p['firstName'], p['middleName'], p['lastName']].whereType<String>().where((s) => s.isNotEmpty).join(' ')),
            fact(context, t.policeRelative, p['relativeName'] as String),
            fact(context, t.mobile, p['mobile'] as String),
            fact(context, t.dateOfBirth, fmtDate(p['dateOfBirth'])),
            fact(context, t.occupation, p['occupation'] as String),
            fact(context, t.presentAddress, addr(d['present'])),
            fact(context, t.previousAddress, addr(d['previous'])),
            fact(context, t.permanentAddress, addr(d['permanent'])),
            fact(context, t.familyMembers, family.isEmpty ? '—' : family),
            fact(context, t.submittedOn, fmtDate(v['submitted_at'])),
          ]),
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(c), child: Text(t.close))],
    ),
  );
}

/// On the tenant page: the latest application's status and the certificate.
class PoliceStatusLine extends StatelessWidget {
  const PoliceStatusLine({super.key, required this.api, required this.occupantId});

  final ApiClient api;
  final String occupantId;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return FutureBuilder<List<dynamic>>(
      future: db.from('police_verifications').select(policeSelect).eq('occupant_id', occupantId).order('submitted_at', ascending: false).limit(1),
      builder: (context, s) {
        final v = (s.data ?? const []).cast<Rec>().firstOrNull;
        return Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Text(t.policeVerification, style: Theme.of(context).textTheme.titleSmall),
          if (v == null)
            StatusChip(t.policeNotApplied, ChipTone.neutral)
          else ...[
            StatusChip(t.policeAppStatus(v['status'] as String), policeTone(v['status'] as String)),
            TextButton(onPressed: () => showPoliceDetails(context, v), child: Text(t.viewDetails)),
            if (v['certificate_key'] != null)
              OutlinedButton.icon(
                icon: const Icon(Icons.download, size: 16),
                label: Text(t.downloadCertificate),
                onPressed: () => downloadPoliceCertificate(context, api, v),
              ),
          ],
        ]);
      },
    );
  }
}
