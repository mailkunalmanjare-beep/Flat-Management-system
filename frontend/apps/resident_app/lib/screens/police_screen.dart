import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';

import '../resident_session.dart';
import 'widgets.dart';

/// The 28 states and 8 union territories (Country: India).
const indianStates = [
  'Andaman and Nicobar Islands', 'Andhra Pradesh', 'Arunachal Pradesh', 'Assam', 'Bihar', 'Chandigarh', 'Chhattisgarh',
  'Dadra and Nagar Haveli and Daman and Diu', 'Delhi', 'Goa', 'Gujarat', 'Haryana', 'Himachal Pradesh', 'Jammu and Kashmir',
  'Jharkhand', 'Karnataka', 'Kerala', 'Ladakh', 'Lakshadweep', 'Madhya Pradesh', 'Maharashtra', 'Manipur', 'Meghalaya',
  'Mizoram', 'Nagaland', 'Odisha', 'Puducherry', 'Punjab', 'Rajasthan', 'Sikkim', 'Tamil Nadu', 'Telangana', 'Tripura',
  'Uttar Pradesh', 'Uttarakhand', 'West Bengal',
];
const occupations = ['Service', 'Business', 'Self-employed', 'Professional', 'Student', 'Homemaker', 'Retired', 'Other'];
const relationships = ['Spouse', 'Son', 'Daughter', 'Father', 'Mother', 'Brother', 'Sister', 'Other'];
const idTypes = ['AADHAAR', 'PAN', 'PASSPORT', 'VOTER_ID', 'DRIVING_LICENCE'];

/// P2-RNT-10 (ADR-043): the main tenant applies for police verification; the verification team decides.
class PoliceScreen extends StatefulWidget {
  const PoliceScreen({super.key, required this.session});

  final ResidentSession session;

  @override
  State<PoliceScreen> createState() => _PoliceScreenState();
}

class _PoliceScreenState extends State<PoliceScreen> {
  bool _editing = false;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    final s = widget.session;
    return ResidentShell(
      session: s,
      title: t.policeVerification,
      subtitle: t.policeSubtitle,
      child: !s.isPrimary
          ? ListView(padding: listPadding, children: [Card(child: ListTile(leading: const Icon(Icons.info_outline), title: Text(t.policeMainTenantOnly)))])
          : Loaded<Rec>(
              key: ValueKey('${s.flatId}$_editing'),
              load: () => s.api.get('/resident/police-verification', query: {'flatId': s.flatId!}),
              builder: (context, view, reload) {
                final app = view['application'] as Rec?;
                final status = app?['status'] as String?;
                if (_editing) {
                  return PoliceForm(
                    session: s,
                    prefill: view['prefill'] as Rec,
                    previous: app,
                    onDone: () => setState(() => _editing = false),
                  );
                }
                return ListView(padding: listPadding, children: [
                  if (app == null)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Icon(Icons.local_police_outlined, size: 40, color: AppColors.primary),
                          const SizedBox(height: 12),
                          Text(t.policeIntro),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            key: const ValueKey('applyPolice'),
                            icon: const Icon(Icons.edit_note),
                            label: Text(t.policeApply),
                            onPressed: () => setState(() => _editing = true),
                          ),
                        ]),
                      ),
                    )
                  else ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            Expanded(child: Text(t.policeVerification, style: Theme.of(context).textTheme.titleMedium)),
                            const SizedBox(width: 8),
                            StatusChip(t.policeAppStatus(status!), switch (status) {
                              'APPROVED' => ChipTone.success,
                              'REJECTED' => ChipTone.danger,
                              _ => ChipTone.warning,
                            }),
                          ]),
                          const SizedBox(height: 8),
                          Text(switch (status) {
                            'APPROVED' => t.policeApprovedBody,
                            'REJECTED' => t.policeRejectedBody(app['rejectReason'] as String? ?? ''),
                            _ => t.policeSubmittedBody(fmtDate(app['submittedAt'])),
                          }),
                          const SizedBox(height: 12),
                          if (status == 'APPROVED' && app['certificateKey'] != null)
                            FilledButton.icon(
                              key: const ValueKey('downloadCertificate'),
                              icon: const Icon(Icons.download),
                              label: Text(t.downloadCertificate),
                              onPressed: () => openStored(context, s.api, app['certificateKey'] as String),
                            ),
                          if (status == 'REJECTED')
                            FilledButton.icon(
                              key: const ValueKey('resubmitPolice'),
                              icon: const Icon(Icons.edit),
                              label: Text(t.policeEditResubmit, textAlign: TextAlign.center),
                              onPressed: () => setState(() => _editing = true),
                            ),
                        ]),
                      ),
                    ),
                    const SizedBox(height: 12),
                    PoliceSummary(details: app['details'] as Rec),
                  ],
                ]);
              },
            ),
    );
  }
}

