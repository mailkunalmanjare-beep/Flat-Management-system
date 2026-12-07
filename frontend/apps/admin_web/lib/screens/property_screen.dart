import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../data/properties.dart';
import '../l10n/app_localizations.dart';
import '../web_io.dart';
import 'shell.dart';

/// Flat status → chip tone (uiux.md §4).
ChipTone flatTone(String status) => switch (status) {
      'OCCUPIED' => ChipTone.success,
      'MAINTENANCE' => ChipTone.warning,
      _ => ChipTone.neutral,
    };

String flatStatusLabel(AppLocalizations t, String status) => switch (status) {
      'OCCUPIED' => t.statusOccupied,
      'MAINTENANCE' => t.statusMaintenance,
      _ => t.statusVacant,
    };

/// P1-PROP-03..06: blocks as tabs, flats as tiles (uiux.md §7 Flats grid).
class PropertyScreen extends StatefulWidget {
  const PropertyScreen({super.key, required this.session, required this.repo, required this.propertyId});

  final AppSession session;
  final PropertyRepo repo;
  final String propertyId;

  @override
  State<PropertyScreen> createState() => _PropertyScreenState();
}

class _PropertyScreenState extends State<PropertyScreen> {
  late Future<(PropertySummary, List<BlockRow>, List<FlatRow>)> _load = widget.repo.detail(widget.propertyId);
  String? _block; // null = all

  void _reload() => setState(() => _load = widget.repo.detail(widget.propertyId));

  Future<void> _editFlat(List<BlockRow> blocks, [FlatRow? flat]) async {
    final saved = await showDialog<String>(
      context: context,
      builder: (_) => FlatDialog(repo: widget.repo, propertyId: widget.propertyId, blocks: blocks, flat: flat, blockId: _block),
    );
    if (saved != null) _reload();
  }

  Future<void> _import() async {
    final added = await showDialog<bool>(
        context: context, builder: (_) => ImportFlatsDialog(repo: widget.repo, propertyId: widget.propertyId));
    if (added == true) _reload();
  }

  Future<void> _addBlock() async {
    final t = AppLocalizations.of(context);
    final c = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(t.addBlock),
        content: TextField(controller: c, autofocus: true, decoration: InputDecoration(labelText: t.blockName),
            onSubmitted: (v) => Navigator.pop(d, v)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: Text(t.cancel)),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
            onPressed: () => Navigator.pop(d, c.text),
            child: Text(t.save),
          ),
        ],
      ),
    );
    if (name == null || name.trim().isEmpty || !mounted) return;
    if (await runWrite(context, () => widget.repo.addBlock(widget.propertyId, name.trim()))) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return FutureBuilder(
      future: _load,
      builder: (context, snap) {
        final title = snap.data?.$1.name ?? t.propertiesTitle;
        Widget body;
        List<Widget> actions = const [];
        if (snap.hasError) {
          body = loadError(context, snap.error!, _reload);
        } else if (!snap.hasData) {
          body = const Center(child: CircularProgressIndicator());
        } else {
          final (_, blocks, allFlats) = snap.data!;
          final flats = _block == null ? allFlats : allFlats.where((f) => f.blockId == _block).toList();
          actions = [
            OutlinedButton.icon(onPressed: _import, icon: const Icon(Icons.upload_file_outlined), label: Text(t.importFlats)),
            const SizedBox(width: 8),
            OutlinedButton.icon(onPressed: _addBlock, icon: const Icon(Icons.add), label: Text(t.addBlock)),
            const SizedBox(width: 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: () => _editFlat(blocks),
              icon: const Icon(Icons.add),
              label: Text(t.addFlat),
            ),
          ];
          body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (blocks.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 24, 8),
                child: Wrap(spacing: 8, children: [
                  ChoiceChip(label: Text(t.allBlocks), selected: _block == null, onSelected: (_) => setState(() => _block = null)),
                  for (final b in blocks)
                    ChoiceChip(label: Text(b.name), selected: _block == b.id, onSelected: (_) => setState(() => _block = b.id)),
                ]),
              ),
            Expanded(
              child: flats.isEmpty
                  ? EmptyState(icon: Icons.door_front_door_outlined, message: t.noFlats, actionLabel: t.addFlat,
                      onAction: () => _editFlat(blocks))
                  : GridView.extent(
                      padding: const EdgeInsets.fromLTRB(8, 8, 24, 24),
                      maxCrossAxisExtent: 220,
                      mainAxisSpacing: 16,
                      crossAxisSpacing: 16,
                      childAspectRatio: 1.05,
                      children: [
                        for (final f in flats)
                          TileCard(
                            icon: Icons.door_front_door_outlined,
                            title: f.number,
                            caption: [f.type, if (f.floor != null) '${t.floor} ${f.floor}'].join(' · '),
                            // P1-PROP-06: dot = dues (red overdue, amber due, green paid, grey vacant); colour never alone
                            trailing: f.status == 'VACANT'
                                ? null
                                : Text(f.due > 0 ? inr(f.due) : '✓',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: f.overdue > 0 ? AppColors.danger : f.due > 0 ? AppColors.warning : AppColors.success)),
                            footer: StatusChip(flatStatusLabel(t, f.status), flatTone(f.status)),
                            onTap: () => context.push('/flats/${f.id}').then((_) => _reload()),
                          ),
                      ],
                    ),
            ),
          ]);
        }
        return AdminShell(session: widget.session, title: title, actions: actions, child: body);
      },
    );
  }
}

