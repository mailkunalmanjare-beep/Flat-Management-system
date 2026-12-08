import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';

import '../resident_session.dart';
import 'home_screen.dart' show KycBanner;
import 'widgets.dart';

/// The four KYC documents a tenant uploads; the owner reviews them on the flat page.
const kycDocs = ['AADHAAR', 'PAN', 'PHOTO', 'SIGNATURE'];

/// Also accepted, not required.
const optionalDocs = ['PASSPORT', 'POLICE_VERIFICATION'];

/// Loads the tenant's occupant row and their live KYC documents (RLS: own rows only).
Future<(Rec, Map<String, Rec>)> loadKyc(ResidentSession s) async {
  final occ = await db.from('occupants')
      .select('name, phone, email, permanent_address, occupation, members_count, emergency_contact, profile_submitted_at, '
          'date_of_birth, gender, police_station, police_verification_ref, police_verification_status, kyc_status, kyc_reject_reason')
      .eq('id', s.occupantId!).single();
  final docs = await db.from('occupant_documents').select('id, doc_type, file_key, file_name, id_last4, status')
      .eq('occupant_id', s.occupantId!).isFilter('deleted_at', null).inFilter('doc_type', [...kycDocs, ...optionalDocs]);
  return (occ, {for (final d in docs.cast<Rec>()) d['doc_type'] as String: d});
}

/// Profile is complete once details are submitted and all four documents are uploaded (not rejected).
bool kycComplete(Rec occ, Map<String, Rec> docs) =>
    occ['profile_submitted_at'] != null && kycDocs.every((t) => docs[t] != null && docs[t]!['status'] != 'REJECTED');

/// KYC: the tenant fills in their details and uploads Aadhaar, PAN, photo and signature.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.session});

  final ResidentSession session;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  /// After the details are saved the page scrolls to the documents, the next step.
  final _docsKey = GlobalKey();
  bool _scrollToDocs = false;

  ResidentSession get session => widget.session;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    return ResidentShell(
      session: session,
      title: t.myProfile,
      tab: 4,
      child: Loaded(
        key: ValueKey(session.flatId),
        load: () => loadKyc(session),
        builder: (context, data, reload) {
          final (occ, docs) = data;
          if (_scrollToDocs) {
            _scrollToDocs = false;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              final c = _docsKey.currentContext;
              if (c != null) Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 400), curve: Curves.easeOut);
            });
          }
          return ListView(padding: listPadding, children: [
            KycBanner(status: occ['kyc_status'] as String? ?? 'NOT_SUBMITTED', reason: occ['kyc_reject_reason'] as String?),
            if (occ['kyc_status'] == 'NOT_SUBMITTED') Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(t.kycIntro, style: Theme.of(context).textTheme.bodySmall),
            ),
            sectionTitle(context, t.yourDetails),
            _DetailsForm(session: session, occ: occ, onSaved: reload, onDetailsSaved: () {
              _scrollToDocs = true;
              reload();
            }),
            KeyedSubtree(key: _docsKey, child: sectionTitle(context, t.kycDocuments)),
            for (final type in kycDocs)
              _DocCard(session: session, type: type, doc: docs[type], onSaved: reload, approved: occ['kyc_status'] == 'APPROVED'),
            sectionTitle(context, t.optionalDocuments),
            for (final type in optionalDocs) _DocCard(session: session, type: type, doc: docs[type], onSaved: reload),
          ]);
        },
      ),
    );
  }
}

class _DetailsForm extends StatefulWidget {
  const _DetailsForm({required this.session, required this.occ, required this.onSaved, required this.onDetailsSaved});

  final ResidentSession session;
  final Rec occ;
  final VoidCallback onSaved, onDetailsSaved;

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
  late final _station = TextEditingController(text: widget.occ['police_station'] as String?);
  late final _policeRef = TextEditingController(text: widget.occ['police_verification_ref'] as String?);
  late DateTime? _dob = DateTime.tryParse(widget.occ['date_of_birth'] as String? ?? '');
  late String? _gender = widget.occ['gender'] as String?;

  /// Saved profiles show a summary; Edit opens the form again.
  late bool _editing = widget.occ['profile_submitted_at'] == null;
  bool _busy = false;

