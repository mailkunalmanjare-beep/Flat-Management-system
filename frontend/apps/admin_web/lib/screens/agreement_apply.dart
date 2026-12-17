import 'dart:convert';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import 'agreement_screen.dart';
import 'common.dart';
import 'occupant_dialogs.dart';
import 'shell.dart';

/// A left-aligned column of form width.
Widget _narrow(BuildContext context, List<Widget> children) => ListView(padding: panelPaddingOf(context), children: [
      Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        ),
      ),
    ]);

/// P1-ADM-13: pick a flat with a tenant, then [ApplyForm]. A tenant without a lease gets the lease first.
class ApplyAgreementScreen extends StatefulWidget {
  const ApplyAgreementScreen({super.key, required this.session, this.flatId});

  final AppSession session;
  final String? flatId;

  @override
  State<ApplyAgreementScreen> createState() => _ApplyAgreementScreenState();
}

class _ApplyAgreementScreenState extends State<ApplyAgreementScreen> {
  late String? _flat = widget.flatId;

  static String _label(Rec l) => [
        flatLabel(l['flats'] as Rec?),
        ((l['flats'] as Map?)?['properties'] as Map?)?['name'],
        (l['occupants'] as Map?)?['name'],
      ].whereType<String>().join(' · ');

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final api = widget.session.api;
    return AdminShell(
      session: widget.session,
      title: t.agrApply,
      child: Loaded<List<Rec>>(
        load: () async {
          final r = await Future.wait<List<dynamic>>([
            db
                .from('leases')
                .select('flat_id, occupants(name), flats(number, blocks(name), properties(name))')
                .eq('status', 'ACTIVE')
                .isFilter('deleted_at', null),
            db
                .from('occupants')
                .select('id, name, flat_id, flats!inner(number, status, blocks(name), properties(name))')
                .eq('status', 'ACTIVE')
                .eq('kind', 'TENANT')
                .neq('flats.status', 'OCCUPIED')
                .isFilter('deleted_at', null),
          ]);
          final byFlat = <Object?, Rec>{for (final l in r[0].cast<Rec>()) l['flat_id']: l};
          for (final o in r[1].cast<Rec>()) {
            final row = byFlat.putIfAbsent(o['flat_id'], () => {'flat_id': o['flat_id'], 'flats': o['flats'], 'occupants': o, 'noLease': <Rec>[]});
            (row['noLease'] as List<Rec>?)?.add(o);
          }
          return byFlat.values.toList()..sort((a, b) => _label(a).compareTo(_label(b)));
        },
        builder: (context, leases, reload) {
          final noLease = leases.where((l) => l['flat_id'] == _flat).firstOrNull?['noLease'] as List<Rec>?;
          if (leases.isEmpty) return EmptyState(icon: Icons.door_front_door_outlined, message: t.agrNoTenants);
          return _narrow(context, [
            DropdownButtonFormField<String>(
              key: const ValueKey('agrFlat'),
              isExpanded: true,
              initialValue: leases.any((l) => l['flat_id'] == _flat) ? _flat : null,
              decoration: InputDecoration(labelText: t.agrPickFlat),
              items: [
                for (final l in leases)
                  DropdownMenuItem(value: l['flat_id'] as String, child: Text(_label(l), overflow: TextOverflow.ellipsis)),
              ],
              onChanged: (v) => setState(() => _flat = v),
            ),
            const SizedBox(height: 16),
            if (noLease != null)
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(t.tenantNoLease(noLease.first['name'] as String)),
                  const SizedBox(height: 12),
                  primary(t.addLease, Icons.description_outlined, () async {
                    if (await leaseDialog(context, api, flatId: _flat!, occupants: noLease)) reload();
                  }),
                ]),
              )
            else if (_flat != null)
              Loaded<Rec>(
                key: ValueKey(_flat),
                load: () => api.get('/rent-agreements/prefill', query: {'flatId': _flat!}),
                builder: (context, p, _) => ApplyForm(
                  session: widget.session,
                  flatId: _flat!,
                  prefill: p,
                  onDone: (message) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
                    context.go('/agreements');
                  },
                  onOwnerDetails: () => context.push('/agreements/owner'),
                ),
              ),
          ]);
        },
      ),
    );
  }
}