/// Read-only view of what was sent.
class PoliceSummary extends StatelessWidget {
  const PoliceSummary({super.key, required this.details});

  final Rec details;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    final p = (details['personal'] as Map).cast<String, dynamic>();
    String addr(Object? a) {
      if (a == null) return '—';
      final m = (a as Map).cast<String, dynamic>();
      return [m['houseNo'], m['street'], m['colony'], m['city'], m['tehsil'], m['district'], m['state'], m['pincode']]
          .whereType<String>()
          .where((x) => x.isNotEmpty)
          .join(', ')
          .ifEmpty('—');
    }

    final rows = <(String, String)>[
      (t.name, [p['firstName'], p['middleName'], p['lastName']].whereType<String>().where((x) => x.isNotEmpty).join(' ')),
      (t.policeRelative, '${t.relationType(p['relationType'] as String)} ${p['relativeName']}'),
      (t.phone, p['mobile'] as String),
      (t.dateOfBirth, fmtDate(p['dateOfBirth'])),
      (t.gender, t.genderName(p['gender'] as String)),
      (t.occupation, p['occupation'] as String),
      (t.policePurpose, t.tenancyPurpose(p['purpose'] as String)),
      (t.presentAddress, addr(details['present'])),
      (t.previousAddress, addr(details['previous'])),
      (t.permanentAddress, addr(details['permanent'])),
      (t.idDocument, '${t.idTypeName(details['idType'] as String)} ·· ${details['idLast4']}'),
      (t.family, (details['family'] as List? ?? const []).map((f) => '${f['firstName']} (${f['relationship']})').join(', ').ifEmpty('—')),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final (k, v) in rows)
            detailRow(context, k, Text(v)),
        ]),
      ),
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

/// One address block (present / previous / permanent).
class _Addr {
  _Addr([Map? m]) {
    final a = (m ?? const {}).cast<String, dynamic>();
    for (final k in fields) {
      c[k] = TextEditingController(text: a[k] as String? ?? '');
    }
    state = indianStates.contains(a['state']) ? a['state'] as String : null;
    from = a['from'] == null ? null : DateTime.tryParse(a['from'] as String);
    to = a['to'] == null ? null : DateTime.tryParse(a['to'] as String);
  }

  static const fields = ['houseNo', 'street', 'colony', 'city', 'tehsil', 'district', 'policeStation', 'pincode'];
  final c = <String, TextEditingController>{};
  String? state;
  DateTime? from, to;

  bool get isEmpty => c.values.every((x) => x.text.trim().isEmpty) && state == null;

  Map<String, dynamic> toJson() => {
        for (final k in fields) k: c[k]!.text.trim().isEmpty ? null : c[k]!.text.trim(),
        'state': state,
        'from': from == null ? null : isoDate(from!),
        'to': to == null ? null : isoDate(to!),
      };

  void copyFrom(_Addr o) {
    for (final k in fields) {
      c[k]!.text = o.c[k]!.text;
    }
    state = o.state;
  }
}

