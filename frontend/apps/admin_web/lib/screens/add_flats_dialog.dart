import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ui_kit/ui_kit.dart';

import '../data/properties.dart';
import '../l10n/app_localizations.dart';
import 'building_view.dart';
import 'common.dart';
import 'shell.dart';

/// Types offered on the Add flats form, in numbering order.
const bulkTypes = ['1RK', '1BHK', '2BHK', '3BHK', '4BHK', 'SHOP'];
const _maxFlats = 300; // same cap as POST /properties/{id}/flats/bulk
const _maxFloors = 60;

/// The flats to create: floor × 100 + position (ground = 001), skipping numbers already used in the block.
/// [counts] = floor → how many of each [bulkTypes].
List<NewFlat> planFlats(Map<int, List<int>> counts, Set<String> taken) => [
      for (final floor in counts.keys.toList()..sort()) ..._planFloor(floor, counts[floor]!, taken),
    ];

Iterable<NewFlat> _planFloor(int floor, List<int> counts, Set<String> taken) sync* {
  var n = 0;
  for (var i = 0; i < bulkTypes.length; i++) {
    for (var k = 0; k < counts[i]; k++) {
      String number;
      do {
        number = '${floor * 100 + ++n}'.padLeft(3, '0');
      } while (taken.contains(number));
      yield (number: number, floor: floor, type: bulkTypes[i]);
    }
  }
}

/// P1-PROP-09: every flat of a block in one form. Pops 'saved', 'single' (add one flat instead) or null.
class AddFlatsDialog extends StatefulWidget {
  const AddFlatsDialog({
    super.key,
    required this.propertyName,
    required this.blocks,
    required this.flats,
    required this.planRoom,
    required this.onSave,
    this.blockId,
  });

  final String propertyName;
  final List<BlockRow> blocks;
  final List<FlatRow> flats; // the property's flats: their numbers are skipped
  final Future<({int used, int? max})> planRoom;
  final Future<void> Function({String? blockId, String? newBlockName, required List<NewFlat> flats}) onSave;
  final String? blockId;

  @override
  State<AddFlatsDialog> createState() => _AddFlatsDialogState();
}

class _AddFlatsDialogState extends State<AddFlatsDialog> {
  static const _new = '+'; // dropdown value for "New block"
  final _newName = TextEditingController();
  late String? _block = widget.blockId;
  int _floors = 0;
  bool _ground = false, _busy = false;
  final _each = List.filled(bulkTypes.length, 0); // flats of each type on every floor
  final _own = <int, List<int>>{}; // floors laid out differently from [_each]
  int? _editing; // floor whose own steppers are open
  ({int used, int? max})? _room;
  ApiFailure? _error;

