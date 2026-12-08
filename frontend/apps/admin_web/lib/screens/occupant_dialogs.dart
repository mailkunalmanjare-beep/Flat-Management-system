import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import '../web_io.dart';
import 'common.dart';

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

/// ADR-034: the sign-in details (name + mobile) after an invite. [invite] is the API's answer: {id, appUrl}.
Future<void> showInviteCreated(BuildContext context, {required String name, required String phone, required Rec invite}) {
  final t = AppLocalizations.of(context);
  final message = t.inviteMessage(name, invite['appUrl'] as String? ?? '', phone);
  Widget line(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          SizedBox(width: 80, child: Text(label, style: const TextStyle(color: AppColors.textMuted))),
          Expanded(
            child: SelectableText(value, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        ]),
      );
  return showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      icon: const Icon(Icons.check_circle, color: AppColors.success, size: 40),
      title: Text(t.inviteCreated),
      content: SizedBox(
        width: 420,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          line(t.signInName, name),
          line(t.mobile, phone),
          const SizedBox(height: 8),
          Text(t.nameExactHelp, style: Theme.of(context).textTheme.bodySmall),
        ]),
      ),
      actions: [
        TextButton.icon(
          icon: const Icon(Icons.copy),
          label: Text(t.copyDetails),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: message));
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.detailsCopied)));
          },
        ),
        FilledButton.icon(
          icon: const Icon(Icons.chat_outlined),
          label: Text(t.shareWhatsapp),
          onPressed: () => openUrl('https://wa.me/${phone.replaceAll('+', '')}?text=${Uri.encodeComponent(message)}'),
        ),
        TextButton(onPressed: () => Navigator.pop(c), child: Text(t.close)),
      ],
    ),
  );
}


/// Documents the occupant form can attach; Aadhaar, PAN and passport also take the last 4 characters.
const formDocs = ['AADHAAR', 'PAN', 'PASSPORT', 'PHOTO', 'SIGNATURE', 'POLICE_VERIFICATION', 'AGREEMENT'];
const numberedDocs = {'AADHAAR', 'PAN', 'PASSPORT'};

/// P1-OCC-01 add / edit occupant, short form: flat, full name, 10-digit mobile, email. Everything else (address,
/// ID, emergency contact, police verification, documents) the tenant fills in through KYC in the resident app;
/// adding sends them a resident-app invite unless unticked.
Future<bool> occupantDialog(BuildContext context, ApiClient api, {String? flatId, Rec? occupant}) async {
  if (occupant == null) {
    // a vacant flat (or no flat chosen yet): add the tenant with rent terms; an occupied flat: add a family member
    final status = flatId == null ? null : (await db.from('flats').select('status').eq('id', flatId).single())['status'];
    if (!context.mounted) return false;
    if (status != 'OCCUPIED') return onboardDialog(context, api, flatId: flatId);
  }
  final t = AppLocalizations.of(context);
  final flats = flatId == null && occupant == null ? await allFlats() : const <Rec>[];
  if (!context.mounted) return false;
  final name = TextEditingController(text: occupant?['name'] as String?);
  final phone = TextEditingController(text: _phoneIn(occupant?['phone'] as String?));
  final email = TextEditingController(text: occupant?['email'] as String?);
  String? flat = flatId ?? occupant?['flat_id'] as String?;
  var invite = occupant == null;
  Rec? invited;
  final ok = await showFormDialog(
    context,
    title: occupant == null ? t.addOccupant : t.editOccupant,
    width: 520,
    fields: (set) => [
      Text(t.occupantShortHelp, style: const TextStyle(color: AppColors.textMuted)),
      const SizedBox(height: 12),
      if (flats.isNotEmpty) flatPicker(context, flats, flat, (v) => set(() => flat = v)),
      textField(name, t.fullName, validator: (v) => requiredText(context, v)),
      textField(phone, t.mobile, prefix: '+91 ', keyboard: TextInputType.phone, hint: '9876543210', validator: (v) {
        final p = (v ?? '').replaceAll(RegExp(r'\s'), '');
        return RegExp(r'^[6-9]\d{9}$').hasMatch(p) ? null : t.tenDigitMobile;
      }),
      textField(email, t.email, keyboard: TextInputType.emailAddress, validator: (v) {
        final e = (v ?? '').trim();
        return e.isEmpty || RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e) ? null : t.invalidEmail;
      }),
      if (occupant == null)
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: invite,
          onChanged: (v) => set(() => invite = v ?? false),
          title: Text(t.sendResidentInvite),
          subtitle: Text(t.sendResidentInviteHelp),
        ),
    ],
    onSave: () async {
      final body = {
        'flatId': flat,
        'name': name.text.trim(),
        'phone': '+91${phone.text.replaceAll(RegExp(r'\s'), '')}',
        'email': email.text.trim().isEmpty ? null : email.text.trim(),
        'kind': occupant?['kind'] ?? 'TENANT',
      };
      // ADR-039: a number that belongs to someone else stops the save here, before the tenant exists
      if (invite && occupant == null) await api.post('/invites/check', {'name': body['name'], 'phone': body['phone']});
      final r = occupant == null ? await api.post('/occupants', body) : await api.put('/occupants/${occupant['id']}', body);
      if (invite && occupant == null) {
        invited = await api.post('/occupants/${r['id']}/invite', {'name': body['name'], 'phone': body['phone']});
      }
    },
  );
  if (ok && invited != null && context.mounted) {
    await showInviteCreated(context, name: name.text.trim(), phone: '+91${phone.text.replaceAll(RegExp(r'\s'), '')}', invite: invited!);
  }
  return ok;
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
      final made = await api.post('/charges', {
        'flatId': flatId, 'chargeType': type, 'calc': 'FIXED', 'rate': amountOf(c), 'label': '', 'activeFrom': isoDate(from), 'activeTo': null,
      });
      // a second Save (e.g. after the lease failed) must not add the same charge again
      charges[type] = {'id': made['id'], 'rate': amountOf(c), 'label': '', 'active_from': isoDate(from)};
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
        // ADR-040: charges first, so the first bill (made when the lease is saved) already has them
        await saveCharge('MAINTENANCE', maintenance);
        await saveCharge('WATER', water);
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
        await saveCharge('MAINTENANCE', maintenance);
        await saveCharge('WATER', water);
      }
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