  Future<void> _save() async {
    final t = l10n(context);
    // a wrong field may be off screen: say so and scroll to it
    final bad = _form.currentState!.validateGranularly();
    if (bad.isNotEmpty) {
      Scrollable.ensureVisible(bad.first.context, duration: const Duration(milliseconds: 300), alignment: 0.2);
      toast(context, t.fixHighlighted);
      return;
    }
    setState(() => _busy = true);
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
          'dateOfBirth': _dob == null ? null : _dob!.toIso8601String().substring(0, 10),
          'gender': _gender ?? '',
          'policeStation': _station.text.trim(),
          'policeVerificationRef': _policeRef.text.trim(),
        }));
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (ok) _editing = false;
    });
    if (!ok) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: AppColors.success, content: Text(t.detailsSaved)));
    widget.onDetailsSaved();
  }

  /// ADR-027: upload an Aadhaar photo; the server reads its QR code and the form fills in. The photo is kept as the Aadhaar document.
  Future<void> _autofill() async {
    final t = l10n(context);
    final f = await pickAndUpload(context, widget.session.api, 'documents', imagesOnly: true);
    if (f == null || !mounted) return;
    Map<String, dynamic>? a;
    await runWrite(context, () async => a = await widget.session.api.post('/kyc/aadhaar-qr', {'fileKey': f.key}));
    if (!mounted) return;
    await runWrite(context, () => widget.session.api.post('/resident/documents',
        {'flatId': widget.session.flatId, 'docType': 'AADHAAR', 'fileKey': f.key, 'fileName': f.name, 'idLast4': a?['last4'] ?? ''}));
    if (a != null && mounted) {
      setState(() {
        if (a!['name'] != null) _name.text = a!['name'] as String;
        if (a!['address'] != null) _address.text = a!['address'] as String;
        _dob = DateTime.tryParse(a!['dateOfBirth'] as String? ?? '') ?? _dob;
        _gender = a!['gender'] as String? ?? _gender;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.aadhaarFilled)));
    }
    widget.onSaved();
  }

  static String _ten(Object? p) => (p as String? ?? '').replaceFirst('+91', '');
  static String? _plus91(String s) => s.trim().isEmpty ? null : '+91${s.trim()}';

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    String? phoneCheck(String? v) => v == null || v.isEmpty || RegExp(r'^[6-9]\d{9}$').hasMatch(v) ? null : t.phoneInvalid;
    if (!_editing) {
      return DetailsSummary(
        occ: widget.occ,
        onEdit: () async {
          // ADR-036: changing an approved KYC sends it back to the owner
          if (widget.occ['kyc_status'] == 'APPROVED' && !await askReapproval(context)) return;
          if (mounted) setState(() => _editing = true);
        },
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _form,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            OutlinedButton.icon(icon: const Icon(Icons.qr_code_scanner), label: Text(t.autofillAadhaar), onPressed: _autofill),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 6, 4, 12),
              child: Text(t.autofillHint, style: Theme.of(context).textTheme.bodySmall),
            ),
            field(_name, t.name, validator: (v) => v == null || v.trim().isEmpty ? t.required : null),
            field(_phone, t.phone, type: TextInputType.phone, validator: phoneCheck),
            field(_email, t.email, type: TextInputType.emailAddress),
            field(_address, t.permanentAddress, maxLines: 3),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(children: [
                Expanded(
                  child: InkWell(
                    onTap: () async {
                      final d = await showDatePicker(
                          context: context, initialDate: _dob ?? DateTime(1995), firstDate: DateTime(1900), lastDate: DateTime.now());
                      if (d != null) setState(() => _dob = d);
                    },
                    child: InputDecorator(
                      decoration: InputDecoration(labelText: t.dateOfBirth, suffixIcon: const Icon(Icons.calendar_today_outlined)),
                      child: Text(_dob == null ? '' : fmtDate(_dob!.toIso8601String())),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    key: ValueKey(_gender),
                    initialValue: _gender,
                    decoration: InputDecoration(labelText: t.gender),
                    items: [for (final g in const ['M', 'F', 'T']) DropdownMenuItem(value: g, child: Text(t.genderName(g)))],
                    onChanged: (v) => setState(() => _gender = v),
                  ),
                ),
              ]),
            ),
            field(_occupation, t.occupation),
            field(_members, t.membersCount, type: TextInputType.number,
                validator: (v) => (int.tryParse(v ?? '') ?? 0) >= 1 ? null : t.required),
            field(_eName, t.emergencyName),
            field(_ePhone, t.emergencyPhone, type: TextInputType.phone, validator: phoneCheck),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
              child: Row(children: [
                Expanded(child: Text(t.policeVerification, style: Theme.of(context).textTheme.titleSmall)),
                StatusChip(t.policeStatus(widget.occ['police_verification_status'] as String? ?? 'NOT_STARTED'),
                    widget.occ['police_verification_status'] == 'VERIFIED' ? ChipTone.success : ChipTone.neutral),
              ]),
            ),
            field(_station, t.policeStation),
            field(_policeRef, t.policeRef),
            const SizedBox(height: 8),
            FilledButton(
              key: const ValueKey('saveDetails'),
              onPressed: _busy ? null : _save,
              child: _busy
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text(t.saveDetails),
            ),
          ]),
        ),
      ),
    );
  }
}