/// Steps appear only when something is not saved yet: owner details (once per organization), property documents
/// (once per property), then the terms. Also edits a request that is still open to the owner.
class ApplyForm extends StatefulWidget {
  const ApplyForm(
      {super.key, required this.session, required this.flatId, required this.prefill, required this.onDone, required this.onOwnerDetails});

  final AppSession session;
  final String flatId;
  final Rec prefill;
  final void Function(String message) onDone;
  final VoidCallback onOwnerDetails;

  @override
  State<ApplyForm> createState() => _ApplyFormState();
}

class _ApplyFormState extends State<ApplyForm> {
  ApiClient get _api => widget.session.api;
  Rec get _p => widget.prefill;
  late final _open = _p['open'] as Map?;
  late final _lease = _p['lease'] as Map;
  late final bool _needOwner = _p['profile'] == null;
  late final List<String> _steps = [if (_needOwner) 'owner', if (_p['propertyDocs'] == null) 'docs', 'terms'];
  late final _forms = [for (final _ in _steps) GlobalKey<FormState>()];
  final _ownerFields = GlobalKey<OwnerDetailsFieldsState>();
  final _docs = <String, String>{};
  String? _proofType;
  int _step = 0;
  bool _busy = false;

  late final Map _t = (_open?['ownerPart'] as Map?)?['terms'] as Map? ?? _lease;
  late DateTime _start = DateTime.parse(_t['startDate'] as String);
  // an open-ended lease starts as the usual 11 months
  late DateTime _end = DateTime.tryParse(_t['endDate'] as String? ?? '') ?? DateTime(_start.year, _start.month + 11, _start.day - 1);
  late String? _purpose = _t['purpose'] as String? ?? 'RESIDENTIAL';
  late String? _maintenance = _t['maintenance'] as String? ?? 'INCLUDED';
  late final _c = {
    for (final k in const ['rent', 'deposit', 'lockInMonths', 'noticeMonths', 'maintenanceAmount'])
      k: TextEditingController(text: _t[k] == null ? '' : '${_t[k]}'),
  };

  /// The witness of an open request when it is not the saved one.
  late final _sentWitness = (_open?['ownerPart'] as Map?)?['witness'] as Map?;
  late bool _otherWitness = _sentWitness != null && jsonEncode(_sentWitness) != jsonEncode((_p['profile'] as Map?)?['witness']);
  late final _witness = AgreementPerson(_otherWitness ? _sentWitness : null, witness: true);

  bool get _datesOk => _end.isAfter(_start);

  Future<({String key, String name})?> _upload(bool images) => pickAndUpload(context, _api, 'agreements', imagesOnly: images);

  Future<void> _save(String step) async {
    switch (step) {
      case 'owner':
        await _api.put('/rent-agreements/profile', _ownerFields.currentState!.body());
      case 'docs':
        await _api.put('/rent-agreements/profile/properties/${_p['propertyId']}', {'proofType': _proofType, ..._docs});
      default:
        final body = {
          'terms': {
            'startDate': isoDate(_start),
            'endDate': isoDate(_end),
            'months': agreementMonths(_start, _end),
            'rent': amountOf(_c['rent']!),
            'deposit': amountOf(_c['deposit']!),
            'purpose': _purpose,
            'lockInMonths': int.tryParse(_c['lockInMonths']!.text.trim()),
            'noticeMonths': int.tryParse(_c['noticeMonths']!.text.trim()),
            'maintenance': _maintenance,
            'maintenanceAmount':
                _maintenance == 'TENANT' && _c['maintenanceAmount']!.text.trim().isNotEmpty ? amountOf(_c['maintenanceAmount']!) : null,
          },
          'witness': _otherWitness ? _witness.toJson() : null,
        };
        _open == null
            ? await _api.post('/rent-agreements', {'flatId': widget.flatId, ...body})
            : await _api.put('/rent-agreements/${_open['id']}', body);
    }
  }

