import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:ui_kit/web_io.dart';

import '../l10n/app_localizations.dart';
import 'common.dart';
import 'occupant_dialogs.dart';
import 'shell.dart';

/// KYC documents the tenant must provide (passport and police verification are optional).
const kycDocs = ['AADHAAR', 'PAN', 'PHOTO', 'SIGNATURE'];

/// Select fragment for an occupant query: profile flag + live documents (for [kycChip]).
const kycSelect = 'profile_submitted_at,occupant_documents(doc_type,status,deleted_at)';

/// "KYC done / to review / pending" from an occupant row loaded with [kycSelect].
Widget kycChip(AppLocalizations t, Rec o) {
  final docs = {
    for (final d in (o['occupant_documents'] as List? ?? const []).cast<Rec>())
      if (d['deleted_at'] == null && kycDocs.contains(d['doc_type'])) d['doc_type']: d['status'],
  };
  if (docs.length < kycDocs.length || docs.containsValue('REJECTED')) return StatusChip(t.kycPending, ChipTone.neutral);
  return docs.values.every((s) => s == 'APPROVED')
      ? StatusChip(t.kycVerified, ChipTone.success)
      : StatusChip(t.kycToReview, ChipTone.warning);
}

/// Downloads a stored file under its own name (signed URL with Supabase's `download` parameter).
Future<void> downloadStored(BuildContext context, ApiClient api, String key, String name) => runWrite(context, () async {
  final r = await api.get('/files/download-url', query: {'key': key});
  openUrl('${r['url']}&download=${Uri.encodeQueryComponent(name)}', sameTab: true);
});

ChipTone _docTone(Object? s) => switch (s) {
  'APPROVED' => ChipTone.success,
  'REJECTED' => ChipTone.danger,
  _ => ChipTone.warning,
};

/// Tenant profile: all details, police verification, and the documents folder (open, download, approve, reject, upload).
/// Shown beside the Occupants list, and in a dialog on narrow screens.
class TenantProfile extends StatelessWidget {
  const TenantProfile({super.key, required this.api, required this.occupantId, this.shrinkWrap = false});

  final ApiClient api;
  final String occupantId;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Loaded<(Rec, List<Rec>)>(
      cacheKey: 'profile:$occupantId',
      load: () async => (
        await db.from('occupants').select().eq('id', occupantId).single(),
        (await db
                .from('occupant_documents')
                .select()
                .eq('occupant_id', occupantId)
                .isFilter('deleted_at', null)
                .order('created_at', ascending: false))
            .cast<Rec>(),
      ),
      builder: (context, data, reload) {
        final (o, docs) = data;
        final e = (o['emergency_contact'] as Rec?) ?? const {};
        String v(Object? x) => x == null || x == '' ? '—' : '$x';
        // required KYC types first (shown even when missing), then everything else uploaded
        final rows = <(String, Rec?)>[
          for (final type in kycDocs)
            if (docs.every((d) => d['doc_type'] != type)) (type, null),
          for (final d in docs) (d['doc_type'] as String, d),
        ];
        return ListView(
          shrinkWrap: shrinkWrap,
          padding: EdgeInsets.zero,
          children: [
            Row(
              children: [
                Expanded(child: Text(t.personalDetails, style: Theme.of(context).textTheme.titleSmall)),
                TextButton.icon(
                  icon: const Icon(Icons.edit_outlined),
                  label: Text(t.edit),
                  onPressed: () async {
                    if (await occupantDialog(context, api, occupant: o)) reload();
                  },
                ),
              ],
            ),
            fact(context, t.fullName, o['name'] as String),
            fact(context, t.dateOfBirth, o['date_of_birth'] == null ? '—' : fmtDate(o['date_of_birth'])),
            fact(context, t.gender, o['gender'] == null ? '—' : t.enumLabel(o['gender'] as String)),
            fact(context, t.mobile, v(o['phone'])),
            fact(context, t.email, v(o['email'])),
            fact(context, t.occupation, v(o['occupation'])),
            fact(context, t.permanentAddress, v(o['permanent_address'])),
            fact(context, t.membersCount, '${o['members_count']}'),
            fact(context, t.emergencyContact, v([e['name'], e['phone']].where((s) => s != null && s != '').join(' · '))),
            if (o['profile_submitted_at'] != null) fact(context, t.submittedOn, fmtDate(o['profile_submitted_at'])),
            const Divider(height: 24),
            Text(t.policeVerification, style: Theme.of(context).textTheme.titleSmall),
            fact(context, t.status, t.enumLabel(o['police_verification_status'] as String)),
            fact(context, t.policeStation, v(o['police_station'])),
            fact(context, t.policeRef, v(o['police_verification_ref'])),
            fact(context, t.verifiedOn, o['police_verified_on'] == null ? '—' : fmtDate(o['police_verified_on'])),
            const Divider(height: 24),
            Row(
              children: [
                const Icon(Icons.folder_outlined, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(child: Text('${t.documents} (${docs.length})', style: Theme.of(context).textTheme.titleSmall)),
                TextButton.icon(
                  icon: const Icon(Icons.upload_file),
                  label: Text(t.addDocument),
                  onPressed: () async {
                    if (await documentDialog(context, api, occupantId)) reload();
                  },
                ),
              ],
            ),
            for (final (type, d) in rows)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  d == null ? Icons.insert_drive_file_outlined : Icons.description,
                  color: d == null ? AppColors.textMuted : AppColors.primary,
                ),
                title: Text(t.enumLabel(type)),
                subtitle: Text(
                  d == null
                      ? t.notUploaded
                      : [
                          if (d['id_last4'] != null) 'XXXX ${d['id_last4']}',
                          d['file_name'] ?? '',
                          fmtDate(d['created_at']),
                        ].where((s) => s != '').join(' · '),
                ),
                trailing: d == null
                    ? null
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          StatusChip(t.enumLabel(d['status'] as String), _docTone(d['status'])),
                          IconButton(
                            tooltip: t.open,
                            icon: const Icon(Icons.open_in_new),
                            onPressed: () => openStored(context, api, d['file_key'] as String),
                          ),
                          IconButton(
                            tooltip: t.download,
                            icon: const Icon(Icons.download_outlined),
                            onPressed: () => downloadStored(
                              context,
                              api,
                              d['file_key'] as String,
                              d['file_name'] as String? ?? '$type.${(d['file_key'] as String).split('.').last}',
                            ),
                          ),
                          if (d['status'] != 'APPROVED')
                            IconButton(
                              tooltip: t.approve,
                              icon: const Icon(Icons.check, color: AppColors.success),
                              onPressed: () async {
                                if (await runWrite(context, () => api.post('/documents/${d['id']}/review', {'approve': true}))) reload();
                              },
                            ),
                          if (d['status'] != 'REJECTED')
                            IconButton(
                              tooltip: t.reject,
                              icon: const Icon(Icons.close, color: AppColors.danger),
                              onPressed: () async {
                                if (await runWrite(context, () => api.post('/documents/${d['id']}/review', {'approve': false}))) reload();
                              },
                            ),
                        ],
                      ),
              ),
          ],
        );
      },
    );
  }
}