class FlatDialog extends StatefulWidget {
  const FlatDialog({super.key, required this.repo, required this.propertyId, required this.blocks, this.flat, this.blockId});

  final PropertyRepo repo;
  final String propertyId;
  final List<BlockRow> blocks;
  final FlatRow? flat;
  final String? blockId;

  @override
  State<FlatDialog> createState() => _FlatDialogState();
}

class _FlatDialogState extends State<FlatDialog> {
  final _form = GlobalKey<FormState>();
  late final _number = TextEditingController(text: widget.flat?.number);
  late final _floor = TextEditingController(text: widget.flat?.floor?.toString());
  late final _area = TextEditingController(text: widget.flat?.areaSqft?.toStringAsFixed(0));
  late String _type = widget.flat?.type ?? '2BHK';
  late String? _block = widget.flat?.blockId ?? widget.blockId;
  late String _status = widget.flat?.status ?? 'VACANT';
  bool _busy = false;

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final ok = await runWrite(
      context,
      () => widget.repo.saveFlat(widget.flat?.id, {
        'propertyId': widget.propertyId,
        'blockId': _block,
        'number': _number.text.trim(),
        'floor': int.tryParse(_floor.text.trim()),
        'type': _type,
        'areaSqft': double.tryParse(_area.text.trim()),
        if (widget.flat != null) 'status': _status,
      }),
    );
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.pop(context, 'saved');
  }

  Future<void> _archive() async {
    final t = AppLocalizations.of(context);
    if (!await confirm(context, t.archiveFlatConfirm(widget.flat!.number), t.archive) || !mounted) return;
    if (await runWrite(context, () => widget.repo.archiveFlat(widget.flat!.id)) && mounted) Navigator.pop(context, 'archived');
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final occupied = widget.flat?.status == 'OCCUPIED';
    String? optionalInt(String? v) => (v ?? '').trim().isEmpty || int.tryParse(v!.trim()) != null ? null : t.invalidNumber;
    return AlertDialog(
      title: Text(widget.flat == null ? t.addFlat : t.editFlat),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextFormField(
                controller: _number,
                autofocus: true,
                decoration: InputDecoration(labelText: t.flatNumber, hintText: 'A-101'),
                validator: (v) => (v ?? '').trim().isEmpty ? t.required : null,
              ),
              const SizedBox(height: 16),
              if (widget.blocks.isNotEmpty) ...[
                DropdownButtonFormField<String?>(
                  initialValue: _block,
                  decoration: InputDecoration(labelText: t.blockName),
                  items: [
                    DropdownMenuItem(value: null, child: Text(t.noBlock)),
                    for (final b in widget.blocks) DropdownMenuItem(value: b.id, child: Text(b.name)),
                  ],
                  onChanged: (v) => setState(() => _block = v),
                ),
                const SizedBox(height: 16),
              ],
              Row(children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    initialValue: _type,
                    decoration: InputDecoration(labelText: t.flatType),
                    items: [for (final ty in flatTypes) DropdownMenuItem(value: ty, child: Text(ty))],
                    onChanged: (v) => setState(() => _type = v!),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: TextFormField(
                    controller: _floor,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(labelText: t.floor),
                    validator: optionalInt,
                  ),
                ),
              ]),
              const SizedBox(height: 16),
              TextFormField(
                controller: _area,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: t.area),
                validator: (v) => (v ?? '').trim().isEmpty || (double.tryParse(v!.trim()) ?? 0) > 0 ? null : t.invalidNumber,
              ),
              if (widget.flat != null) ...[
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: _status,
                  decoration: InputDecoration(labelText: t.status),
                  items: [
                    for (final s in occupied ? ['OCCUPIED'] : ['VACANT', 'MAINTENANCE'])
                      DropdownMenuItem(value: s, child: Text(flatStatusLabel(t, s))),
                  ],
                  onChanged: occupied ? null : (v) => setState(() => _status = v!),
                ),
              ],
            ]),
          ),
        ),
      ),
      actions: [
        if (widget.flat != null)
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

/// P1-PROP-07: upload the Excel template; shows how many flats were added and why rows were skipped.
class ImportFlatsDialog extends StatefulWidget {
  const ImportFlatsDialog({super.key, required this.repo, required this.propertyId});

  final PropertyRepo repo;
  final String propertyId;

  @override
  State<ImportFlatsDialog> createState() => _ImportFlatsDialogState();
}

class _ImportFlatsDialogState extends State<ImportFlatsDialog> {
  bool _busy = false;
  ImportResult? _result;

  Future<void> _pick() async {
    final file = await pickFile('.xlsx');
    if (!mounted) return;
    setState(() => _busy = true);
    ImportResult? result;
    await runWrite(context, () async => result = await widget.repo.importFlats(widget.propertyId, file.name, file.bytes));
    if (mounted) {
      setState(() {
        _busy = false;
        _result = result ?? _result;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final r = _result;
    return AlertDialog(
      title: Text(t.importFlats),
      content: SizedBox(
        width: 520,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t.importHelp),
          TextButton.icon(
            onPressed: () => openUrl('${AppConfig.apiBaseUrl}/flats/import-template'),
            icon: const Icon(Icons.download_outlined),
            label: Text(t.downloadTemplate),
          ),
          if (_busy) const LinearProgressIndicator(),
          if (r != null) ...[
            const SizedBox(height: 8),
            StatusChip(t.importDone(r.created), r.created > 0 ? ChipTone.success : ChipTone.neutral),
            if (r.errors.isNotEmpty)
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 260),
                child: ListView(shrinkWrap: true, children: [
                  for (final e in r.errors)
                    ListTile(
                      dense: true,
                      leading: const Icon(Icons.error_outline, color: AppColors.danger),
                      title: Text('${t.importRowError(e.row)}${e.number.isEmpty ? '' : ' · ${e.number}'}'),
                      subtitle: Text(e.message),
                    ),
                ]),
              ),
          ],
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, (r?.created ?? 0) > 0), child: Text(t.close)),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
          onPressed: _busy ? null : _pick,
          child: Text(t.chooseFile),
        ),
      ],
    );
  }
}