class _Member {
  _Member([Map? m]) {
    final a = (m ?? const {}).cast<String, dynamic>();
    first.text = a['firstName'] as String? ?? '';
    last.text = a['lastName'] as String? ?? '';
    mobile.text = (a['mobile'] as String? ?? '').replaceFirst('+91', '');
    last4.text = a['idLast4'] as String? ?? '';
    relationship = a['relationship'] as String?;
    idType = a['idType'] as String?;
    dob = a['dateOfBirth'] == null ? null : DateTime.tryParse(a['dateOfBirth'] as String);
  }

  final first = TextEditingController(), last = TextEditingController(), mobile = TextEditingController(), last4 = TextEditingController();
  String? relationship, idType;
  DateTime? dob;
}

/// The 4-step application (personal · addresses · family · documents), modelled on the state police form.
class PoliceForm extends StatefulWidget {
  const PoliceForm({super.key, required this.session, required this.prefill, required this.onDone, this.previous});

  final ResidentSession session;
  final Rec prefill;
  final Rec? previous; // a rejected application to fix
  final VoidCallback onDone;

  @override
  State<PoliceForm> createState() => PoliceFormState();
}

class PoliceFormState extends State<PoliceForm> {
  final _forms = List.generate(4, (_) => GlobalKey<FormState>());
  int _step = 0;
  bool _busy = false, _sameAsPresent = false, _confirm = false;

  late final Rec _d = (widget.previous?['details'] as Map?)?.cast<String, dynamic>() ?? const {};
  late final Rec _p = (_d['personal'] as Map?)?.cast<String, dynamic>() ?? const {};
  late final _names = (widget.prefill['name'] as String? ?? '').trim().split(RegExp(r'\s+'));
  late final _first = TextEditingController(text: _p['firstName'] as String? ?? _names.first);
  late final _middle = TextEditingController(text: _p['middleName'] as String? ?? (_names.length > 2 ? _names.sublist(1, _names.length - 1).join(' ') : ''));
  late final _last = TextEditingController(text: _p['lastName'] as String? ?? (_names.length > 1 ? _names.last : ''));
  late final _relative = TextEditingController(text: _p['relativeName'] as String? ?? '');
  late final _mobile = TextEditingController(
      text: ((_p['mobile'] ?? widget.prefill['phone']) as String? ?? '').replaceFirst('+91', ''));
  late String? _relationType = _p['relationType'] as String?;
  late String? _purpose = _p['purpose'] as String? ?? 'RESIDENTIAL';
  late String? _occupation = _p['occupation'] as String?;
  late String? _gender = (_p['gender'] ?? widget.prefill['gender']) as String?;
  late DateTime? _dob = DateTime.tryParse((_p['dateOfBirth'] ?? widget.prefill['dateOfBirth'] ?? '') as String);

  late final _present = _Addr(_d['present'] as Map? ??
      {
        'houseNo': widget.prefill['flat'],
        'street': widget.prefill['address'],
        'city': widget.prefill['city'],
        'state': widget.prefill['state'],
        'pincode': widget.prefill['pincode'],
      });
  late final _previous = _Addr(_d['previous'] as Map?);
  late final _permanent = _Addr(_d['permanent'] as Map?);
  late final _family = [for (final m in (_d['family'] as List? ?? const [])) _Member(m as Map)];
  late String? _idType = _d['idType'] as String?;
  late final _idLast4 = TextEditingController(text: _d['idLast4'] as String? ?? '');
  late String? _photoKey = widget.previous?['photoKey'] as String?;
  late String? _idDocKey = widget.previous?['idDocKey'] as String?;
  String? _photoName, _idDocName;

  String? _req(String? v) => (v ?? '').trim().isEmpty ? l10n(context).required : null;

  String? _mobileCheck(String? v, {bool required = true}) {
    final s = (v ?? '').trim();
    if (s.isEmpty) return required ? l10n(context).required : null;
    return indianMobile(s) == null ? l10n(context).phoneInvalid : null;
  }

