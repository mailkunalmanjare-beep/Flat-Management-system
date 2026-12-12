import 'package:flutter/material.dart';

import 'card.dart';
import 'format.dart';
import 'phone_otp.dart';
import 'theme.dart';
import 'widgets.dart';

/// ADR-044: the rent agreement's person / witness form and read-only view, shared by all three websites.
/// Field names match Spring's `AgreementForm`; [AgrText] turns a field, option or status into the app's language.
typedef AgrText = String Function(String key);

/// Picks and uploads one file; null when cancelled or failed (the app shows the error).
typedef AgrUpload = Future<({String key, String name})?> Function(bool imagesOnly);

ChipTone agreementTone(String? s) => switch (s) {
      'REGISTERED' => ChipTone.success,
      'REJECTED' => ChipTone.danger,
      'IN_PROCESS' => ChipTone.primary,
      'CANCELLED' => ChipTone.neutral,
      _ => ChipTone.warning,
    };

/// What is typed and uploaded for the owner, the tenant or a witness.
class AgreementPerson {
  AgreementPerson(Map? m, {this.witness = false}) {
    final a = (m ?? const {}).cast<String, dynamic>();
    for (final k in text) {
      c[k] = TextEditingController(text: a[k] as String? ?? '');
    }
    c['mobile']!.text = c['mobile']!.text.replaceFirst('+91', '');
    dateOfBirth = DateTime.tryParse(a['dateOfBirth'] as String? ?? '');
    for (final e in a.entries) {
      if (e.key.endsWith('Key') && e.value is String) files[e.key] = e.value as String;
    }
  }

  final bool witness;
  final c = <String, TextEditingController>{};
  final files = <String, String>{};
  DateTime? dateOfBirth;

  List<String> get text => witness
      ? const ['name', 'mobile', 'address', 'aadhaarLast4']
      : const ['name', 'mobile', 'email', 'occupation', 'address', 'aadhaarLast4', 'panLast4'];

  Map<String, dynamic> toJson() => {
        for (final k in text) k: c[k]!.text.trim().isEmpty ? null : c[k]!.text.trim(),
        'mobile': indianMobile(c['mobile']!.text),
        'aadhaarLast4': c['aadhaarLast4']!.text.trim(),
        if (!witness) ...{
          'panLast4': c['panLast4']!.text.trim().toUpperCase(),
          'dateOfBirth': dateOfBirth == null ? null : isoDate(dateOfBirth!),
        },
        ...files,
      };
}

/// The typed details. Put it inside a [Form].
class AgreementPersonFields extends StatefulWidget {
  const AgreementPersonFields({super.key, required this.person, required this.l, this.emailRequired = false});

  final AgreementPerson person;
  final AgrText l;
  final bool emailRequired;

  @override
  State<AgreementPersonFields> createState() => _AgreementPersonFieldsState();
}

class _AgreementPersonFieldsState extends State<AgreementPersonFields> {
  @override
  Widget build(BuildContext context) {
    final p = widget.person, l = widget.l;
    String? check(String k, String v) {
      final optional = k == 'occupation' || (k == 'email' && !widget.emailRequired);
      if (v.isEmpty) return optional ? null : l('required');
      return switch (k) {
        'mobile' => indianMobile(v) == null ? l('badMobile') : null,
        'email' => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v) ? null : l('badEmail'),
        'aadhaarLast4' => RegExp(r'^\d{4}$').hasMatch(v) ? null : l('badLast4'),
        'panLast4' => RegExp(r'^[0-9A-Za-z]{4}$').hasMatch(v) ? null : l('badLast4'),
        _ => null,
      };
    }

    Widget text(String k) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: TextFormField(
            key: ValueKey('agr-$k'),
            controller: p.c[k],
            maxLength: switch (k) { 'address' => 300, 'name' || 'email' => 120, 'occupation' => 60, 'aadhaarLast4' || 'panLast4' => 4, _ => null },
            maxLines: k == 'address' ? 2 : 1,
            decoration: InputDecoration(
              labelText: '${l(k)}${k == 'occupation' || (k == 'email' && !widget.emailRequired) ? '' : ' *'}',
              prefixText: k == 'mobile' ? '+91 ' : null,
              counterText: '',
            ),
            validator: (v) => check(k, (v ?? '').trim()),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final k in p.text) ...[
        text(k),
        if (k == 'mobile' && !p.witness)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AgreementDateField(
              label: '${l('dateOfBirth')} *',
              value: p.dateOfBirth,
              requiredText: l('required'),
              first: DateTime(1920),
              last: DateTime.now().subtract(const Duration(days: 1)),
              onPicked: (d) => setState(() => p.dateOfBirth = d),
            ),
          ),
      ],
      Text(l('idHelp'), style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
      const SizedBox(height: 12),
    ]);
  }
}

class AgreementDateField extends StatelessWidget {
  const AgreementDateField(
      {super.key, required this.label, required this.value, required this.requiredText, required this.first, required this.last, required this.onPicked});

  final String label, requiredText;
  final DateTime? value;
  final DateTime first, last;
  final ValueChanged<DateTime> onPicked;

