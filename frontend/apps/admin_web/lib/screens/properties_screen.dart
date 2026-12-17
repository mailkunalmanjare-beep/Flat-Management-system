import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../data/properties.dart';
import '../l10n/app_localizations.dart';
import 'common.dart';
import 'shell.dart';

/// P1-PROP-01/02: grid of property tiles (uiux.md §7 Properties).
class PropertiesScreen extends StatefulWidget {
  const PropertiesScreen({super.key, required this.session, required this.repo});

  final AppSession session;
  final PropertyRepo repo;

  @override
  State<PropertiesScreen> createState() => _PropertiesScreenState();
}

class _PropertiesScreenState extends State<PropertiesScreen> {
  late Future<List<PropertySummary>> _load = remember('properties', widget.repo.list());

  void _reload() => setState(() {
        _load = remember('properties', widget.repo.list());
      });

  Future<void> _edit([PropertySummary? p]) async {
    final id = await showDialog<String>(context: context, useSafeArea: false, builder: (_) => PropertyDialog(repo: widget.repo, property: p));
    if (id == null || !mounted) return;
    // a new property has no flats yet: go straight to adding them (P1-PROP-09)
    p == null ? context.go('/properties/$id?add=1') : _reload();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Reload(
      refresh: () async {
        _reload();
        await _load.then<void>((_) {}, onError: (_) {});
      },
      child: AdminShell(
      session: widget.session,
      title: t.propertiesTitle,
      actions: [
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: _edit,
          icon: const Icon(Icons.add),
          label: Text(t.addProperty),
        ),
      ],
      child: FutureBuilder(
        future: _load,
        initialData: recalled<List<PropertySummary>>('properties'),
        builder: (context, snap) {
          if (snap.hasError) return loadError(context, snap.error!, _reload);
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final items = snap.data!;
          if (items.isEmpty) {
            return EmptyState(icon: Icons.apartment_outlined, message: t.noProperties, actionLabel: t.addProperty, onAction: _edit);
          }
          final tiles = [
              for (final p in items)
                TileCard(
                  icon: Icons.apartment_outlined,
                  title: p.name,
                  caption: p.city,
                  trailing: IconButton(
                    tooltip: t.editProperty,
                    icon: const Icon(Icons.edit_outlined, color: AppColors.textMuted),
                    onPressed: () => _edit(p),
                  ),
                  footer: Text(t.flatsSummary(p.flatCount, p.occupied), style: Theme.of(context).textTheme.bodySmall),
                  onTap: () => openPage(context, '/properties/${p.id}', _reload),
                ),
            ];
          if (isPhone(context)) {
            return ListView(padding: panelPaddingOf(context), children: [
              for (final tile in tiles) Padding(padding: const EdgeInsets.only(bottom: 12), child: tile),
            ]);
          }
          return GridView.extent(
            padding: const EdgeInsets.fromLTRB(8, 8, 24, 24),
            maxCrossAxisExtent: 320,
            mainAxisSpacing: 24,
            crossAxisSpacing: 24,
            childAspectRatio: 1.35,
            children: tiles,
          );
        },
      ),
    ));
  }
}

class PropertyDialog extends StatefulWidget {
  const PropertyDialog({super.key, required this.repo, this.property});

  final PropertyRepo repo;
  final PropertySummary? property;

  @override
  State<PropertyDialog> createState() => _PropertyDialogState();
}

class _PropertyDialogState extends State<PropertyDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.property?.name);
  late final _address = TextEditingController(text: widget.property?.address);
  late final _city = TextEditingController(text: widget.property?.city);
  late final _state = TextEditingController(text: widget.property?.state);
  late final _pincode = TextEditingController(text: widget.property?.pincode);
  bool _busy = false;

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    String? id;
    final ok = await runWrite(
      context,
      () async => id = await widget.repo.saveProperty(widget.property?.id, {
        'name': _name.text.trim(),
        'address': _address.text.trim(),
        'city': _city.text.trim(),
        'state': _state.text.trim(),
        'pincode': _pincode.text.trim(),
      }),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context, id);
  }

  Future<void> _archive() async {
    final t = AppLocalizations.of(context);
    if (!await confirm(context, t.archivePropertyConfirm, t.archive) || !mounted) return;
    if (await runWrite(context, () => widget.repo.archiveProperty(widget.property!.id)) && mounted) {
      Navigator.pop(context, widget.property!.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    Widget field(TextEditingController c, String label, {String? Function(String)? validate, TextInputType? type}) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: TextFormField(
            controller: c,
            keyboardType: type,
            decoration: InputDecoration(labelText: label),
            validator: validate == null ? null : (v) => validate(v ?? ''),
          ),
        );
    return AppDialog(
      title: widget.property == null ? t.addProperty : t.editProperty,
      width: 440,
      content: Form(
          key: _form,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              field(_name, t.propertyName, validate: (v) => v.trim().isEmpty ? t.required : null),
              field(_address, t.address),
              Row(children: [
                Expanded(child: field(_city, t.city)),
                const SizedBox(width: 16),
                Expanded(child: field(_state, t.state)),
              ]),
              field(_pincode, t.pincode,
                  type: TextInputType.number,
                  validate: (v) => v.trim().isEmpty || RegExp(r'^[1-9]\d{5}$').hasMatch(v.trim()) ? null : t.invalidPincode),
            ]),
      ),
      actions: [
        if (widget.property != null)
          TextButton(
            onPressed: _busy ? null : _archive,
            child: Text(t.archive, style: const TextStyle(color: AppColors.danger)),
          ),
        TextButton(onPressed: () => Navigator.pop(context), child: Text(t.cancel)),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
          onPressed: _busy ? null : _save,
          child: Text(t.save),
        ),
      ],
    );
  }
}