  @override
  void initState() {
    super.initState();
    // Only the early warning needs this; the server enforces the limit anyway.
    widget.planRoom.then((r) {
      if (mounted) setState(() => _room = r);
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _newName.dispose();
    super.dispose();
  }

  List<int> get _shownFloors => [for (var f = _floors; f >= 1; f--) f, if (_ground) 0];

  /// Numbers used in the chosen block; a typed name of an existing block means that block.
  Set<String> get _taken {
    var id = _block;
    if (id == _new) {
      id = widget.blocks.where((b) => b.name == _newName.text.trim()).firstOrNull?.id;
      if (id == null) return const {};
    }
    return {for (final f in widget.flats) if (f.blockId == id) f.number};
  }

  Future<void> _save(List<NewFlat> flats) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSave(
        blockId: _block == _new ? null : _block,
        newBlockName: _block == _new ? _newName.text.trim() : null,
        flats: flats,
      );
      if (mounted) Navigator.pop(context, 'saved');
    } on ApiFailure catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final wide = MediaQuery.sizeOf(context).width >= 800;
    final floors = _shownFloors;
    final taken = _taken;
    final flats = planFlats({for (final f in floors) f: _own[f] ?? _each}, taken);
    final count = flats.length;
    final max = _room?.max;
    final overPlan = max != null && _room!.used + count > max;
    final tooMany = count > _maxFlats;
    final ok = count > 0 && !tooMany && !overPlan && !_busy && (_block != _new || _newName.text.trim().isNotEmpty);

    final title = '${t.addFlats} · ${widget.propertyName}';
    final content = Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SizedBox(height: 8),
            // 1 · where and how tall
            Wrap(spacing: 16, runSpacing: 16, crossAxisAlignment: WrapCrossAlignment.center, children: [
              filterBox(
                context,
                220,
                DropdownButtonFormField<String?>(
                  initialValue: _block,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: t.block),
                  items: [
                    DropdownMenuItem(value: null, child: Text(t.noBlock)),
                    for (final b in widget.blocks) DropdownMenuItem(value: b.id, child: Text(b.name, overflow: TextOverflow.ellipsis)),
                    DropdownMenuItem(value: _new, child: Text(t.newBlock)),
                  ],
                  onChanged: (v) => setState(() => _block = v),
                ),
              ),
              if (_block == _new)
                filterBox(
                  context,
                  220,
                  TextField(
                    controller: _newName,
                    autofocus: true,
                    maxLength: 40,
                    decoration: InputDecoration(labelText: t.blockName, counterText: ''),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              filterBox(
                context,
                150,
                TextField(
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
                  decoration: InputDecoration(labelText: t.howManyFloors),
                  onChanged: (v) => setState(() {
                    _floors = (int.tryParse(v) ?? 0).clamp(0, _maxFloors);
                    _own.removeWhere((f, _) => f > _floors);
                    if ((_editing ?? 0) > _floors) _editing = null;
                  }),
                ),
              ),
              FilterChip(
                label: Text(t.hasGroundFloor),
                selected: _ground,
                onSelected: (v) => setState(() {
                  _ground = v;
                  if (!v) _own.remove(0);
                  if (!v && _editing == 0) _editing = null;
                }),
              ),
            ]),
            const SizedBox(height: 24),
            // 2 · what is on each floor
            Text(t.flatsOnEachFloor, style: theme.titleSmall),
            const SizedBox(height: 2),
            Text(t.flatsOnEachFloorHelp, style: theme.bodySmall),
            const SizedBox(height: 10),
            _typeSteppers(t, _each, t.flatsOnEachFloor),
            const SizedBox(height: 24),
            // 3 · what will be created
            _preview(t, floors, flats),
          ]);
    final messages = Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (taken.isNotEmpty && count > 0)
              Text(t.usedNumbersSkipped, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
            if (tooMany) Text(t.maxFlatsAtOnce(_maxFlats), style: const TextStyle(fontSize: 13, color: AppColors.danger)),
            if (overPlan)
              Text(t.planLimitWarning(_room!.used + count, max), style: const TextStyle(fontSize: 13, color: AppColors.danger)),
            if (_error != null) ErrorBanner(errorText(context, _error!), traceId: _error!.traceId),
          ]);
    final single = TextButton(onPressed: _busy ? null : () => Navigator.pop(context, 'single'), child: Text(t.addOneFlat));
    final create = FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
            onPressed: ok ? () => _save(flats) : null,
            child: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(t.createFlats(count)),
          );
    if (isPhone(context)) {
      return AppDialog(title: title, content: content, actions: [
        Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [messages, const SizedBox(height: 8), create, single]),
      ]);
    }
    return AlertDialog(
      insetPadding: EdgeInsets.symmetric(horizontal: wide ? 40 : 12, vertical: 24),
      title: Text(title),
      content: SizedBox(width: wide ? 760 : 520, child: SingleChildScrollView(child: content)),
      actionsAlignment: MainAxisAlignment.spaceBetween,
      actionsOverflowButtonSpacing: 8,
      actions: [
        ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420), child: messages),
        Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.end, children: [
          single,
          TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: Text(t.cancel)),
          create,
        ]),
      ],
    );
  }

  /// The building as it will be: top floor first, each flat's number; ✎ gives one floor its own layout.
  Widget _preview(AppLocalizations t, List<int> floors, List<NewFlat> flats) {
    final theme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(AppShape.md),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(t.previewFlats(flats.length), style: theme.titleSmall),
        const SizedBox(height: 8),
        if (floors.isEmpty || flats.isEmpty && _own.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(t.addFlatsEmpty, style: theme.bodySmall),
          )
        else
          for (final f in floors) _floorLine(t, f, flats.where((x) => x.floor == f).toList()),
      ]),
    );
  }

  Widget _floorLine(AppLocalizations t, int floor, List<NewFlat> flats) {
    final own = _own.containsKey(floor);
    final editing = _editing == floor;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Divider(height: 1, color: AppColors.divider),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          SizedBox(
            width: 72,
            child: Text(floorLabel(t, floor),
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.textSecondary)),
          ),
          Expanded(
            child: flats.isEmpty
                ? const Text('—', style: TextStyle(color: AppColors.textMuted))
                : Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final f in flats)
                      Tooltip(
                        message: typeLabel(t, f.type),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(color: AppColors.primarySoft, borderRadius: BorderRadius.circular(AppShape.sm)),
                          child: Text(f.number, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.primary)),
                        ),
                      ),
                  ]),
          ),
          if (own) Padding(padding: const EdgeInsets.only(left: 8), child: Text(t.ownLayout, style: const TextStyle(fontSize: 12, color: AppColors.warning))),
          IconButton(
            key: ValueKey('edit$floor'),
            tooltip: t.editFloor(floorLabel(t, floor)),
            icon: Icon(editing ? Icons.expand_less : Icons.edit_outlined, size: 18),
            onPressed: () => setState(() {
              _editing = editing ? null : floor;
              if (!editing) _own[floor] ??= [..._each];
            }),
          ),
        ]),
      ),
      if (editing)
        Padding(
          padding: EdgeInsets.only(left: isPhone(context) ? 0 : 72, bottom: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _typeSteppers(t, _own[floor]!, floorLabel(t, floor)),
            TextButton.icon(
              onPressed: () => setState(() {
                _own.remove(floor);
                _editing = null;
              }),
              icon: const Icon(Icons.restart_alt, size: 18),
              label: Text(t.sameAsOtherFloors),
            ),
          ]),
        ),
    ]);
  }

  /// One stepper per flat type, e.g. "1BHK  − 2 +". [scope] names the floor(s) for screen readers.
  Widget _typeSteppers(AppLocalizations t, List<int> row, String scope) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (var i = 0; i < bulkTypes.length; i++)
          Container(
            width: isPhone(context) ? 130 : 100,
            padding: const EdgeInsets.only(top: 6),
            decoration: BoxDecoration(
              color: row[i] > 0 ? AppColors.primarySoft : null,
              border: Border.all(color: row[i] > 0 ? AppColors.primary : AppColors.border),
              borderRadius: BorderRadius.circular(AppShape.md),
            ),
            child: Column(children: [
              Text(typeLabel(t, bulkTypes[i]), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              _stepper(t, row, i, scope),
            ]),
          ),
      ]);

  Widget _stepper(AppLocalizations t, List<int> row, int i, String scope) {
    final type = typeLabel(t, bulkTypes[i]);
    void add(int d) => setState(() => row[i] += d);
    Widget button(IconData icon, String tip, VoidCallback? onPressed) => IconButton(
          tooltip: tip,
          icon: Icon(icon, size: 18),
          constraints: isPhone(context)
              ? const BoxConstraints.tightFor(width: 48, height: 48)
              : const BoxConstraints.tightFor(width: 36, height: 40),
          padding: EdgeInsets.zero,
          style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
          onPressed: onPressed,
        );
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      button(Icons.remove, t.fewerOf(type, scope), row[i] == 0 ? null : () => add(-1)),
      SizedBox(
        width: 24,
        child: Text('${row[i]}',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w600, color: row[i] == 0 ? AppColors.textMuted : AppColors.primary)),
      ),
      button(Icons.add, t.moreOf(type, scope), row.reduce((a, b) => a + b) >= 50 ? null : () => add(1)),
    ]);
  }
}
