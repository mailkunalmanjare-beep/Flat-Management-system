import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import '../validators.dart';
import 'common.dart';
import 'shell.dart';

/// Every live flat with its property and block, for pickers.
Future<List<Rec>> allFlats() async => (await db
        .from('flats')
        .select('id,number,status,area_sqft,property_id,blocks(name),properties(name)')
        .isFilter('deleted_at', null)
        .order('number'))
    .cast<Rec>();

Widget flatPicker(BuildContext context, List<Rec> flats, String? value, ValueChanged<String?> onChanged) =>
    DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: AppLocalizations.of(context).flat),
      items: [
        for (final f in flats)
          DropdownMenuItem(value: f['id'] as String, child: Text('${(f['properties'] as Map)['name']} · ${flatLabel(f)}')),
      ],
      onChanged: onChanged,
      validator: (v) => v == null ? AppLocalizations.of(context).required : null,
    );

String _phoneIn(String? e164) => e164 == null ? '' : e164.replaceFirst('+91', '');

String? _phoneOut(String v) => v.trim().isEmpty ? null : Rules.indianMobile(v);

/// Documents the occupant form can attach; Aadhaar, PAN and passport also take the last 4 characters.
const formDocs = ['AADHAAR', 'PAN', 'PASSPORT', 'PHOTO', 'SIGNATURE', 'POLICE_VERIFICATION', 'AGREEMENT'];
const numberedDocs = {'AADHAAR', 'PAN', 'PASSPORT'};