/// "Rent ₹13,500 due on the 5th · first bill ₹X on (date)": the first month is pro-rated by days from the start date
/// (same rule as the server, half-up to the paisa); the bill is due on the payment day, or today if that has passed.
({num amount, DateTime due}) firstBillPreview(DateTime start, num rent, int dueDay, DateTime today) {
  final dim = DateTime(start.year, start.month + 1, 0).day;
  final days = dim - start.day + 1;
  final amount = days == dim ? rent : (rent * 100 * days / dim).round() / 100;
  final due = DateTime(start.year, start.month, dueDay);
  final t0 = DateTime(today.year, today.month, today.day);
  final s0 = DateTime(start.year, start.month, start.day);
  return (amount: amount, due: due.isBefore(t0) && !s0.isAfter(t0) ? t0 : due);
}

/// P1-OCC-01/02 Add occupant: vacant flat, name, 10-digit mobile, email, lease start/end, rent, deposit, payment day and
/// grace (defaults from Settings). One request: occupant + lease + deposit are saved together or not at all; the first
/// bill is made at once when its date has come. Optionally invites the tenant to the resident app.
Future<bool> onboardDialog(BuildContext context, ApiClient api, {String? flatId}) async {
  final t = AppLocalizations.of(context);
  final r = await Future.wait<dynamic>([
    allFlats(),
    db.from('org_settings').select('due_day, grace_days').maybeSingle(),
  ]);
  if (!context.mounted) return false;
  final flats = (r[0] as List<Rec>).where((f) => f['status'] == 'VACANT' || f['id'] == flatId).toList();
  final s = r[1] as Rec?;
  final name = TextEditingController(), phone = TextEditingController(), email = TextEditingController();
  final rent = TextEditingController(), deposit = TextEditingController(text: '0');
  final dueDay = TextEditingController(text: '${s?['due_day'] ?? 5}');
  final grace = TextEditingController(text: '${((s?['grace_days'] as int?) ?? 3).clamp(0, 15)}');
  String? flat = flatId;
  DateTime? start = DateTime.now(), end;
  var invite = true;
  Rec? invited;
  String? intIn(String? v, int lo, int hi) {
    final n = int.tryParse(v?.trim() ?? '');
    return n == null || n < lo || n > hi ? t.invalidNumber : null;
  }

  final ok = await showFormDialog(
    context,
    title: t.addOccupant,
    width: 640,
    fields: (set) => [
      Text(t.occupantShortHelp, style: const TextStyle(color: AppColors.textMuted)),
      const SizedBox(height: 12),
      if (flats.isEmpty) Text(t.noVacantFlats, style: const TextStyle(color: AppColors.danger)),
      flatPicker(context, flats, flat, (v) => set(() => flat = v)),
      textField(name, t.fullName, validator: (v) => requiredText(context, v)),
      Row(children: [
        Expanded(
          child: textField(phone, t.mobile, prefix: '+91 ', keyboard: TextInputType.phone, hint: '9876543210', validator: (v) {
            final p = (v ?? '').replaceAll(RegExp(r'\s'), '');
            return RegExp(r'^[6-9]\d{9}$').hasMatch(p) ? null : t.tenDigitMobile;
          }),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: textField(email, t.email, keyboard: TextInputType.emailAddress, validator: (v) {
            final e = (v ?? '').trim();
            return e.isEmpty || RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e) ? null : t.invalidEmail;
          }),
        ),
      ]),
      Padding(padding: const EdgeInsets.only(top: 8), child: Text(t.rentAndPayment, style: Theme.of(context).textTheme.titleSmall)),
      Row(children: [
        Expanded(child: dateField(context, t.leaseStartDate, start, (d) => set(() => start = d))),
        const SizedBox(width: 12),
        Expanded(child: dateField(context, t.endDateOptional, end, (d) => set(() => end = d), first: start, required: false)),
      ]),
      Row(children: [
        Expanded(
          child: textField(rent, t.monthlyRent, prefix: '₹ ', keyboard: TextInputType.number, validator: (v) {
            final n = num.tryParse(v?.trim() ?? '');
            return n == null || n <= 0 ? t.rentRequired : null;
          }),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: textField(deposit, t.depositAmount, prefix: '₹ ', keyboard: TextInputType.number, validator: (v) {
            final n = num.tryParse(v?.trim() ?? '');
            return n == null || n < 0 ? t.invalidNumber : null;
          }),
        ),
      ]),
      Row(children: [
        Expanded(child: textField(dueDay, t.paymentDay, keyboard: TextInputType.number, validator: (v) => intIn(v, 1, 28))),
        const SizedBox(width: 12),
        Expanded(child: textField(grace, t.graceDaysLease, keyboard: TextInputType.number, validator: (v) => intIn(v, 0, 15))),
      ]),
      ListenableBuilder(
        listenable: Listenable.merge([rent, dueDay]),
        builder: (context, _) {
          final r = num.tryParse(rent.text.trim());
          final d = int.tryParse(dueDay.text.trim());
          if (r == null || r <= 0 || d == null || d < 1 || d > 28 || start == null) return const SizedBox();
          final p = firstBillPreview(start!, r, d, DateTime.now());
          return Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppColors.primarySoft, borderRadius: BorderRadius.circular(AppShape.md)),
            child: Text(t.rentPreview(inr(r), ordinal(d), inr(p.amount, detail: true), fmtDate(isoDate(p.due))),
                style: const TextStyle(fontWeight: FontWeight.w500)),
          );
        },
      ),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        value: invite,
        onChanged: (v) => set(() => invite = v ?? false),
        title: Text(t.sendResidentInvite),
        subtitle: Text(t.sendResidentInviteHelp),
      ),
    ],
    onSave: () async {
      final mobile = '+91${phone.text.replaceAll(RegExp(r'\s'), '')}';
      final mail = email.text.trim().isEmpty ? null : email.text.trim();
      // ADR-039: a number that belongs to someone else stops the save here (it used to fail silently after it)
      if (invite) await api.post('/invites/check', {'name': name.text.trim(), 'phone': mobile});
      final made = await api.post('/occupants/onboard', {
        'flatId': flat,
        'name': name.text.trim(),
        'phone': mobile,
        'email': mail,
        'startDate': isoDate(start!),
        'endDate': end == null ? null : isoDate(end!),
        'monthlyRent': num.parse(rent.text.trim()),
        'depositAmount': num.parse(deposit.text.trim()),
        'dueDay': int.parse(dueDay.text.trim()),
        'graceDays': int.parse(grace.text.trim()),
      });
      if (invite) {
        // the tenant is saved even if the invite fails; it can be sent again from Resident app → Invites
        try {
          invited = await api.post('/occupants/${made['occupantId']}/invite', {'name': name.text.trim(), 'phone': mobile});
        } on ApiFailure catch (_) {}
      }
    },
  );
  if (ok && invited != null && context.mounted) {
    await showInviteCreated(context, name: name.text.trim(), phone: '+91${phone.text.replaceAll(RegExp(r'\s'), '')}', invite: invited!);
  }
  return ok;
}
