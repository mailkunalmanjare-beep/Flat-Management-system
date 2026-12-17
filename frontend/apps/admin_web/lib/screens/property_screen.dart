import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../data/properties.dart';
import '../l10n/app_localizations.dart';
import '../web_io.dart';
import 'add_flats_dialog.dart';
import 'building_view.dart';
import 'common.dart';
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

/// A flat's status, or "Lease missing" when a tenant lives there without one (the stored status stays Vacant, P1-PROP-05).
Widget flatChip(AppLocalizations t, String status, {bool leaseMissing = false}) =>
    leaseMissing ? StatusChip(t.leaseMissing, ChipTone.warning) : StatusChip(flatStatusLabel(t, status), flatTone(status));

/// P1-PROP-03..06, 09: each block drawn as a building (uiux.md §7 Building view).
class PropertyScreen extends StatefulWidget {
  const PropertyScreen({super.key, required this.session, required this.repo, required this.propertyId, this.addFlats = false});

  /// Open the Add flats form once the page has loaded.
  final bool addFlats;

  final AppSession session;
  final PropertyRepo repo;
  final String propertyId;

  @override
  State<PropertyScreen> createState() => _PropertyScreenState();
}

class _PropertyScreenState extends State<PropertyScreen> {
  late Future<(PropertySummary, List<BlockRow>, List<FlatRow>)> _load = remember('property:${widget.propertyId}', widget.repo.detail(widget.propertyId));
  String? _block; // null = all
  String? _type; // null = all
  int _tab = 0; // all, vacant, occupied, due

  void _reload() => setState(() {
        _load = remember('property:${widget.propertyId}', widget.repo.detail(widget.propertyId));
      });

  @override
  void initState() {
    super.initState();
    if (!widget.addFlats) return;
    _load.then((d) async {
      if (!mounted) return;
      await _addFlats(d);
      if (mounted) context.go('/properties/${widget.propertyId}'); // drop ?add=1, so a refresh doesn't reopen the form
    }, onError: (_) {}); // the page shows the load error
  }

  Future<void> _addFlats((PropertySummary, List<BlockRow>, List<FlatRow>) d) async {
    final (property, blocks, flats) = d;
    final result = await showDialog<String>(
      context: context,
      barrierDismissible: false, // a stray click must not lose a filled form
      useSafeArea: false,
      builder: (_) => AddFlatsDialog(
        propertyName: property.name,
        blocks: blocks,
        flats: flats,
        blockId: _block,
        planRoom: widget.repo.planRoom(),
        onSave: ({blockId, newBlockName, required flats}) =>
            widget.repo.addFlats(widget.propertyId, blockId: blockId, newBlockName: newBlockName, flats: flats),
      ),
    );
    if (!mounted) return;
    if (result == 'saved') _reload();
    if (result == 'single') await _editFlat(blocks);
  }

  bool _matches(FlatRow f) =>
      (_type == null || f.type == _type) &&
      switch (_tab) {
        1 => f.status == 'VACANT',
        2 => f.status == 'OCCUPIED',
        3 => f.status != 'VACANT' && f.due > 0,
        _ => true,
      };

  Future<void> _editFlat(List<BlockRow> blocks, [FlatRow? flat]) async {
    final saved = await showDialog<String>(
      context: context,
      useSafeArea: false,
      builder: (_) => FlatDialog(repo: widget.repo, propertyId: widget.propertyId, blocks: blocks, flat: flat, blockId: _block),
    );
    if (saved != null) _reload();
  }

  Future<void> _import() async {
    final added = await showDialog<bool>(
        context: context, useSafeArea: false, builder: (_) => ImportFlatsDialog(repo: widget.repo, propertyId: widget.propertyId));
    if (added == true) _reload();
  }