/// P1-OCC-01 add / edit occupant: personal details, address, emergency contact, police verification and documents.
/// Uploading an Aadhaar photo reads its QR code and fills name, date of birth, gender, address (ADR-027).
Future<bool> occupantDialog(BuildContext context, ApiClient api, {String? flatId, Rec? occupant}) async {
  final t = AppLocalizations.of(context);
  final flats = flatId == null && occupant == null ? await allFlats() : const <Rec>[];
  if (!context.mounted) return false;
  final emergency = (occupant?['emergency_contact'] as Map?) ?? const {};
  final name = TextEditingController(text: occupant?['name'] as String?);
  final phone = TextEditingController(text: _phoneIn(occupant?['phone'] as String?));
  final email = TextEditingController(text: occupant?['email'] as String?);
  final members = TextEditingController(text: '${occupant?['members_count'] ?? 1}');
  final address = TextEditingController(text: occupant?['permanent_address'] as String?);
  final occupation = TextEditingController(text: occupant?['occupation'] as String?);
  final eName = TextEditingController(text: emergency['name'] as String?);
  final ePhone = TextEditingController(text: _phoneIn(emergency['phone'] as String?));
  final station = TextEditingController(text: occupant?['police_station'] as String?);
  final policeRef = TextEditingController(text: occupant?['police_verification_ref'] as String?);
  final last4 = {for (final d in numberedDocs) d: TextEditingController()};
  final files = <String, ({String key, String name})>{};
  String? flat = flatId ?? occupant?['flat_id'] as String?;
  String? kind = occupant?['kind'] as String? ?? 'TENANT';
  String? gender = occupant?['gender'] as String?;
  String? policeStatus = occupant?['police_verification_status'] as String? ?? 'NOT_STARTED';
  DateTime? dob = DateTime.tryParse(occupant?['date_of_birth'] as String? ?? '');
  DateTime? verifiedOn = DateTime.tryParse(occupant?['police_verified_on'] as String? ?? '');
  String? optionalMobile(String? v) => (v ?? '').trim().isEmpty || Rules.indianMobile(v!) != null ? null : t.invalidMobile;
  String? last4Check(String? v) => (v ?? '').isEmpty || RegExp(r'^[0-9A-Za-z]{4}$').hasMatch(v!) ? null : t.idLast4Rule;
  Widget heading(String s) => Padding(padding: const EdgeInsets.only(top: 8), child: Text(s, style: Theme.of(context).textTheme.titleSmall));

  return showFormDialog(
    context,
    title: occupant == null ? t.addOccupant : t.editOccupant,
    width: 640,
    fields: (set) {
      Future<void> upload(String type) async {
        final f = await pickAndUpload(context, api, 'documents', imagesOnly: type == 'PHOTO' || type == 'SIGNATURE');
        if (f == null) return;
        set(() => files[type] = f);
        if (type != 'AADHAAR' || f.key.endsWith('.pdf') || !context.mounted) return;
        // ADR-027: fill the form from the Aadhaar QR code
        Rec? a;
        await runWrite(context, () async => a = await api.post('/kyc/aadhaar-qr', {'fileKey': f.key}));
        if (a == null || !context.mounted) return;
        set(() {
          if (a!['name'] != null) name.text = a!['name'] as String;
          if (a!['address'] != null) address.text = a!['address'] as String;
          if (a!['last4'] != null) last4['AADHAAR']!.text = a!['last4'] as String;
          dob = DateTime.tryParse(a!['dateOfBirth'] as String? ?? '') ?? dob;
          gender = a!['gender'] as String? ?? gender;
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.aadhaarFilled)));
      }

      return [
        heading(t.personalDetails),
        if (flats.isNotEmpty) flatPicker(context, flats, flat, (v) => set(() => flat = v)),
        textField(name, t.fullName, validator: (v) => requiredText(context, v)),
        Row(children: [
          Expanded(child: enumField(context, t.occupantKind, kind, const ['TENANT', 'FAMILY', 'SELF'], (v) => set(() => kind = v))),
          const SizedBox(width: 12),
          Expanded(
              child: KeyedSubtree(
                  key: ValueKey(gender),
                  child: enumField(context, t.gender, gender, const ['M', 'F', 'T'], (v) => set(() => gender = v), required: false))),
        ]),
        Row(children: [
          Expanded(child: dateField(context, t.dateOfBirth, dob, (d) => set(() => dob = d), first: DateTime(1900), last: DateTime.now(), required: false)),
          const SizedBox(width: 12),
          Expanded(child: textField(occupation, t.occupation)),
        ]),
        Row(children: [
          Expanded(child: textField(phone, t.mobile, prefix: '+91 ', keyboard: TextInputType.phone, validator: optionalMobile)),
          const SizedBox(width: 12),
          Expanded(child: textField(email, t.email, keyboard: TextInputType.emailAddress)),
        ]),
        textField(address, t.permanentAddress, maxLines: 3),
        textField(members, t.membersCount, keyboard: TextInputType.number,
            validator: (v) => (int.tryParse(v ?? '') ?? 0) >= 1 ? null : t.invalidNumber),
        heading(t.emergencyContact),
        Row(children: [
          Expanded(child: textField(eName, t.fullName)),
          const SizedBox(width: 12),
          Expanded(child: textField(ePhone, t.mobile, prefix: '+91 ', keyboard: TextInputType.phone, validator: optionalMobile)),
        ]),
        heading(t.policeVerification),
        Row(children: [
          Expanded(child: textField(station, t.policeStation)),
          const SizedBox(width: 12),
          Expanded(child: textField(policeRef, t.policeRef)),
        ]),
        Row(children: [
          Expanded(
              child: enumField(context, t.status, policeStatus, const ['NOT_STARTED', 'APPLIED', 'VERIFIED', 'REJECTED'],
                  (v) => set(() => policeStatus = v))),
          const SizedBox(width: 12),
          Expanded(child: dateField(context, t.verifiedOn, verifiedOn, (d) => set(() => verifiedOn = d), last: DateTime.now(), required: false)),
        ]),
        heading(t.documents),
        Text(t.aadhaarAutofillHint, style: Theme.of(context).textTheme.bodySmall),
        for (final type in formDocs)
          Row(children: [
            Expanded(flex: 3, child: Text(t.enumLabel(type))),
            if (numberedDocs.contains(type))
              SizedBox(width: 130, child: textField(last4[type]!, t.idLast4, validator: last4Check))
            else
              const SizedBox(width: 130),
            const SizedBox(width: 8),
            Expanded(
              flex: 4,
              child: OutlinedButton.icon(
                onPressed: () => upload(type),
                icon: Icon(files[type] == null ? Icons.upload_file : Icons.check_circle, color: files[type] == null ? null : AppColors.success),
                label: Text(files[type]?.name ?? (type == 'AADHAAR' ? t.uploadAadhaar : t.uploadFile), overflow: TextOverflow.ellipsis),
              ),
            ),
          ]),
      ];
    },
    onSave: () async {
      final aadhaar = last4['AADHAAR']!.text.trim().toUpperCase();
      final keepProof = occupant?['id_proof_type'] != null;
      final body = {
        'flatId': flat,
        'name': name.text.trim(),
        'phone': _phoneOut(phone.text),
        'email': email.text.trim().isEmpty ? null : email.text.trim(),
        'kind': kind,
        'membersCount': int.parse(members.text),
        'idProofType': keepProof ? occupant!['id_proof_type'] : (aadhaar.isEmpty ? '' : 'AADHAAR'),
        'idProofLast4': keepProof ? occupant!['id_proof_last4'] ?? '' : aadhaar,
        'emergencyName': eName.text.trim(),
        'emergencyPhone': _phoneOut(ePhone.text) ?? '',
        'permanentAddress': address.text.trim(),
        'occupation': occupation.text.trim(),
        'dateOfBirth': dob == null ? null : isoDate(dob!),
        'gender': gender ?? '',
        'policeStation': station.text.trim(),
        'policeVerificationRef': policeRef.text.trim(),
        'policeVerificationStatus': policeStatus,
        'policeVerifiedOn': verifiedOn == null ? null : isoDate(verifiedOn!),
      };
      final r = occupant == null ? await api.post('/occupants', body) : await api.put('/occupants/${occupant['id']}', body);
      final id = occupant?['id'] as String? ?? r['id'] as String;
      for (final e in files.entries) {
        await api.post('/occupants/$id/documents',
            {'docType': e.key, 'fileKey': e.value.key, 'fileName': e.value.name, 'idLast4': last4[e.key]?.text.trim().toUpperCase() ?? ''});
      }
    },
  );
}