/// ADR-036: warn before a change that sends an approved KYC back to the owner.
Future<bool> askReapproval(BuildContext context) async {
  final t = l10n(context);
  return await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
          title: Text(t.kycVerified),
          content: Text(t.reapprovalWarning),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: Text(t.cancel)),
            FilledButton(key: const ValueKey('reapprovalOk'), onPressed: () => Navigator.pop(d, true), child: Text(t.continueLabel)),
          ],
        ),
      ) ??
      false;
}

/// The saved details, read-only, with an Edit button (P2-RES KYC).
class DetailsSummary extends StatelessWidget {
  const DetailsSummary({super.key, required this.occ, required this.onEdit});

  final Rec occ;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    final e = (occ['emergency_contact'] as Rec?) ?? const {};
    String v(Object? x) => x == null || '$x'.trim().isEmpty ? '—' : '$x';
    final dob = occ['date_of_birth'] as String?;
    final gender = occ['gender'] as String?;
    final rows = [
      (t.name, v(occ['name'])),
      (t.phone, v(occ['phone'])),
      (t.email, v(occ['email'])),
      (t.permanentAddress, v(occ['permanent_address'])),
      (t.dateOfBirth, dob == null ? '—' : fmtDate(dob)),
      (t.gender, gender == null || gender.isEmpty ? '—' : t.genderName(gender)),
      (t.occupation, v(occ['occupation'])),
      (t.membersCount, v(occ['members_count'])),
      (t.emergencyName, [e['name'], e['phone']].where((x) => x != null && '$x'.isNotEmpty).join(' · ').ifEmpty('—')),
      (t.policeStation, v(occ['police_station'])),
      (t.policeRef, v(occ['police_verification_ref'])),
      (t.policeVerification, t.policeStatus(occ['police_verification_status'] as String? ?? 'NOT_STARTED')),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Icon(Icons.check_circle, color: AppColors.success),
            const SizedBox(width: 8),
            Expanded(child: Text(t.detailsSaved, style: Theme.of(context).textTheme.titleSmall)),
            TextButton.icon(
              key: const ValueKey('editDetails'),
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: Text(t.editDetails),
            ),
          ]),
          const Divider(height: 20),
          for (final (label, value) in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 140, child: Text(label, style: const TextStyle(color: AppColors.textMuted, fontSize: 13))),
                Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w500))),
              ]),
            ),
        ]),
      ),
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

/// One KYC document: status, open, and upload / replace (Aadhaar and PAN also ask for the last 4 characters).
class _DocCard extends StatelessWidget {
  const _DocCard({required this.session, required this.type, required this.doc, required this.onSaved, this.approved = false});

  final ResidentSession session;
  final String type;
  final Rec? doc;
  final VoidCallback onSaved;

  /// The KYC is approved: replacing a document needs the owner's approval again.
  final bool approved;

  bool get _hasNumber => type == 'AADHAAR' || type == 'PAN' || type == 'PASSPORT';

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    final d = doc;
    return Card(
      child: ListTile(
        leading: Icon(switch (type) {
          'PHOTO' => Icons.face_outlined,
          'SIGNATURE' => Icons.draw_outlined,
          'POLICE_VERIFICATION' => Icons.local_police_outlined,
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
    if (approved && !await askReapproval(context)) return;
    if (!context.mounted) return;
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