  Future<void> _continue() async {
    final t = AppLocalizations.of(context);
    if (!_forms[_step].currentState!.validate()) return;
    setState(() => _busy = true);
    final ok = await runWrite(context, () => _save(_steps[_step]));
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) return;
    _step == _steps.length - 1 ? widget.onDone(_open == null ? t.agrSent : t.agrSaved) : setState(() => _step++);
  }

  Widget _gap(Widget w) => Padding(padding: const EdgeInsets.only(bottom: 12), child: w);

  Widget _select(String k, String? value, List<String> options, ValueChanged<String?> onChanged) {
    final t = AppLocalizations.of(context);
    return _gap(DropdownButtonFormField<String>(
      isExpanded: true,
      initialValue: value,
      decoration: InputDecoration(labelText: '${t.agr(k)} *'),
      items: [for (final o in options) DropdownMenuItem(value: o, child: Text(t.agr(o)))],
      onChanged: onChanged,
    ));
  }

  Widget _months(String k, int max) {
    final t = AppLocalizations.of(context);
    return _gap(textField(_c[k]!, t.agr(k), keyboard: TextInputType.number, validator: (v) {
      final s = (v ?? '').trim();
      final n = int.tryParse(s);
      return s.isEmpty || (n != null && n >= 0 && n <= max) ? null : t.agrBadMonths('$max');
    }));
  }

  Widget _money(String k, {bool required = true, bool zero = true}) {
    final t = AppLocalizations.of(context);
    return _gap(textField(_c[k]!, '${t.agr(k)}${required ? ' *' : ''}',
        prefix: '₹ ',
        keyboard: TextInputType.number,
        validator: (v) => !required && (v ?? '').trim().isEmpty ? null : moneyText(context, v, allowZero: zero)));
  }

  List<Widget> _fields(String step) {
    final t = AppLocalizations.of(context);
    return switch (step) {
      'owner' => [OwnerDetailsFields(key: _ownerFields, api: _api, me: widget.session.me, saved: null)],
      'docs' => [
          Text(t.agrDocsHelp, style: const TextStyle(color: AppColors.textMuted)),
          const SizedBox(height: 12),
          PropertyDocsFields(files: _docs, proofType: _proofType, onProofType: (v) => _proofType = v, upload: _upload),
        ],
      _ => [
          if (!_needOwner)
            ExtrasTile(
              leading: const Icon(Icons.check_circle, color: AppColors.success),
              title: t.agrOwnerDetails,
              subtitle: t.agrOwnerHelp,
              extras: [TextButton(onPressed: widget.onOwnerDetails, child: Text(t.change))],
            ),
          for (final (k, v) in [('startDate', _start), ('endDate', _end)])
            _gap(AgreementDateField(
              label: '${t.agr(k)} *',
              value: v,
              requiredText: t.required,
              first: DateTime(2000),
              last: DateTime(2100),
              onPicked: (d) => setState(() => k == 'startDate' ? _start = d : _end = d),
            )),
          _gap(Text(
            _datesOk ? t.agrPeriod('${agreementMonths(_start, _end)}') : t.agrEndBeforeStart,
            style: TextStyle(color: _datesOk ? AppColors.textMuted : AppColors.danger),
          )),
          _money('rent', zero: false),
          _money('deposit'),
          _select('purpose', _purpose, const ['RESIDENTIAL', 'COMMERCIAL'], (v) => _purpose = v),
          _months('lockInMonths', 60),
          _months('noticeMonths', 12),
          _select('maintenance', _maintenance, const ['INCLUDED', 'TENANT', 'NONE'], (v) => setState(() => _maintenance = v)),
          if (_maintenance == 'TENANT') _money('maintenanceAmount', required: false),
          CheckboxListTile(
            key: const ValueKey('otherWitness'),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _otherWitness,
            title: Text(t.agrOtherWitness),
            onChanged: (v) => setState(() => _otherWitness = v ?? false),
          ),
          if (_otherWitness) ...[
            AgreementPersonFields(person: _witness, l: t.agr),
            AgreementUploads(files: _witness.files, keys: const ['aadhaarKey', 'photoKey'], optional: const {'photoKey'}, l: t.agr, upload: _upload),
          ],
        ],
    };
  }

  String _action(AppLocalizations t, String step) => step != 'terms'
      ? t.agrSaveNext
      : _open == null
          ? t.agrSend
          : _open['status'] == 'REJECTED'
              ? t.agrResubmit
              : t.agrSaveChanges;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final tenant = _p['tenant'] as Map;
    if (_open != null && !agreementEditable(_open['status'], _open['fixBy'])) {
      return AppCard(padding: const EdgeInsets.all(16), child: Text(t.agrLocked));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AgreementPartCard(title: t.agr('property'), part: null, l: t.agr, extra: [
        (t.agr('flat'), _p['flat'] as String),
        (t.address, _p['propertyAddress'] as String? ?? '—'),
        if (_p['areaSqft'] != null) (t.agr('area'), '${_p['areaSqft']}'),
        (t.tenant, [tenant['name'], tenant['phone'], tenant['email']].whereType<String>().join(' · ')),
      ]),
      if (_open?['status'] == 'REJECTED')
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: Text(t.reasonWas(_open!['rejectReason'] as String? ?? ''), style: const TextStyle(color: AppColors.danger)),
        ),
      AppCard(
        padding: const EdgeInsets.all(8),
        child: Stepper(
          physics: const NeverScrollableScrollPhysics(),
          margin: isPhone(context) ? const EdgeInsetsDirectional.only(start: 50, bottom: 24) : null,
          currentStep: _step,
          onStepContinue: _busy || (_steps[_step] == 'terms' && !_datesOk) ? null : _continue,
          controlsBuilder: (context, d) => Align(
            alignment: Alignment.centerLeft,
            child: FilledButton(
              key: ValueKey('agrNext-${_steps[d.stepIndex]}'),
              onPressed: d.onStepContinue,
              child: Text(_action(t, _steps[d.stepIndex])),
            ),
          ),
          steps: [
            for (final (i, s) in _steps.indexed)
              Step(
                title: Text(switch (s) { 'owner' => t.agrStepOwner, 'docs' => t.agrDocs, _ => t.agr('terms') }),
                isActive: _step >= i,
                state: _step > i ? StepState.complete : StepState.indexed,
                content: Form(
                  key: _forms[i],
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _fields(s)),
                  ),
                ),
              ),
          ],
        ),
      ),
    ]);
  }
}

