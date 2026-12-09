import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:ui_kit/web_io.dart';

import '../l10n/app_localizations.dart';
import '../ops_session.dart';
import 'common.dart';

ChipTone policeTone(String? s) => switch (s) {
      'APPROVED' => ChipTone.success,
      'REJECTED' => ChipTone.danger,
      _ => ChipTone.warning,
    };

/// P1-OPS-10 (ADR-043): every tenant's police verification application, waiting ones first.
class PoliceListScreen extends StatefulWidget {
  const PoliceListScreen({super.key, required this.session});

  final OpsSession session;

  @override
  State<PoliceListScreen> createState() => _PoliceListScreenState();
}

class _PoliceListScreenState extends State<PoliceListScreen> {
  String? _status = 'SUBMITTED';

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return OpsShell(
      session: widget.session,
      title: t.navPolice,
      subtitle: t.policeOpsSubtitle,
      child: ListView(padding: pagePadding, children: [
        Wrap(spacing: 8, children: [
          for (final s in const [null, 'SUBMITTED', 'APPROVED', 'REJECTED'])
            ChoiceChip(
              label: Text(s == null ? t.all : t.policeStatus(s)),
              selected: _status == s,
              onSelected: (_) => setState(() => _status = s),
            ),
        ]),
        const SizedBox(height: 16),
        Loaded<List<dynamic>>(
          key: ValueKey(_status),
          load: () => widget.session.api.getList(Uri(path: '/ops/police-verifications', queryParameters: {'status': ?_status}).toString()),
          builder: (context, list, _) => list.isEmpty
              ? EmptyState(icon: Icons.local_police_outlined, message: t.noPolice)
              : TableCard(
                  columns: [t.organization, t.flat, t.resident, t.mobile, t.status, t.submitted],
                  minWidth: 900,
                  onTap: (i) => context.go('/police/${list[i]['id']}'),
                  rows: [
                    for (final v in list.cast<Rec>())
                      [
                        Text(v['orgName'] as String),
                        Text(v['flat'] as String? ?? ''),
                        Text(v['residentName'] as String? ?? '', style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text(v['phone'] as String? ?? '—'),
                        StatusChip(t.policeStatus(v['status'] as String), policeTone(v['status'] as String)),
                        Text(fmtDate(v['submittedAt'])),
                      ],
                  ],
                ),
        ),
      ]),
    );
  }
}

/// One application laid out like the police portal, to copy into it; approve with the certificate or reject.
class PoliceDetailScreen extends StatelessWidget {
  const PoliceDetailScreen({super.key, required this.session, required this.id});

  final OpsSession session;
  final String id;

  Future<void> _open(BuildContext context, String key) =>
      runWrite(context, () async => openUrl((await session.api.get('/ops/police-verifications/$id/file', query: {'key': key}))['url'] as String));

  Future<void> _approve(BuildContext context, VoidCallback reload) async {
    final t = AppLocalizations.of(context);
    final f = await pickFile('.pdf,.jpg,.jpeg,.png');
    if (!context.mounted) return;
    final lower = f.name.toLowerCase();
    final type = lower.endsWith('.pdf') ? 'application/pdf' : lower.endsWith('.png') ? 'image/png' : 'image/jpeg';
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(t.approvePolice),
        content: Text(t.approvePoliceBody(f.name)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(t.cancel)),
          FilledButton(key: const ValueKey('confirmApprove'), onPressed: () => Navigator.pop(d, true), child: Text(t.approvePolice)),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    if (await runWrite(context, () async {
      final u = await session.api.post('/ops/police-verifications/$id/certificate-url', {'contentType': type, 'size': f.bytes.length});
      await session.api.putToStorage(u['url'] as String, f.bytes, type);
      await session.api.post('/ops/police-verifications/$id/approve', {'certificateKey': u['key']});
    })) {
      PoliceWaiting.invalidate();
      reload();
    }
  }