  Widget _field(TextEditingController c, String label, {String? Function(String?)? validator, String? prefix, Key? key}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(key: key, controller: c, decoration: InputDecoration(labelText: label, prefixText: prefix), validator: validator),
      );

  Widget _drop<T>(String label, T? value, List<(T, String)> items, ValueChanged<T?> onChanged, {bool required = true, Key? key}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: DropdownButtonFormField<T>(
          key: key,
          initialValue: value,
          isExpanded: true,
          style: Theme.of(context).textTheme.bodyLarge,
          decoration: InputDecoration(labelText: label),
          items: [for (final (v, l) in items) DropdownMenuItem(value: v, child: Text(l, overflow: TextOverflow.ellipsis))],
          onChanged: onChanged,
          validator: (v) => required && v == null ? l10n(context).required : null,
        ),
      );

  Widget _date(String label, DateTime? value, ValueChanged<DateTime> onPick, {bool required = true, Key? key}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: FormField<DateTime>(
          key: key,
          initialValue: value,
          validator: (_) => required && value == null ? l10n(context).required : null,
          builder: (f) => InkWell(
            onTap: () async {
              final now = DateTime.now();
              final p = await showDatePicker(context: context, firstDate: DateTime(1920), lastDate: now, initialDate: value ?? DateTime(now.year - 25));
              if (p != null) {
                onPick(p);
                f.didChange(p);
              }
            },
            child: InputDecorator(
              decoration: InputDecoration(labelText: label, errorText: f.errorText, suffixIcon: const Icon(Icons.event)),
              child: Text(value == null ? '' : fmtDate(isoDate(value))),
            ),
          ),
        ),
      );

  Widget _address(_Addr a, {required bool required, bool dates = false}) {
    final t = l10n(context);
    String? need(String? v) => required ? _req(v) : null;
    return Column(children: [
      _field(a.c['houseNo']!, t.houseNo),
      _field(a.c['street']!, t.streetName),
      _field(a.c['colony']!, t.colony),
      _field(a.c['city']!, '${t.cityTown} *', validator: need),
      _field(a.c['tehsil']!, t.tehsil),
      _drop<String>('${t.stateName} *', a.state, [for (final s in indianStates) (s, s)], (v) => setState(() => a.state = v), required: required),
      _field(a.c['district']!, '${t.district} *', validator: need),
      _field(a.c['policeStation']!, '${t.policeStation} *', validator: need),
      _field(a.c['pincode']!, t.pincode,
          validator: (v) => (v ?? '').trim().isEmpty || RegExp(r'^[1-9]\d{5}$').hasMatch(v!.trim()) ? null : t.invalidPincode),
      if (dates) ...[
        _date(t.dateOfOccupancy, a.from, (d) => setState(() => a.from = d), required: false),
        _date(t.dateOfLeaving, a.to, (d) => setState(() => a.to = d), required: false),
      ],
    ]);
  }

  Future<void> _upload(bool photo) async {
    final r = await pickAndUpload(context, widget.session.api, 'police', imagesOnly: photo);
    if (r == null) return;
    setState(() {
      if (photo) {
        _photoKey = r.key;
        _photoName = r.name;
      } else {
        _idDocKey = r.key;
        _idDocName = r.name;
      }
    });
  }

