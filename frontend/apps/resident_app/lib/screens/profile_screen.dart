import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';

import '../resident_session.dart';
import 'widgets.dart';

/// The four KYC documents a tenant uploads; the owner reviews them on the flat page.
const kycDocs = ['AADHAAR', 'PAN', 'PHOTO', 'SIGNATURE'];

/// Loads the tenant's occupant row and their live KYC documents (RLS: own rows only).
Future<(Rec, Map<String, Rec>)> loadKyc(ResidentSession s) async {
  final occ = await db.from('occupants')
      .select('name, phone, email, permanent_address, occupation, members_count, emergency_contact, profile_submitted_at')
      .eq('id', s.occupantId!).single();
  final docs = await db.from('occupant_documents').select('id, doc_type, file_key, file_name, id_last4, status')
      .eq('occupant_id', s.occupantId!).isFilter('deleted_at', null).inFilter('doc_type', kycDocs);
  return (occ, {for (final d in docs.cast<Rec>()) d['doc_type'] as String: d});
}

/// Profile is complete once details are submitted and all four documents are uploaded (not rejected).
bool kycComplete(Rec occ, Map<String, Rec> docs) =>
    occ['profile_submitted_at'] != null && kycDocs.every((t) => docs[t] != null && docs[t]!['status'] != 'REJECTED');

/// KYC: the tenant fills in their details and uploads Aadhaar, PAN, photo and signature.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.session});

  final ResidentSession session;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    return ResidentShell(
      session: session,
      title: t.myProfile,
      child: Loaded(
        key: ValueKey(session.flatId),
        load: () => loadKyc(session),
        builder: (context, data, reload) {
          final (occ, docs) = data;
          return ListView(padding: listPadding, children: [
            if (!kycComplete(occ, docs)) Card(color: AppColors.warningSoft, child: ListTile(leading: const Icon(Icons.info_outline), title: Text(t.kycIntro))),
            sectionTitle(context, t.yourDetails),
            _DetailsForm(session: session, occ: occ, onSaved: reload),
            sectionTitle(context, t.kycDocuments),
            for (final type in kycDocs) _DocCard(session: session, type: type, doc: docs[type], onSaved: reload),
          ]);
        },
      ),
    );
  }
}

class _DetailsForm extends StatefulWidget {
  const _DetailsForm({required this.session, required this.occ, required this.onSaved});

  final ResidentSession session;
  final Rec occ;
  final VoidCallback onSaved;

  @override
  State<_DetailsForm> createState() => _DetailsFormState();
}

class _DetailsFormState extends State<_DetailsForm> {
  final _form = GlobalKey<FormState>();
  late final Rec _e = (widget.occ['emergency_contact'] as Rec?) ?? const {};
  late final _name = TextEditingController(text: widget.occ['name'] as String?);
  late final _phone = TextEditingController(text: _ten(widget.occ['phone']));
  late final _email = TextEditingController(text: widget.occ['email'] as String?);
  late final _address = TextEditingController(text: widget.occ['permanent_address'] as String?);
  late final _occupation = TextEditingController(text: widget.occ['occupation'] as String?);
  late final _members = TextEditingController(text: '${widget.occ['members_count'] ?? 1}');
  late final _eName = TextEditingController(text: _e['name'] as String?);
  late final _ePhone = TextEditingController(text: _ten(_e['phone']));

  static String _ten(Object? p) => (p as String? ?? '').replaceFirst('+91', '');
  static String? _plus91(String s) => s.trim().isEmpty ? null : '+91${s.trim()}';

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    String? phoneCheck(String? v) => v == null || v.isEmpty || RegExp(r'^[6-9]\d{9}$').hasMatch(v) ? null : t.phoneInvalid;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            field(_name, t.name, validator: (v) => v == null || v.trim().isEmpty ? t.required : null),
            field(_phone, t.phone, type: TextInputType.phone, validator: phoneCheck),
            field(_email, t.email, type: TextInputType.emailAddress),
            field(_address, t.permanentAddress, maxLines: 3),
            field(_occupation, t.occupation),
            field(_members, t.membersCount, type: TextInputType.number,
                validator: (v) => (int.tryParse(v ?? '') ?? 0) >= 1 ? null : t.required),
            field(_eName, t.emergencyName),
            field(_ePhone, t.emergencyPhone, type: TextInputType.phone, validator: phoneCheck),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: () async {
                if (!_form.currentState!.validate()) return;
                final ok = await runWrite(context, () => widget.session.api.post('/resident/profile', {
                      'flatId': widget.session.flatId,
                      'name': _name.text.trim(),
                      'phone': _plus91(_phone.text),
                      'email': _email.text.trim(),
                      'permanentAddress': _address.text.trim(),
                      'occupation': _occupation.text.trim(),
                      'membersCount': int.parse(_members.text),
                      'emergencyName': _eName.text.trim(),
                      'emergencyPhone': _plus91(_ePhone.text),
                    }));
                if (ok) widget.onSaved();
              },
              child: Text(t.saveDetails),
            ),
          ]),
        ),
      ),
    );
  }
}

/// One KYC document: status, open, and upload / replace (Aadhaar and PAN also ask for the last 4 characters).
class _DocCard extends StatelessWidget {
  const _DocCard({required this.session, required this.type, required this.doc, required this.onSaved});

  final ResidentSession session;
  final String type;
  final Rec? doc;
  final VoidCallback onSaved;

  bool get _hasNumber => type == 'AADHAAR' || type == 'PAN';

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    final d = doc;
    return Card(
      child: ListTile(
        leading: Icon(switch (type) {
          'PHOTO' => Icons.face_outlined,
          'SIGNATURE' => Icons.draw_outlined,
          _ => Icons.badge_outlined,
        }),
        title: Text(t.docType(type)),
        subtitle: Text(d == null
            ? t.notUploaded
            : [if (d['id_last4'] != null) 'XXXX ${d['id_last4']}', d['file_name'] ?? ''].where((s) => s != '').join(' · ')),
        onTap: d == null ? null : () => openStored(context, session.api, d['file_key'] as String),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          if (d != null)
            StatusChip(t.docStatus(d['status'] as String), switch (d['status']) {
              'APPROVED' => ChipTone.success,
              'REJECTED' => ChipTone.danger,
              _ => ChipTone.warning,
            }),
          IconButton(
            tooltip: d == null ? t.upload : t.replace,
            icon: Icon(d == null ? Icons.upload_file : Icons.refresh),
            onPressed: () => _upload(context),
          ),
        ]),
      ),
    );
  }

  Future<void> _upload(BuildContext context) async {
    final t = l10n(context);
    final last4 = TextEditingController();
    if (_hasNumber) {
      var ok = false;
      await formDialog(context, title: t.docType(type), saveLabel: t.next, children: [
        Text(t.last4Hint),
        field(last4, t.last4, validator: (v) => RegExp(r'^[0-9A-Za-z]{4}$').hasMatch(v ?? '') ? null : t.last4Hint),
      ], onSave: () async => ok = RegExp(r'^[0-9A-Za-z]{4}$').hasMatch(last4.text.trim()));
      if (!ok) return;
    }
    if (!context.mounted) return;
    final f = await pickAndUpload(context, session.api, 'documents', imagesOnly: type == 'PHOTO' || type == 'SIGNATURE');
    if (f == null || !context.mounted) return;
    final ok = await runWrite(context, () => session.api.post('/resident/documents', {
          'flatId': session.flatId,
          'docType': type,
          'fileKey': f.key,
          'fileName': f.name,
          if (_hasNumber) 'idLast4': last4.text.trim().toUpperCase(),
        }));
    if (ok) onSaved();
  }
}