  Future<void> _reject(BuildContext context, VoidCallback reload) async {
    final t = AppLocalizations.of(context);
    final reason = await askReason(context, title: t.rejectPolice, body: t.rejectPoliceBody, action: t.rejectPolice);
    if (reason == null || !context.mounted) return;
    if (await runWrite(context, () => session.api.post('/ops/police-verifications/$id/reject', {'reason': reason}))) {
      PoliceWaiting.invalidate();
      reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return OpsShell(
      session: session,
      title: t.navPolice,
      back: (t.allApplications, '/police'),
      child: Loaded<Rec>(
        load: () => session.api.get('/ops/police-verifications/$id'),
        builder: (context, r, reload) {
          final a = (r['application'] as Map).cast<String, dynamic>();
          final d = (a['details'] as Map).cast<String, dynamic>();
          final p = (d['personal'] as Map).cast<String, dynamic>();
          final status = a['status'] as String;
          Widget section(String title, List<(String, Object?)> rows) => Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: AppCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(title, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    for (final (k, v) in rows)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          SizedBox(width: 200, child: Text(k, style: const TextStyle(color: AppColors.textMuted))),
                          Expanded(child: SelectableText(v == null || '$v'.isEmpty ? '—' : '$v')),
                        ]),
                      ),
                  ]),
                ),
              );
          List<(String, Object?)> address(Object? m) {
            final x = (m as Map?)?.cast<String, dynamic>() ?? const {};
            return [
              (t.houseNo, x['houseNo']), (t.streetName, x['street']), (t.colony, x['colony']), (t.cityTown, x['city']),
              (t.tehsil, x['tehsil']), (t.country, 'India'), (t.stateName, x['state']), (t.district, x['district']),
              (t.policeStation, x['policeStation']), (t.pincode, x['pincode']),
              if (x['from'] != null || x['to'] != null) ...[(t.dateOfOccupancy, fmtDate(x['from'])), (t.dateOfLeaving, fmtDate(x['to']))],
            ];
          }

          final owners = (r['owners'] as List? ?? const []).cast<Map>();
          return ListView(padding: pagePadding, children: [
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Wrap(spacing: 16, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${r['residentName']} · ${r['flat']}', style: Theme.of(context).textTheme.titleLarge),
                  Text('${r['orgName']} · ${t.submittedOn(fmtDate(a['submittedAt']))}', style: const TextStyle(color: AppColors.textMuted)),
                ]),
                StatusChip(t.policeStatus(status), policeTone(status)),
                if (a['rejectReason'] != null) Text(t.reasonWas(a['rejectReason'] as String)),
                OutlinedButton.icon(icon: const Icon(Icons.photo_outlined, size: 18), label: Text(t.tenantPhoto), onPressed: () => _open(context, a['photoKey'] as String)),
                OutlinedButton.icon(icon: const Icon(Icons.badge_outlined, size: 18), label: Text(t.idScan), onPressed: () => _open(context, a['idDocKey'] as String)),
                if (a['certificateKey'] != null)
                  OutlinedButton.icon(
                      icon: const Icon(Icons.verified_outlined, size: 18), label: Text(t.certificate), onPressed: () => _open(context, a['certificateKey'] as String)),
                if (status == 'SUBMITTED') ...[
                  FilledButton.icon(
                    key: const ValueKey('approvePolice'),
                    icon: const Icon(Icons.upload_file, size: 18),
                    label: Text(t.approveUpload),
                    onPressed: () => _approve(context, reload),
                  ),
                  TextButton(
                    key: const ValueKey('rejectPolice'),
                    style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                    onPressed: () => _reject(context, reload),
                    child: Text(t.rejectPolice),
                  ),
                ],
              ]),
            ),
            const SizedBox(height: 16),
            section(t.ownerInformation, [
              for (final o in owners) (t.owner, [o['name'], o['phone'], o['email']].whereType<String>().join(' · ')),
              (t.rentedPremises, '${r['flat']} — ${r['propertyAddress']}'),
            ]),
            section(t.personalInformation, [
              (t.firstName, p['firstName']), (t.middleName, p['middleName']), (t.lastName, p['lastName']),
              (t.relationType, '${t.relation(p['relationType'] as String)} ${p['relativeName']}'),
              (t.mobile, p['mobile']), (t.purpose, p['purpose']), (t.occupation, p['occupation']), (t.gender, p['gender']),
              (t.dateOfBirth, fmtDate(p['dateOfBirth'])),
              (t.idDocument, '${d['idType']} ·· ${d['idLast4']} ${t.fullNumberOnScan}'),
            ]),
            section(t.presentAddress, address(d['present'])),
            if (d['previous'] != null) section(t.previousAddress, address(d['previous'])),
            section(t.permanentAddress, address(d['permanent'])),
            section(t.familyMembers, [
              for (final m in (d['family'] as List? ?? const []).cast<Map>())
                (
                  '${m['relationship']}',
                  [
                    [m['firstName'], m['middleName'], m['lastName']].whereType<String>().join(' '),
                    fmtDate(m['dateOfBirth']),
                    m['mobile'],
                    if (m['idType'] != null) '${m['idType']} ·· ${m['idLast4'] ?? ''}',
                  ].whereType<String>().join(' · '),
                ),
              if ((d['family'] as List? ?? const []).isEmpty) (t.familyMembers, t.none),
            ]),
          ]);
        },
      ),
    );
  }
}