  @override
  Widget build(BuildContext context) => FormField<DateTime>(
        validator: (_) => value == null ? requiredText : null,
        builder: (f) => InkWell(
          onTap: () async {
            final start = value ?? (last.isBefore(DateTime.now()) ? DateTime(last.year - 25) : DateTime.now());
            final d = await showDatePicker(
                context: context, firstDate: first, lastDate: last, initialDate: start.isBefore(first) ? first : start.isAfter(last) ? last : start);
            if (d != null) {
              onPicked(d);
              f.didChange(d);
            }
          },
          child: InputDecorator(
            isEmpty: value == null,
            decoration: InputDecoration(labelText: label, errorText: f.errorText, suffixIcon: const Icon(Icons.event)),
            child: Text(value == null ? '' : fmtDate(value)),
          ),
        ),
      );
}

/// Upload rows for [keys]; a missing required one is an error when the surrounding [Form] is validated.
class AgreementUploads extends StatefulWidget {
  const AgreementUploads({super.key, required this.files, required this.keys, required this.l, required this.upload, this.optional = const {}});

  final Map<String, String> files;
  final List<String> keys;
  final Set<String> optional;
  final AgrText l;
  final AgrUpload upload;

  @override
  State<AgreementUploads> createState() => _AgreementUploadsState();
}

class _AgreementUploadsState extends State<AgreementUploads> {
  final _names = <String, String>{};

  @override
  Widget build(BuildContext context) {
    final l = widget.l, files = widget.files;
    return Column(children: [
      for (final k in widget.keys)
        FormField<String>(
          key: ValueKey('upload-$k'),
          validator: (_) => files[k] == null && !widget.optional.contains(k) ? l('needFile') : null,
          builder: (f) => ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(files[k] == null ? Icons.upload_file : Icons.check_circle, color: files[k] == null ? null : AppColors.success),
            title: Text('${l(k)}${widget.optional.contains(k) ? '' : ' *'}'),
            subtitle: Text(
              f.errorText ?? _names[k] ?? (files[k] != null ? l('uploaded') : l(k == 'photoKey' ? 'imageRule' : 'fileRule')),
              style: f.hasError ? const TextStyle(color: AppColors.danger) : null,
            ),
            trailing: OutlinedButton(
              onPressed: () async {
                final r = await widget.upload(k == 'photoKey');
                if (r == null || !mounted) return;
                setState(() {
                  files[k] = r.key;
                  _names[k] = r.name;
                });
                f.didChange(r.key);
                f.validate();
              },
              child: Text(files[k] == null ? l('upload') : l('replace')),
            ),
          ),
        ),
    ]);
  }
}

/// Read-only card for one part (terms, owner, tenant, a witness, property documents). Documents get an open button
/// only when [onOpen] is given and the part holds their keys.
class AgreementPartCard extends StatelessWidget {
  const AgreementPartCard({super.key, required this.title, required this.part, required this.l, this.onOpen, this.extra = const []});

  final String title;
  final Map? part;
  final AgrText l;
  final void Function(String key)? onOpen;
  final List<(String, String)> extra;

  static const _order = [
    'startDate', 'endDate', 'months', 'rent', 'deposit', 'purpose', 'lockInMonths', 'noticeMonths', 'maintenance', 'maintenanceAmount', //
    'name', 'mobile', 'email', 'dateOfBirth', 'occupation', 'address', 'aadhaarLast4', 'panLast4', 'proofType',
  ];
  static const _files = ['aadhaarKey', 'panKey', 'photoKey', 'addressProofKey', 'ownershipKey', 'electricityKey'];

  String _value(String k, Object v) => switch (k) {
        'startDate' || 'endDate' || 'dateOfBirth' => fmtDate(v),
        'rent' || 'deposit' || 'maintenanceAmount' => inr(v),
        'purpose' || 'maintenance' || 'proofType' => l('$v'),
        _ => '$v',
      };

  @override
  Widget build(BuildContext context) {
    final p = part ?? const {};
    final rows = [...extra, for (final k in _order) if (p[k] != null && '${p[k]}'.isNotEmpty) (l(k), _value(k, p[k] as Object))];
    return Padding(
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
                SizedBox(width: 170, child: Text(k, style: const TextStyle(color: AppColors.textMuted))),
                Expanded(child: SelectableText(v)),
              ]),
            ),
          if (onOpen != null && _files.any((k) => p[k] != null)) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final k in _files)
                if (p[k] != null)
                  OutlinedButton.icon(icon: const Icon(Icons.open_in_new, size: 16), label: Text(l(k)), onPressed: () => onOpen!(p[k] as String)),
            ]),
          ],
        ]),
      ),
    );
  }
}

/// Whole months from [start] to [end] inclusive (1 Dec – 31 Oct = 11), at least 1.
int agreementMonths(DateTime start, DateTime end) {
  final e = DateTime(end.year, end.month, end.day + 1);
  final n = (e.year - start.year) * 12 + e.month - start.month - (e.day < start.day ? 1 : 0);
  return n < 1 ? 1 : n;
}