/// P1-OCC-02/03 new lease (flat → OCCUPIED, deposit due created) or edit. "Rent & payment": rent, payment day and grace
/// (on the lease; defaults from Settings → Billing rules), and fixed monthly maintenance / water (flat charges, P1-BILL-01).
/// Changes apply from the next bill; the audit log keeps who changed what.
Future<bool> leaseDialog(BuildContext context, ApiClient api, {required String flatId, List<Rec> occupants = const [], Rec? lease}) async {
  final t = AppLocalizations.of(context);
  final r = await Future.wait<dynamic>([
    db.from('org_settings').select('due_day, grace_days').maybeSingle(),
    db.from('flat_charges').select('id, charge_type, calc, rate, label, active_from, active_to').eq('flat_id', flatId)
        .isFilter('deleted_at', null).isFilter('active_to', null).eq('calc', 'FIXED').inFilter('charge_type', ['MAINTENANCE', 'WATER']),
  ]);
  if (!context.mounted) return false;
  final s = r[0] as Rec?;
  final charges = {for (final c in (r[1] as List).cast<Rec>()) c['charge_type'] as String: c};
  final rent = TextEditingController(text: lease?['monthly_rent']?.toString());
  final deposit = TextEditingController(text: lease?['deposit_amount']?.toString() ?? '0');
  final increase = TextEditingController(text: lease?['rent_increase_pct']?.toString() ?? '0');
  final dueDay = TextEditingController(text: '${lease?['due_day'] ?? s?['due_day'] ?? 5}');
  final grace = TextEditingController(text: '${lease?['grace_days'] ?? ((s?['grace_days'] as int? ?? 3).clamp(0, 15))}');
  final maintenance = TextEditingController(text: charges['MAINTENANCE']?['rate']?.toString() ?? '');
  final water = TextEditingController(text: charges['WATER']?['rate']?.toString() ?? '');
  String? occupant = occupants.length == 1 ? occupants.first['id'] as String : null;
  DateTime? start = lease == null ? DateTime.now() : DateTime.parse(lease['start_date'] as String);
  DateTime? end = lease?['end_date'] == null ? null : DateTime.parse(lease!['end_date'] as String);
  String? intIn(String? v, int lo, int hi) {
    final n = int.tryParse(v?.trim() ?? '');
    return n == null || n < lo || n > hi ? t.invalidNumber : null;
  }

  String? optionalMoney(String? v) => (v ?? '').trim().isEmpty ? null : moneyText(context, v, allowZero: true);

  /// Fixed monthly charge from the next month: added, changed, or (blank) ended.
  Future<void> saveCharge(String type, TextEditingController c) async {
    final old = charges[type];
    final text = c.text.trim();
    if (old == null && text.isEmpty) return;
    if (old != null && text.isNotEmpty && num2(old['rate']) == num2(text)) return;
    final now = DateTime.now();
    final from = lease == null ? DateTime(start!.year, start!.month) : DateTime(now.year, now.month + 1);
    if (old != null) {
      // close the old amount at the end of this month (or remove it if it never applied)
      final last = DateTime(from.year, from.month, 0);
      DateTime.parse(old['active_from'] as String).isAfter(last)
          ? await api.delete('/charges/${old['id']}')
          : await api.put('/charges/${old['id']}', {
              'flatId': flatId, 'chargeType': type, 'calc': 'FIXED', 'rate': old['rate'].toString(),
              'label': old['label'] ?? '', 'activeFrom': old['active_from'], 'activeTo': isoDate(last),
            });
    }
    if (text.isNotEmpty) {
      await api.post('/charges', {
        'flatId': flatId, 'chargeType': type, 'calc': 'FIXED', 'rate': amountOf(c), 'label': '', 'activeFrom': isoDate(from), 'activeTo': null,
      });
    }
  }

  return showFormDialog(
    context,
    title: lease == null ? t.newLease : t.editLease,
    fields: (set) => [
      if (lease == null)
        DropdownButtonFormField<String>(
          initialValue: occupant,
          decoration: InputDecoration(labelText: t.occupant),
          items: [for (final o in occupants) DropdownMenuItem(value: o['id'] as String, child: Text(o['name'] as String))],
          onChanged: (v) => set(() => occupant = v),
          validator: (v) => v == null ? t.addOccupantFirst : null,
        ),
      if (lease == null) dateField(context, t.startDate, start, (d) => set(() => start = d)),
      dateField(context, t.endDateOptional, end, (d) => set(() => end = d), required: false, first: start),
      if (lease == null)
        textField(deposit, t.depositAmount, prefix: '₹ ', keyboard: TextInputType.number, validator: (v) => moneyText(context, v, allowZero: true)),
      Text(t.rentAndPayment, style: Theme.of(context).textTheme.titleSmall),
      textField(rent, t.monthlyRent, prefix: '₹ ', keyboard: TextInputType.number,
          validator: (v) => moneyText(context, v)),
      Row(children: [
        Expanded(child: textField(dueDay, t.paymentDay, keyboard: TextInputType.number, validator: (v) => intIn(v, 1, 28))),
        const SizedBox(width: 12),
        Expanded(child: textField(grace, t.graceDaysLease, keyboard: TextInputType.number, validator: (v) => intIn(v, 0, 15))),
      ]),
      Row(children: [
        Expanded(child: textField(maintenance, t.maintenancePerMonth, prefix: '₹ ', keyboard: TextInputType.number, validator: optionalMoney)),
        const SizedBox(width: 12),
        Expanded(child: textField(water, t.waterPerMonth, prefix: '₹ ', keyboard: TextInputType.number, validator: optionalMoney)),
      ]),
      textField(increase, t.rentIncrease, keyboard: TextInputType.number,
          validator: (v) => ((double.tryParse(v ?? '') ?? -1) >= 0 && double.parse(v!) <= 100) ? null : t.invalidNumber),
      if (lease != null) Text(t.rentChangeNote, style: const TextStyle(color: AppColors.textMuted)),
    ],
    onSave: () async {
      final terms = {
        'monthlyRent': amountOf(rent),
        'rentIncreasePct': increase.text.trim(),
        'dueDay': int.parse(dueDay.text.trim()),
        'graceDays': int.parse(grace.text.trim()),
      };
      if (lease == null) {
        await api.post('/leases', {
          'flatId': flatId,
          'occupantId': occupant,
          'startDate': isoDate(start!),
          'endDate': end == null ? null : isoDate(end!),
          'depositAmount': amountOf(deposit),
          ...terms,
        });
      } else {
        await api.put('/leases/${lease['id']}', {'endDate': end == null ? null : isoDate(end!), ...terms});
      }
      await saveCharge('MAINTENANCE', maintenance);
      await saveCharge('WATER', water);
    },
  );
}