  /// The request body (also used by tests).
  Map<String, dynamic> body() => {
        'flatId': widget.session.flatId,
        'photoKey': _photoKey,
        'idDocKey': _idDocKey,
        'details': {
          'personal': {
            'firstName': _first.text.trim(),
            'middleName': _middle.text.trim().isEmpty ? null : _middle.text.trim(),
            'lastName': _last.text.trim().isEmpty ? null : _last.text.trim(),
            'relativeName': _relative.text.trim(),
            'relationType': _relationType,
            'mobile': indianMobile(_mobile.text),
            'purpose': _purpose,
            'occupation': _occupation,
            'gender': _gender,
            'dateOfBirth': _dob == null ? null : isoDate(_dob!),
          },
          'present': _present.toJson(),
          'previous': _previous.isEmpty ? null : _previous.toJson(),
          'permanent': (_sameAsPresent ? _present : _permanent).toJson(),
          'family': [
            for (final m in _family)
              {
                'firstName': m.first.text.trim(),
                'lastName': m.last.text.trim().isEmpty ? null : m.last.text.trim(),
                'relationship': m.relationship,
                'dateOfBirth': m.dob == null ? null : isoDate(m.dob!),
                'mobile': m.mobile.text.trim().isEmpty ? null : indianMobile(m.mobile.text),
                'idType': m.idType,
                'idLast4': m.last4.text.trim().isEmpty ? null : m.last4.text.trim().toUpperCase(),
              },
          ],
          'idType': _idType,
          'idLast4': _idLast4.text.trim().toUpperCase(),
        },
      };

