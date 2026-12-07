import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ui_kit/ui_kit.dart';

import '../data/properties.dart';
import '../l10n/app_localizations.dart';
import 'building_view.dart';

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
  int _total = 0, _floors = 0;
  bool _ground = false, _busy = false;
  final _counts = <int, List<int>>{};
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

  List<int> _row(int floor) => _counts[floor] ??= List.filled(bulkTypes.length, 0);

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
    final wide = MediaQuery.sizeOf(context).width >= 1000;
    final floors = _shownFloors;
    final flats = planFlats({for (final f in floors) f: _row(f)}, _taken);
    final placed = flats.length;
    final max = _room?.max;
    final overPlan = max != null && _room!.used + placed > max;
    final matches = placed > 0 && placed == _total && placed <= _maxFlats;
    final ok = matches && !overPlan && !_busy && (_block != _new || _newName.text.trim().isNotEmpty);

    Widget number(String label, int limit, ValueChanged<int> set) => SizedBox(
          width: 180,
          child: TextField(
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
            decoration: InputDecoration(labelText: label, helperText: t.maxFlatsAtOnce(limit)),
            onChanged: (v) => setState(() => set((int.tryParse(v) ?? 0).clamp(0, limit))),
          ),
        );

    return AlertDialog(
      insetPadding: EdgeInsets.symmetric(horizontal: wide ? 40 : 12, vertical: 24),
      title: Text('${t.addFlats} · ${widget.propertyName}'),
      content: SizedBox(
        width: wide ? 940 : 520,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SizedBox(height: 8),
            Wrap(spacing: 16, runSpacing: 16, crossAxisAlignment: WrapCrossAlignment.start, children: [
              SizedBox(
                width: 220,
                child: DropdownButtonFormField<String?>(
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
                SizedBox(
                  width: 220,
                  child: TextField(
                    controller: _newName,
                    autofocus: true,
                    maxLength: 40,
                    decoration: InputDecoration(labelText: t.blockName, counterText: ''),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              number(t.howManyFlats, _maxFlats, (v) => _total = v),
              number(t.howManyFloors, _maxFloors, (v) => _floors = v),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: FilterChip(label: Text(t.hasGroundFloor), selected: _ground, onSelected: (v) => setState(() => _ground = v)),
              ),
            ]),
            const SizedBox(height: 16),
            Text(floors.isEmpty || _total == 0 ? t.addFlatsStart : t.flatsPerFloorHelp, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            if (wide && floors.isNotEmpty)
              Row(children: [
                const SizedBox(width: 84),
                for (final type in bulkTypes)
                  SizedBox(width: 100, child: Text(typeLabel(t, type), textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
              ]),
            for (final f in floors) _floorRow(t, f, flats.where((x) => x.floor == f).toList(), wide),
          ]),
        ),
      ),
      actionsAlignment: MainAxisAlignment.spaceBetween,
      actionsOverflowButtonSpacing: 8,
      actions: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (_total > 0)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(matches ? Icons.check_circle : Icons.info_outline, size: 18, color: matches ? AppColors.success : AppColors.warning),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    placed == _total
                        ? t.flatsPlaced(placed, _total)
                        : placed < _total
                            ? t.flatsToPlace(placed, _total, _total - placed)
                            : t.flatsTooMany(placed, _total, placed - _total),
                    style: TextStyle(fontSize: 13, color: matches ? AppColors.success : AppColors.warning),
                  ),
                ),
              ]),
            if (overPlan)
              Text(t.planLimitWarning(_room!.used + placed, max), style: const TextStyle(fontSize: 13, color: AppColors.danger)),
            if (_error != null) ErrorBanner(_error!.message, traceId: _error!.traceId),
          ]),
        ),
        Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.end, children: [
          TextButton(onPressed: _busy ? null : () => Navigator.pop(context, 'single'), child: Text(t.addOneFlat)),
          TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: Text(t.cancel)),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
            onPressed: ok ? () => _save(flats) : null,
            child: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(t.createFlats(placed)),
          ),
        ]),
      ],
    );
  }

  Widget _floorRow(AppLocalizations t, int floor, List<NewFlat> flats, bool wide) {
    final label = Text(floorLabel(t, floor), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500));
    final preview = Text(
      flats.isEmpty ? '—' : flats.length == 1 ? flats.first.number : '${flats.first.number}–${flats.last.number}',
      style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
    );
    final copy = floor < _floors
        ? IconButton(
            key: ValueKey('copy$floor'),
            tooltip: t.copyToFloorsAbove,
            icon: const Icon(Icons.keyboard_double_arrow_up, size: 20),
            onPressed: flats.isEmpty
                ? null
                : () => setState(() {
                      for (var f = floor + 1; f <= _floors; f++) {
                        _counts[f] = [..._row(floor)];
                      }
                    }),
          )
        : const SizedBox(width: 40);
    if (wide) {
      return Row(children: [
        SizedBox(width: 84, child: label),
        for (var i = 0; i < bulkTypes.length; i++) SizedBox(width: 100, child: _stepper(t, floor, i)),
        const SizedBox(width: 12),
        Expanded(child: preview),
        copy,
      ]);
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(AppShape.md)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [label, const SizedBox(width: 12), Expanded(child: preview), copy]),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (var i = 0; i < bulkTypes.length; i++)
            SizedBox(
              width: 100,
              child: Column(children: [
                Text(typeLabel(t, bulkTypes[i]), style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                _stepper(t, floor, i),
              ]),
            ),
        ]),
      ]),
    );
  }

  Widget _stepper(AppLocalizations t, int floor, int i) {
    final row = _row(floor);
    final type = typeLabel(t, bulkTypes[i]), name = floorLabel(t, floor);
    void add(int d) => setState(() => row[i] += d);
    Widget button(IconData icon, String tip, VoidCallback? onPressed) => IconButton(
          tooltip: tip,
          icon: Icon(icon, size: 18),
          constraints: const BoxConstraints.tightFor(width: 36, height: 40),
          padding: EdgeInsets.zero,
          style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
          onPressed: onPressed,
        );
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      button(Icons.remove, t.fewerOf(type, name), row[i] == 0 ? null : () => add(-1)),
      SizedBox(
        width: 24,
        child: Text('${row[i]}',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w600, color: row[i] == 0 ? AppColors.textMuted : AppColors.primary)),
      ),
      button(Icons.add, t.moreOf(type, name), row.reduce((a, b) => a + b) >= 50 ? null : () => add(1)),
    ]);
  }
}