/// P1-PAY-07 deposit received (a DEPOSIT payment with a receipt).
Future<bool> depositPaymentDialog(BuildContext context, ApiClient api, Rec lease, double due) {
  final t = AppLocalizations.of(context);
  final amount = TextEditingController(text: due > 0 ? due.toStringAsFixed(2) : '');
  final reference = TextEditingController();
  final key = newIdempotencyKey();
  String? mode = 'UPI';
  return showFormDialog(
    context,
    title: t.recordDeposit,
    fields: (set) => [
      textField(amount, t.amount, prefix: '₹ ', keyboard: TextInputType.number, validator: (v) => moneyText(context, v)),
      enumField(context, t.mode, mode, const ['CASH', 'UPI', 'CHEQUE', 'BANK'], (v) => set(() => mode = v)),
      textField(reference, t.reference),
    ],
    onSave: () => api.post('/leases/${lease['id']}/deposit-payments',
        {'amount': amountOf(amount), 'mode': mode, 'reference': reference.text}, idempotencyKey: key),
  );
}

/// P1-OCC-05 deductions kept from the deposit at move-out.
Future<bool> deductionsDialog(BuildContext context, ApiClient api, Rec deposit) {
  final t = AppLocalizations.of(context);
  final rows = [
    for (final d in (deposit['deductions'] as List? ?? const []))
      (TextEditingController(text: d['label'] as String), TextEditingController(text: d['amount'].toString())),
  ];
  return showFormDialog(
    context,
    title: t.deductions,
    width: 520,
    fields: (set) => [
      Text(t.deductionsHelp, style: Theme.of(context).textTheme.bodySmall),
      for (final (i, (label, amount)) in rows.indexed)
        Row(children: [
          Expanded(flex: 3, child: textField(label, t.description, validator: (v) => requiredText(context, v))),
          const SizedBox(width: 8),
          Expanded(flex: 2, child: textField(amount, t.amount, prefix: '₹ ', validator: (v) => moneyText(context, v))),
          IconButton(tooltip: t.remove, onPressed: () => set(() => rows.removeAt(i)), icon: const Icon(Icons.close)),
        ]),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
            onPressed: () => set(() => rows.add((TextEditingController(), TextEditingController()))),
            icon: const Icon(Icons.add),
            label: Text(t.addLine)),
      ),
    ],
    onSave: () => api.put('/deposits/${deposit['id']}/deductions', [
      for (final (l, a) in rows) {'label': l.text.trim(), 'amount': amountOf(a)},
    ]),
  );
}