/// Flats (sidebar): every flat of every property in one table — flat, property, type, occupant, dues, status —
/// with All / Occupied / Vacant tabs and a search box. A row opens the flat page.
class FlatsScreen extends StatefulWidget {
  const FlatsScreen({super.key, required this.session});

  final AppSession session;

  @override
  State<FlatsScreen> createState() => _FlatsScreenState();
}

class _FlatsScreenState extends State<FlatsScreen> {
  late Future<List<Map<String, dynamic>>> _load = _fetch();
  int _tab = 0;
  String _q = '';

  Future<List<Map<String, dynamic>>> _fetch() async {
    final db = Supabase.instance.client;
    final r = await Future.wait<List<dynamic>>([
      db.from('flats').select('id,number,type,status,properties(name),blocks(name)').isFilter('deleted_at', null).order('number'),
      db.from('occupants').select('flat_id,name').eq('status', 'ACTIVE').isFilter('deleted_at', null),
      db.from('v_flat_balance').select('flat_id,due,overdue'),
    ]);
    final names = <String, List<String>>{};
    for (final o in r[1]) {
      (names[o['flat_id'] as String] ??= []).add(o['name'] as String);
    }
    final dues = {for (final b in r[2]) b['flat_id']: b};
    return [
      for (final f in r[0])
        {
          ...(f as Map<String, dynamic>),
          'occupant': names[f['id']]?.join(', '),
          'due': num2(dues[f['id']]?['due']),
          'overdue': num2(dues[f['id']]?['overdue']),
        },
    ];
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return FutureBuilder(
      future: _load,
      builder: (context, snap) {
        Widget body;
        if (snap.hasError) {
          body = loadError(context, snap.error!, () => setState(() {
                    _load = _fetch();
                  }));
        } else if (!snap.hasData) {
          body = const Center(child: CircularProgressIndicator());
        } else {
          String label(Map f) => [(f['blocks'] as Map?)?['name'], f['number']].whereType<String>().join('-');
          final q = _q.toLowerCase();
          final flats = snap.data!.where((f) {
            if (_tab == 1 && f['status'] != 'OCCUPIED') return false;
            if (_tab == 2 && f['status'] == 'OCCUPIED') return false;
            return q.isEmpty ||
                '${label(f)} ${(f['properties'] as Map?)?['name']} ${f['occupant'] ?? ''}'.toLowerCase().contains(q);
          }).toList();
          body = ListView(padding: panelPadding, children: [
            Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
              PillTabs(labels: [t.all, t.statusOccupied, t.statusVacant], selected: _tab, onSelect: (i) => setState(() => _tab = i)),
              SizedBox(
                width: 280,
                child: TextField(
                  decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: t.searchFlatsHint, isDense: true),
                  onChanged: (v) => setState(() => _q = v.trim()),
                ),
              ),
            ]),
            const SizedBox(height: 16),
            if (flats.isEmpty)
              EmptyState(icon: Icons.door_front_door_outlined, message: t.noFlatsFound, actionLabel: t.navProperties, onAction: () => context.go('/properties'))
            else
              TableCard(
                columns: [t.flatNumber, t.property, t.flatType, t.occupant, t.dueColumn, t.status],
                numeric: const {4},
                flex: const [2, 3, 2, 3, 2, 2],
                onTap: (i) => context.push('/flats/${flats[i]['id']}').then((_) => setState(() {
                    _load = _fetch();
                  })),
                rows: [
                  for (final f in flats)
                    [
                      Text(label(f), style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text((f['properties'] as Map?)?['name'] as String? ?? '—'),
                      Text(f['type'] as String),
                      Text(f['occupant'] as String? ?? '—'),
                      Text(
                        f['status'] == 'VACANT' ? '—' : ((f['due'] as num) > 0 ? inr(f['due']) : '✓'),
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: (f['overdue'] as num) > 0 ? AppColors.danger : ((f['due'] as num) > 0 ? AppColors.warning : AppColors.success),
                        ),
                      ),
                      Align(alignment: Alignment.centerLeft, child: StatusChip(flatStatusLabel(t, f['status'] as String), flatTone(f['status'] as String))),
                    ],
                ],
              ),
          ]);
        }
        return AdminShell(
          session: widget.session,
          title: t.navFlats,
          subtitle: snap.hasData ? t.flatsCount(snap.data!.length, snap.data!.where((f) => f['status'] == 'OCCUPIED').length) : null,
          child: body,
        );
      },
    );
  }
}
