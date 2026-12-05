import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import 'common.dart';
import 'shell.dart';

/// KYC documents the tenant uploads from the resident app.
const kycDocs = ['AADHAAR', 'PAN', 'PHOTO', 'SIGNATURE'];

/// Select fragment for an occupant query: profile flag + live documents (for [kycChip]).
const kycSelect = 'profile_submitted_at,occupant_documents(doc_type,status,deleted_at)';

/// "KYC done / waiting for review / pending" from an occupant row loaded with [kycSelect].
Widget kycChip(AppLocalizations t, Rec o) {
  final docs = {
    for (final d in (o['occupant_documents'] as List? ?? const []).cast<Rec>())
      if (d['deleted_at'] == null && kycDocs.contains(d['doc_type'])) d['doc_type']: d['status'],
  };
  if (o['profile_submitted_at'] == null || docs.length < kycDocs.length || docs.containsValue('REJECTED')) {
    return StatusChip(t.kycPending, ChipTone.neutral);
  }
  return docs.values.every((s) => s == 'APPROVED') ? StatusChip(t.kycVerified, ChipTone.success) : StatusChip(t.kycToReview, ChipTone.warning);
}

/// The tenant's own details and KYC documents (open, approve, reject).
Future<void> showKycDialog(BuildContext context, ApiClient api, String occupantId) => showDialog(
      context: context,
      builder: (context) {
        final t = AppLocalizations.of(context);
        return AlertDialog(
          title: Text(t.kycTitle),
          content: SizedBox(
            width: 560,
            child: Loaded<(Rec, List<Rec>)>(
              load: () async => (
                await db.from('occupants').select().eq('id', occupantId).single(),
                (await db.from('occupant_documents').select().eq('occupant_id', occupantId).isFilter('deleted_at', null)
                        .inFilter('doc_type', kycDocs).order('created_at'))
                    .cast<Rec>(),
              ),
              builder: (context, data, reload) {
                final (o, docs) = data;
                final e = (o['emergency_contact'] as Rec?) ?? const {};
                return ListView(shrinkWrap: true, children: [
                  if (o['profile_submitted_at'] == null) Text(t.kycNotSubmitted, style: const TextStyle(color: AppColors.textMuted)),
                  fact(context, t.fullName, o['name'] as String),
                  fact(context, t.phone, o['phone'] as String? ?? '—'),
                  fact(context, t.email, o['email'] as String? ?? '—'),
                  fact(context, t.permanentAddress, o['permanent_address'] as String? ?? '—'),
                  fact(context, t.occupation, o['occupation'] as String? ?? '—'),
                  fact(context, t.membersCount, '${o['members_count']}'),
                  fact(context, t.emergencyContact, [e['name'], e['phone']].where((s) => s != null && s != '').join(' · ')),
                  if (o['profile_submitted_at'] != null) fact(context, t.submittedOn, fmtDate(o['profile_submitted_at'])),
                  const Divider(height: 24),
                  for (final type in kycDocs)
                    () {
                      final d = docs.where((d) => d['doc_type'] == type).firstOrNull;
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(t.enumLabel(type)),
                        subtitle: Text(d == null ? t.notUploaded : [if (d['id_last4'] != null) 'XXXX ${d['id_last4']}', d['file_name'] ?? ''].join(' · ')),
                        trailing: d == null
                            ? null
                            : Row(mainAxisSize: MainAxisSize.min, children: [
                                StatusChip(t.enumLabel(d['status'] as String), switch (d['status']) {
                                  'APPROVED' => ChipTone.success,
                                  'REJECTED' => ChipTone.danger,
                                  _ => ChipTone.warning,
                                }),
                                IconButton(tooltip: t.open, icon: const Icon(Icons.open_in_new), onPressed: () => openStored(context, api, d['file_key'] as String)),
                                if (d['status'] != 'APPROVED')
                                  IconButton(tooltip: t.approve, icon: const Icon(Icons.check, color: AppColors.success), onPressed: () async {
                                    if (await runWrite(context, () => api.post('/documents/${d['id']}/review', {'approve': true}))) reload();
                                  }),
                                if (d['status'] != 'REJECTED')
                                  IconButton(tooltip: t.reject, icon: const Icon(Icons.close, color: AppColors.danger), onPressed: () async {
                                    if (await runWrite(context, () => api.post('/documents/${d['id']}/review', {'approve': false}))) reload();
                                  }),
                              ]),
                      );
                    }(),
                ]);
              },
            ),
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