  Future<void> _submit() async {
    final t = l10n(context);
    for (var i = 0; i < 4; i++) {
      if (!_forms[i].currentState!.validate()) {
        setState(() => _step = i);
        toast(context, t.fixHighlighted);
        return;
      }
    }
    if (_photoKey == null || _idDocKey == null) {
      toast(context, t.policeFilesNeeded);
      return;
    }
    if (!_confirm) {
      toast(context, t.policeConfirmNeeded);
      return;
    }
    setState(() => _busy = true);
    final ok = await runWrite(context, () => widget.session.api.post('/resident/police-verification', body()));
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(backgroundColor: AppColors.success, content: Text(t.policeSubmitted)));
      widget.onDone();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    Step step(int i, String title, List<Widget> children) => Step(
          title: Text(title),
          isActive: _step >= i,
          state: _step > i ? StepState.complete : StepState.indexed,
          content: Form(key: _forms[i], child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const SizedBox(height: 8), // the stepper cuts off the first field's label without it
                ...children,
              ])),
        );
    return Stepper(
      currentStep: _step,
      onStepTapped: (i) => setState(() => _step = i),
      onStepCancel: _step == 0 ? widget.onDone : () => setState(() => _step--),
      onStepContinue: () {
        if (!_forms[_step].currentState!.validate()) return;
        if (_step < 3) {
          setState(() => _step++);
        } else {
          _submit();
        }
      },
      controlsBuilder: (context, d) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Row(children: [
          FilledButton(
            key: ValueKey('policeNext${d.stepIndex}'),
            onPressed: _busy ? null : d.onStepContinue,
            child: Text(d.stepIndex == 3 ? t.policeSubmit : t.next),
          ),
          const SizedBox(width: 8),
          TextButton(onPressed: _busy ? null : d.onStepCancel, child: Text(d.stepIndex == 0 ? t.cancel : t.back)),
        ]),
      ),
      steps: [
        step(0, t.personalInfo, [
          _field(_first, '${t.firstName} *', validator: _req, key: const ValueKey('policeFirst')),
          _field(_middle, t.middleName),
          _field(_last, t.lastName),
          _drop<String>('${t.policeRelationType} *', _relationType, [for (final r in const ['S_O', 'D_O', 'W_O', 'C_O']) (r, t.relationType(r))],
              (v) => setState(() => _relationType = v)),
          _field(_relative, '${t.policeRelative} *', validator: _req, key: const ValueKey('policeRelative')),
          _field(_mobile, '${t.phone} *', prefix: '+91 ', validator: _mobileCheck),
          _drop<String>('${t.policePurpose} *', _purpose, [for (final p in const ['RESIDENTIAL', 'COMMERCIAL']) (p, t.tenancyPurpose(p))],
              (v) => setState(() => _purpose = v)),
          _drop<String>('${t.occupation} *', _occupation, [for (final o in occupations) (o, o)], (v) => setState(() => _occupation = v)),
          _drop<String>('${t.gender} *', _gender, [for (final g in const ['M', 'F', 'T']) (g, t.genderName(g))], (v) => setState(() => _gender = v)),
          _date('${t.dateOfBirth} *', _dob, (d) => setState(() => _dob = d)),
        ]),
        step(1, t.addresses, [
          Text(t.presentAddress, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          _address(_present, required: true),
          const Divider(height: 32),
          Text('${t.previousAddress} (${t.optional})', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          _address(_previous, required: false, dates: true),
          const Divider(height: 32),
          Text(t.permanentAddress, style: Theme.of(context).textTheme.titleSmall),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _sameAsPresent,
            title: Text(t.sameAsPresent),
            onChanged: (v) => setState(() => _sameAsPresent = v ?? false),
          ),
          if (!_sameAsPresent) _address(_permanent, required: true),
        ]),
        step(2, t.familyMembers, [
          Text(t.familyHelp, style: const TextStyle(color: AppColors.textMuted)),
          const SizedBox(height: 8),
          for (final (i, m) in _family.indexed)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(child: Text('${t.member} ${i + 1}', style: Theme.of(context).textTheme.titleSmall)),
                    IconButton(tooltip: t.remove, icon: const Icon(Icons.delete_outline), onPressed: () => setState(() => _family.removeAt(i))),
                  ]),
                  _field(m.first, '${t.firstName} *', validator: _req),
                  _field(m.last, t.lastName),
                  _drop<String>('${t.relationship} *', m.relationship, [for (final r in relationships) (r, r)],
                      (v) => setState(() => m.relationship = v)),
                  _date('${t.dateOfBirth} *', m.dob, (d) => setState(() => m.dob = d)),
                  _field(m.mobile, t.phone, prefix: '+91 ', validator: (v) => _mobileCheck(v, required: false)),
                  _drop<String>(t.idDocument, m.idType, [for (final d in idTypes) (d, t.idTypeName(d))], (v) => setState(() => m.idType = v),
                      required: false),
                  _field(m.last4, t.idLast4,
                      validator: (v) => (v ?? '').trim().isEmpty || RegExp(r'^[0-9A-Za-z]{4}$').hasMatch(v!.trim()) ? null : t.idLast4Rule),
                ]),
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              key: const ValueKey('addMember'),
              icon: const Icon(Icons.person_add_alt),
              label: Text(t.addMember),
              onPressed: _family.length >= 20 ? null : () => setState(() => _family.add(_Member())),
            ),
          ),
        ]),
        step(3, t.documentsAndSubmit, [
          _drop<String>('${t.idDocument} *', _idType, [for (final d in idTypes) (d, t.idTypeName(d))], (v) => setState(() => _idType = v)),
          _field(_idLast4, '${t.idLast4} *',
              validator: (v) => RegExp(r'^[0-9A-Za-z]{4}$').hasMatch((v ?? '').trim()) ? null : t.idLast4Rule),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(_photoKey == null ? Icons.add_a_photo_outlined : Icons.check_circle, color: _photoKey == null ? null : AppColors.success),
            title: Text('${t.tenantPhoto} *'),
            subtitle: Text(_photoName ?? (_photoKey == null ? t.imageRule : t.uploaded)),
            trailing: OutlinedButton(onPressed: () => _upload(true), child: Text(_photoKey == null ? t.upload : t.replace)),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(_idDocKey == null ? Icons.upload_file : Icons.check_circle, color: _idDocKey == null ? null : AppColors.success),
            title: Text('${t.idScan} *'),
            subtitle: Text(_idDocName ?? (_idDocKey == null ? t.fileRule : t.uploaded)),
            trailing: OutlinedButton(onPressed: () => _upload(false), child: Text(_idDocKey == null ? t.upload : t.replace)),
          ),
          CheckboxListTile(
            key: const ValueKey('policeConfirm'),
            contentPadding: EdgeInsets.zero,
            value: _confirm,
            title: Text(t.policeDeclaration),
            onChanged: (v) => setState(() => _confirm = v ?? false),
          ),
        ]),
      ],
    );
  }
}