/// The owner and witness 1, saved once per organization.
class OwnerDetailsFields extends StatefulWidget {
  const OwnerDetailsFields({super.key, required this.api, required this.me, required this.saved});

  final ApiClient api;
  final Me? me;
  final Map? saved;

  @override
  State<OwnerDetailsFields> createState() => OwnerDetailsFieldsState();
}

class OwnerDetailsFieldsState extends State<OwnerDetailsFields> {
  late final _owner =
      AgreementPerson(widget.saved?['owner'] as Map? ?? {'name': widget.me?.name, 'mobile': widget.me?.phone, 'email': widget.me?.email});
  late final _witness = AgreementPerson(widget.saved?['witness'] as Map?, witness: true);

  Map<String, dynamic> body() => {'owner': _owner.toJson(), 'witness': _witness.toJson()};

  Future<({String key, String name})?> _upload(bool images) => pickAndUpload(context, widget.api, 'agreements', imagesOnly: images);

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final head = Theme.of(context).textTheme.titleSmall;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(t.agrOwnerHelp, style: const TextStyle(color: AppColors.textMuted)),
      const SizedBox(height: 16),
      Text(t.agr('owner'), style: head),
      const SizedBox(height: 12),
      AgreementPersonFields(person: _owner, l: t.agr, emailRequired: true),
      AgreementUploads(files: _owner.files, keys: const ['aadhaarKey', 'panKey', 'photoKey'], l: t.agr, upload: _upload),
      const Divider(height: 32),
      Text(t.agr('witness1'), style: head),
      const SizedBox(height: 12),
      AgreementPersonFields(person: _witness, l: t.agr),
      AgreementUploads(files: _witness.files, keys: const ['aadhaarKey', 'photoKey'], optional: const {'photoKey'}, l: t.agr, upload: _upload),
      const SizedBox(height: 12),
    ]);
  }
}

/// Ownership proof + electricity bill of one property.
class PropertyDocsFields extends StatelessWidget {
  const PropertyDocsFields({super.key, required this.files, required this.proofType, required this.onProofType, required this.upload});