/// P1-OCC-01: one tenant's page, opened from the Occupants list: Back, Open flat, Call, and the full [TenantProfile].
class OccupantScreen extends StatelessWidget {
  const OccupantScreen({super.key, required this.session, required this.occupantId});

  final AppSession session;
  final String occupantId;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Loaded<Rec>(
      cacheKey: 'occupant:$occupantId',
      load: () async => await db.from('occupants').select('name,phone,flat_id').eq('id', occupantId).single(),
      builder: (context, o, _) {
        final phone = o['phone'] as String?;
        return AdminShell(
          session: session,
          title: o['name'] as String,
          actions: [
            if (phone != null && phone.isNotEmpty)
              OutlinedButton.icon(
                onPressed: () => openUrl('tel:$phone', sameTab: true),
                icon: const Icon(Icons.call_outlined, color: AppColors.success),
                label: Text(t.callTip),
              ),
            FilledButton.icon(
              onPressed: () => context.push('/flats/${o['flat_id']}'),
              icon: const Icon(Icons.door_front_door_outlined),
              label: Text(t.openFlat),
            ),
          ],
          child: ListView(padding: pagePadding, children: [
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const ValueKey('occupantBack'),
                onPressed: () => context.canPop() ? context.pop() : context.go('/occupants'),
                icon: const Icon(Icons.arrow_back),
                label: Text(t.back),
              ),
            ),
            const SizedBox(height: 8),
            AppCard(child: TenantProfile(api: session.api, occupantId: occupantId, shrinkWrap: true)),
          ]),
        );
      },
    );
  }
}

Future<void> showKycDialog(BuildContext context, ApiClient api, String occupantId) => showDialog(
  context: context,
  builder: (context) {
    final t = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(t.tenantProfile),
      content: SizedBox(
        width: 680,
        child: TenantProfile(api: api, occupantId: occupantId, shrinkWrap: true),
      ),
      actions: [
        TextButton(
          onPressed: () async {
            final flat = (await db.from('occupants').select('flat_id').eq('id', occupantId).single())['flat_id'];
            if (context.mounted) {
              Navigator.pop(context);
              context.go('/flats/$flat');
            }
          },
          child: Text(t.openFlat),
        ),
        FilledButton(onPressed: () => Navigator.pop(context), child: Text(t.close)),
      ],
    );
  },
);