/// P1-OCC-06 move-out: final invoice → deposit pays dues → deductions kept → refund. Shows the settlement after.
Future<bool> moveOutDialog(BuildContext context, ApiClient api, Rec lease) async {
  final t = AppLocalizations.of(context);
  DateTime? end = DateTime.now();
  String? mode = 'BANK';
  Rec? result;
  final ok = await showFormDialog(
    context,
    title: t.moveOut,
    saveLabel: t.moveOutConfirm,
    danger: true,
    fields: (set) => [
      Text(t.moveOutHelp),
      dateField(context, t.moveOutDate, end, (d) => set(() => end = d), first: DateTime.parse(lease['start_date'] as String)),
      enumField(context, t.refundMode, mode, const ['CASH', 'UPI', 'CHEQUE', 'BANK'], (v) => set(() => mode = v)),
    ],
    onSave: () async => result = await api.post('/leases/${lease['id']}/move-out', {'endDate': isoDate(end!), 'refundMode': mode}),
  );
  if (ok && result != null && context.mounted) {
    final r = result!;
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t.settlement),
        content: SizedBox(
          width: 420,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            _line(t.depositHeld, inr(r['depositHeld'], detail: true)),
            for (final d in (r['deductions'] as List)) _line(d['label'] as String, '− ${inr(d['amount'], detail: true)}'),
            _line(t.duesFromDeposit, '− ${inr(r['duesPaidFromDeposit'], detail: true)}'),
            _line(t.refund, inr(r['refund'], detail: true), bold: true),
            if (num2(r['duesLeft']) > 0) _line(t.duesLeft, inr(r['duesLeft'], detail: true), color: AppColors.danger),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => openPdf(c, api, '/leases/${lease['id']}/settlement', 'settlement'), child: Text(t.downloadPdf)),
          FilledButton(onPressed: () => Navigator.pop(c), child: Text(t.close)),
        ],
      ),
    );
  }
  return ok;
}

Widget _line(String label, String value, {bool bold = false, Color? color}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        Expanded(child: Text(label)),
        Text(value, style: TextStyle(fontWeight: bold ? FontWeight.w600 : null, color: color)),
      ]),
    );

/// P1-OCC-04 attach a document (uploaded to storage first).
Future<bool> documentDialog(BuildContext context, ApiClient api, String occupantId) {
  final t = AppLocalizations.of(context);
  String? type = 'AGREEMENT';
  final last4 = TextEditingController();
  ({String key, String name})? file;
  return showFormDialog(
    context,
    title: t.addDocument,
    fields: (set) => [
      enumField(context, t.documentType, type, const [...formDocs, 'ID_PROOF', 'OTHER'],
          (v) => set(() => type = v)),
      if (numberedDocs.contains(type))
        textField(last4, t.idLast4,
            validator: (v) => (v ?? '').isEmpty || RegExp(r'^[0-9A-Za-z]{4}$').hasMatch(v!) ? null : t.idLast4Rule),
      FormField<void>(
        validator: (_) => file == null ? t.chooseFileFirst : null,
        builder: (s) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          OutlinedButton.icon(
            onPressed: () async {
              final f = await pickAndUpload(context, api, 'documents');
              if (f != null) set(() => file = f);
            },
            icon: const Icon(Icons.upload_file),
            label: Text(file?.name ?? t.uploadFile),
          ),
          if (s.hasError) Text(s.errorText!, style: const TextStyle(color: AppColors.danger, fontSize: 12)),
        ]),
      ),
    ],
    onSave: () => api.post('/occupants/$occupantId/documents', {'docType': type, 'fileKey': file!.key, 'fileName': file!.name}),
  );
}