  final Map<String, String> files;
  final String? proofType;
  final ValueChanged<String?> onProofType;
  final AgrUpload upload;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      DropdownButtonFormField<String>(
        initialValue: proofType,
        isExpanded: true,
        decoration: InputDecoration(labelText: '${t.agr('proofType')} *'),
        items: [for (final o in const ['SALE_DEED', 'INDEX_II', 'TAX_RECEIPT']) DropdownMenuItem(value: o, child: Text(t.agr(o)))],
        onChanged: onProofType,
        validator: (v) => v == null ? t.required : null,
      ),
      AgreementUploads(files: files, keys: const ['ownershipKey', 'electricityKey'], l: t.agr, upload: upload),
      const SizedBox(height: 12),
    ]);
  }
}

/// Edit what is reused: owner + witness 1, and each property's documents.
class OwnerDetailsScreen extends StatefulWidget {
  const OwnerDetailsScreen({super.key, required this.session});

  final AppSession session;

  @override
  State<OwnerDetailsScreen> createState() => _OwnerDetailsScreenState();
}

class _OwnerDetailsScreenState extends State<OwnerDetailsScreen> {
  final _form = GlobalKey<FormState>();
  final _fields = GlobalKey<OwnerDetailsFieldsState>();
  bool _busy = false;

  ApiClient get _api => widget.session.api;

  Future<void> _save() async {
    final t = AppLocalizations.of(context);
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final ok = await runWrite(context, () => _api.put('/rent-agreements/profile', _fields.currentState!.body()));
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.agrOwnerSaved)));
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AdminShell(
      session: widget.session,
      title: t.agrOwnerDetails,
      child: Loaded<Rec>(
        load: () => _api.get('/rent-agreements/profile'),
        builder: (context, profile, _) => _narrow(context, [
          if (!isPhone(context)) Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => context.canPop() ? context.pop() : context.go('/agreements'),
              icon: const Icon(Icons.arrow_back),
              label: Text(t.back),
            ),
          ),
          AppCard(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _form,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                OwnerDetailsFields(key: _fields, api: _api, me: widget.session.me, saved: profile),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton(key: const ValueKey('saveOwner'), onPressed: _busy ? null : _save, child: Text(t.save)),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          sectionTitle(context, t.agrDocs),
          // loads on its own, so saving a property's documents does not reset what is typed above
          _PropertyDocsList(api: _api),
        ]),
      ),
    );
  }
}

class _PropertyDocsList extends StatelessWidget {
  const _PropertyDocsList({required this.api});

  final ApiClient api;

  Future<bool> _edit(BuildContext context, Rec property, Map? saved) {
    var proof = saved?['proofType'] as String?;
    final files = {
      for (final k in const ['ownershipKey', 'electricityKey'])
        if (saved?[k] != null) k: saved![k] as String,
    };
    return showFormDialog(
      context,
      title: property['name'] as String,
      fields: (_) => [
        PropertyDocsFields(
          files: files,
          proofType: proof,
          onProofType: (v) => proof = v,
          upload: (images) => pickAndUpload(context, api, 'agreements', imagesOnly: images),
        ),
      ],
      onSave: () => api.put('/rent-agreements/profile/properties/${property['id']}', {'proofType': proof, ...files}),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Loaded<(Map, List<Rec>)>(
      load: () async => (
        (await api.get('/rent-agreements/profile'))['propertyDocs'] as Map? ?? const {},
        (await db.from('properties').select('id, name').isFilter('deleted_at', null).order('name')).cast<Rec>(),
      ),
      builder: (context, data, reload) {
        final (docs, properties) = data;
        return AppCard(
          padding: const EdgeInsets.all(8),
          child: Column(children: [
            for (final p in properties)
              ListTile(
                leading: Icon(docs[p['id']] == null ? Icons.upload_file : Icons.check_circle,
                    color: docs[p['id']] == null ? null : AppColors.success),
                title: Text(p['name'] as String),
                subtitle: Text(docs[p['id']] == null ? t.agrDocsMissing : t.agrDocsSaved),
                trailing: OutlinedButton(
                  onPressed: () async {
                    if (await _edit(context, p, docs[p['id']] as Map?)) reload();
                  },
                  child: Text(docs[p['id']] == null ? t.agr('upload') : t.change),
                ),
              ),
          ]),
        );
      },
    );
  }
}