  /// The block name typed in a small dialog, trimmed; null when cancelled or left empty.
  Future<String?> _blockName(String title, [String initial = '']) async {
    final t = AppLocalizations.of(context);
    final c = TextEditingController(text: initial);
    final name = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 360,
          child: TextField(
            controller: c,
            autofocus: true,
            maxLength: 40,
            decoration: InputDecoration(labelText: t.blockName, counterText: ''),
            onSubmitted: (v) => Navigator.pop(d, v),
          ),
        ),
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
    c.dispose();
    final trimmed = name?.trim() ?? '';
    return trimmed.isEmpty || trimmed == initial || !mounted ? null : trimmed;
  }

  Future<void> _addBlock() async {
    final name = await _blockName(AppLocalizations.of(context).addBlock);
    if (name != null && mounted && await runWrite(context, () => widget.repo.addBlock(widget.propertyId, name))) _reload();
  }

  Future<void> _renameBlock(BlockRow b) async {
    final name = await _blockName(AppLocalizations.of(context).renameBlock, b.name);
    if (name != null && mounted && await runWrite(context, () => widget.repo.renameBlock(b.id, name))) _reload();
  }

  /// The block goes with its flats; flats with a tenant block it (the API checks the same), so say which.
  Future<void> _deleteBlock(BlockRow b, List<FlatRow> flats) async {
    final t = AppLocalizations.of(context);
    final inside = flats.where((f) => f.blockId == b.id).toList();
    final occupied = [for (final f in inside) if (f.status == 'OCCUPIED') f.number]..sort();
    if (occupied.isNotEmpty) {
      await showDialog<void>(
        context: context,
        builder: (d) => AlertDialog(
          title: Text(t.deleteBlock),
          content: Text(t.blockHasTenants(b.name, occupied.join(', '))),
          actions: [FilledButton(onPressed: () => Navigator.pop(d), child: Text(t.ok))],
        ),
      );
      return;
    }
    final message = inside.isEmpty ? t.deleteBlockConfirm(b.name) : t.deleteBlockAndFlatsConfirm(b.name, inside.length);
    if (!await confirm(context, message, t.delete) || !mounted) return;
    if (await runWrite(context, () => widget.repo.deleteBlock(b.id))) {
      if (_block == b.id) _block = null;
      _reload();
    }
  }

  /// Flats outside any block have no block to delete: they go one by one (the API refuses a flat with a tenant).
  Future<void> _deleteFlats(String name, List<FlatRow> inside) async {
    final t = AppLocalizations.of(context);
    final occupied = [for (final f in inside) if (f.status == 'OCCUPIED') f.number]..sort();
    if (occupied.isNotEmpty) {
      await showDialog<void>(
        context: context,
        builder: (d) => AlertDialog(
          title: Text(t.deleteAllFlats),
          content: Text(t.blockHasTenants(name, occupied.join(', '))),
          actions: [FilledButton(onPressed: () => Navigator.pop(d), child: Text(t.ok))],
        ),
      );
      return;
    }
    if (!await confirm(context, t.deleteAllFlatsConfirm(inside.length), t.delete) || !mounted) return;
    await runWrite(context, () async {
      for (final f in inside) {
        await widget.repo.archiveFlat(f.id);
      }
    });
    _reload();
  }

  Future<void> _deleteFlat(FlatRow f) async {
    final t = AppLocalizations.of(context);
    if (!await confirm(context, t.deleteFlatConfirm(f.number), t.delete) || !mounted) return;
    if (await runWrite(context, () => widget.repo.archiveFlat(f.id))) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return FutureBuilder(
      future: _load,
      initialData: recalled<(PropertySummary, List<BlockRow>, List<FlatRow>)>('property:${widget.propertyId}'),
      builder: (context, snap) {
        final title = snap.data?.$1.name ?? t.propertiesTitle;
        Widget body;
        List<Widget> actions = const [];
        if (snap.hasError) {
          body = loadError(context, snap.error!, _reload);
        } else if (!snap.hasData) {
          body = const Center(child: CircularProgressIndicator());
        } else {
          final (property, blocks, flats) = snap.data!;
          final types = flatTypes.where((ty) => flats.any((f) => f.type == ty)).toList();
          actions = [
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: () => _addFlats(snap.data!),
              icon: const Icon(Icons.add),
              label: Text(t.addFlats),
            ),
            PopupMenuButton<VoidCallback>(
              tooltip: t.moreActions,
              onSelected: (run) => run(),
              itemBuilder: (_) => [
                PopupMenuItem(value: () => _editFlat(blocks), child: Text(t.addOneFlat)),
                PopupMenuItem(value: _addBlock, child: Text(t.addBlock)),
                PopupMenuItem(value: _import, child: Text(t.importFlats)),
              ],
            ),
          ];
          Widget building(BlockRow? block, String title) => Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: BuildingView(
                  title: title,
                  flats: flats.where((f) => f.blockId == block?.id).toList(),
                  matches: _matches,
                  onOpen: (f) => context.push('/flats/${f.id}').then((_) {
                    if (mounted) _reload();
                  }),
                  onRenameBlock: block == null ? null : () => _renameBlock(block),
                  onDeleteBlock: block == null ? null : () => _deleteBlock(block, flats),
                  onDeleteAll: block == null ? () => _deleteFlats(title, flats.where((f) => f.blockId == null).toList()) : null,
                  onEditFlat: (f) => _editFlat(blocks, f),
                  onDeleteFlat: _deleteFlat,
                ),
              );
          body = flats.isEmpty && blocks.isEmpty
              ? EmptyState(icon: Icons.door_front_door_outlined, message: t.noFlats, actionLabel: t.addFlats, onAction: () => _addFlats(snap.data!))
              : ListView(padding: panelPaddingOf(context), children: [
                  Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    if (blocks.isNotEmpty)
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        ChoiceChip(label: Text(t.allBlocks), selected: _block == null, onSelected: (_) => setState(() => _block = null)),
                        for (final b in blocks)
                          ChoiceChip(label: Text(b.name), selected: _block == b.id, onSelected: (_) => setState(() => _block = b.id)),
                      ]),
                    PillTabs(
                      labels: [t.all, t.statusVacant, t.statusOccupied, t.filterDue],
                      selected: _tab,
                      onSelect: (i) => setState(() => _tab = i),
                    ),
                    if (types.length > 1)
                      PopupMenuButton<String>(
                        tooltip: t.flatType,
                        onSelected: (v) => setState(() => _type = v.isEmpty ? null : v),
                        itemBuilder: (_) => [
                          PopupMenuItem(value: '', child: Text(t.allTypes)),
                          for (final ty in types) PopupMenuItem(value: ty, child: Text(typeLabel(t, ty))),
                        ],
                        child: IgnorePointer(child: GreyPill(height: isPhone(context) ? 48 : 38, label: _type == null ? t.allTypes : typeLabel(t, _type!), dropdown: true)),
                      ),
                  ]),
                  const SizedBox(height: 16),
                  for (final b in blocks)
                    if (_block == null || _block == b.id) building(b, b.name),
                  if (_block == null && flats.any((f) => f.blockId == null))
                    building(null, blocks.isEmpty ? property.name : t.noBlock),
                ]);
        }
        return Reload(
          refresh: () async {
            _reload();
            await _load.then<void>((_) {}, onError: (_) {});
          },
          child: AdminShell(session: widget.session, title: title, actions: actions, child: body),
        );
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
    return AppDialog(
      title: widget.flat == null ? t.addFlat : t.editFlat,
      width: 440,
      content: Form(
          key: _form,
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
                  isExpanded: true,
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
                    isExpanded: true,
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
                  isExpanded: true,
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
    return AppDialog(
      title: t.importFlats,
      width: 520,
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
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

  /// Add flats belongs to one property: ask which only when there is a choice.
  Future<void> _addFlats() async {
    final t = AppLocalizations.of(context);
    final List<Map<String, dynamic>> properties;
    try {
      properties = await Supabase.instance.client.from('properties').select('id,name').isFilter('deleted_at', null).order('name', ascending: true);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.genericError)));
      return;
    }
    if (!mounted) return;
    if (properties.isEmpty) return context.go('/properties');
    final id = properties.length == 1
        ? properties.single['id'] as String
        : await showDialog<String>(
            context: context,
            builder: (d) => SimpleDialog(title: Text(t.chooseProperty), children: [
              for (final p in properties)
                SimpleDialogOption(onPressed: () => Navigator.pop(d, p['id'] as String), child: Text(p['name'] as String)),
            ]),
          );
    if (id != null && mounted) context.go('/properties/$id?add=1');
  }

  Future<List<Map<String, dynamic>>> _fetch() async {
    final db = Supabase.instance.client;
    final r = await Future.wait<List<dynamic>>([
      db.from('flats').select('id,number,type,status,properties(name),blocks(name)').isFilter('deleted_at', null).order('number'),
      db.from('occupants').select('flat_id,name,kind').eq('status', 'ACTIVE').isFilter('deleted_at', null),
      db.from('v_flat_balance').select('flat_id,due,overdue'),
    ]);
    final names = <String, List<String>>{};
    final tenants = {for (final o in r[1]) if (o['kind'] == 'TENANT') o['flat_id']};
    for (final o in r[1]) {
      (names[o['flat_id'] as String] ??= []).add(o['name'] as String);
    }
    final dues = {for (final b in r[2]) b['flat_id']: b};
    return [
      for (final f in r[0])
        {
          ...(f as Map<String, dynamic>),
          'occupant': names[f['id']]?.join(', '),
          'leaseMissing': f['status'] != 'OCCUPIED' && tenants.contains(f['id']),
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
          body = ListView(padding: panelPaddingOf(context), children: [
            Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
              PillTabs(labels: [t.all, t.statusOccupied, t.statusVacant], selected: _tab, onSelect: (i) => setState(() => _tab = i)),
              filterBox(
                context,
                280,
                TextField(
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
                phoneTrailing: 5,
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
                      Align(alignment: Alignment.centerLeft, child: flatChip(t, f['status'] as String, leaseMissing: f['leaseMissing'] as bool)),
                    ],
                ],
              ),
          ]);
        }
        return Reload(
          refresh: () async {
            setState(() {
              _load = _fetch();
            });
            await _load.then<void>((_) {}, onError: (_) {});
          },
          child: AdminShell(
          session: widget.session,
          title: t.navFlats,
          actions: [
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
              onPressed: _addFlats,
              icon: const Icon(Icons.add),
              label: Text(t.addFlats),
            ),
          ],
          subtitle: snap.hasData ? t.flatsCount(snap.data!.length, snap.data!.where((f) => f['status'] == 'OCCUPIED').length) : null,
          child: body,
        ));
      },
    );
  }
}
