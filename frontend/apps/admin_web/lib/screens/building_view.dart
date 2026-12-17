import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';

import '../data/properties.dart';
import '../l10n/app_localizations.dart';

String floorLabel(AppLocalizations t, int? floor) => switch (floor) {
      null => t.otherFloor,
      0 => t.groundFloor,
      < 0 => t.basementN(-floor),
      _ => t.floorN(floor),
    };

String typeLabel(AppLocalizations t, String type) => type == 'SHOP' ? t.shop : type;

/// One block drawn like the real building (P1-PROP-06): top floor first, one row per floor.
/// Flats that fail [matches] fade, so the building keeps its shape.
/// The optional callbacks add ⋮ menus: on the header (rename / delete the block, or delete all flats of the no-block
/// group) and on each flat (edit / delete).
class BuildingView extends StatelessWidget {
  const BuildingView({
    super.key,
    required this.title,
    required this.flats,
    required this.matches,
    required this.onOpen,
    this.onRenameBlock,
    this.onDeleteBlock,
    this.onDeleteAll,
    this.onEditFlat,
    this.onDeleteFlat,
  });

  final String title;
  final List<FlatRow> flats;
  final bool Function(FlatRow) matches;
  final ValueChanged<FlatRow> onOpen;
  final VoidCallback? onRenameBlock, onDeleteBlock, onDeleteAll;
  final ValueChanged<FlatRow>? onEditFlat, onDeleteFlat;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final theme = Theme.of(context).textTheme;
    final floors = <int?, List<FlatRow>>{};
    for (final f in flats) {
      (floors[f.floor] ??= []).add(f);
    }
    // flats without a floor go last
    final order = floors.keys.toList()..sort((a, b) => a == null ? 1 : b == null ? -1 : b.compareTo(a));
    final narrow = MediaQuery.sizeOf(context).width < 600;
    final phone = isPhone(context);
    const floorStyle = TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.textSecondary);
    int count(String status) => flats.where((f) => f.status == status).length;

    return AppCard(
      padding: EdgeInsets.all(narrow ? 14 : 22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, children: [
              Text(title, style: theme.titleMedium),
              Text(t.blockSummary(flats.length, count('OCCUPIED'), count('VACANT')), style: theme.bodySmall),
            ]),
          ),
          if (onRenameBlock != null || onDeleteBlock != null || onDeleteAll != null)
            PopupMenuButton<VoidCallback>(
              tooltip: t.blockOptions,
              icon: const Icon(Icons.more_vert, size: 20),
              onSelected: (run) => run(),
              itemBuilder: (_) => [
                if (onRenameBlock != null) _item(Icons.edit_outlined, t.renameBlock, onRenameBlock!),
                if (onDeleteBlock != null) _item(Icons.delete_outline, t.deleteBlock, onDeleteBlock!, danger: true),
                if (onDeleteAll != null) _item(Icons.delete_outline, t.deleteAllFlats, onDeleteAll!, danger: true),
              ],
            ),
        ]),
        const SizedBox(height: 8),
        for (final floor in order) ...[
          const Divider(height: 1, color: AppColors.divider),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: phone
                // the floor above its flats, which share the whole width
                ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text(floorLabel(t, floor), style: floorStyle),
                    const SizedBox(height: 6),
                    LayoutBuilder(builder: (context, c) {
                      final n = (c.maxWidth / 140).floor().clamp(2, 6);
                      return Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final f in floors[floor]!..sort(_byNumber)) _tile(t, f, width: (c.maxWidth - 8 * (n - 1)) / n, menu: false),
                      ]);
                    }),
                  ])
                : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                width: narrow ? 62 : 92,
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(floorLabel(t, floor), style: floorStyle),
                ),
              ),
              Expanded(
                child: Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final f in floors[floor]!..sort(_byNumber)) _tile(t, f),
                ]),
              ),
            ]),
          ),
        ],
      ]),
    );
  }

  PopupMenuItem<VoidCallback> _item(IconData icon, String label, VoidCallback run, {bool danger = false, bool enabled = true}) {
    final color = !enabled ? AppColors.textMuted : danger ? AppColors.danger : null;
    return PopupMenuItem(
      value: run,
      enabled: enabled,
      child: Row(children: [Icon(icon, size: 18, color: color), const SizedBox(width: 10), Flexible(child: Text(label, style: TextStyle(color: color)))]),
    );
  }

  Widget _flatMenu(AppLocalizations t, FlatRow f) {
    final occupied = f.status == 'OCCUPIED';
    return SizedBox(
      width: 24,
      height: 24,
      child: PopupMenuButton<VoidCallback>(
        key: ValueKey('flatMenu${f.id}'),
        tooltip: t.flatOptions,
        padding: EdgeInsets.zero,
        iconSize: 18,
        icon: const Icon(Icons.more_vert, color: AppColors.textSecondary),
        onSelected: (run) => run(),
        itemBuilder: (_) => [
          if (onEditFlat != null) _item(Icons.edit_outlined, t.edit, () => onEditFlat!(f)),
          // an occupied flat says why it cannot go (the API refuses it too)
          if (onDeleteFlat != null)
            _item(Icons.delete_outline, occupied ? t.endLeaseFirst : t.delete, () => onDeleteFlat!(f), danger: true, enabled: !occupied),
        ],
      ),
    );
  }

  // 2 before 10, 99 before 101
  static int _byNumber(FlatRow a, FlatRow b) {
    final byLength = a.number.length.compareTo(b.number.length);
    return byLength != 0 ? byLength : a.number.compareTo(b.number);
  }

  /// No [menu] on phones (too small to tap): the flat's page has Edit and Archive.
  Widget _tile(AppLocalizations t, FlatRow f, {double width = 132, bool menu = true}) {
    // colour never alone: the last line always says it
    final (Color bg, Color fg, String state) = switch (f.status) {
      _ when f.leaseMissing => (AppColors.warningSoft, AppColors.warning, t.leaseMissing),
      'VACANT' => (AppColors.neutralSoft, AppColors.neutral, t.statusVacant),
      'MAINTENANCE' => (AppColors.surface, AppColors.warning, t.statusMaintenance),
      _ when f.overdue > 0 => (AppColors.dangerSoft, AppColors.danger, t.overdueAmount(inr(f.due))),
      _ when f.due > 0 => (AppColors.warningSoft, AppColors.warning, t.dueAmount(inr(f.due))),
      _ => (AppColors.successSoft, AppColors.success, t.duePaid),
    };
    const line = TextStyle(fontSize: 12, height: 1.3);
    return Opacity(
      opacity: matches(f) ? 1 : 0.25,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppShape.sm),
          side: BorderSide(color: f.status == 'MAINTENANCE' ? AppColors.warning : Colors.transparent),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onOpen(f),
          child: Container(
            width: width,
            constraints: const BoxConstraints(minHeight: 76),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Text(f.number,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                ),
                Text(typeLabel(t, f.type), style: line.copyWith(fontSize: 11, color: AppColors.textSecondary)),
                if (menu && (onEditFlat != null || onDeleteFlat != null)) _flatMenu(t, f),
              ]),
              if (f.occupant != null && (f.status == 'OCCUPIED' || f.leaseMissing))
                Text(f.occupant!, maxLines: 1, overflow: TextOverflow.ellipsis, style: line),
              Text(state, maxLines: 1, overflow: TextOverflow.ellipsis, style: line.copyWith(color: fg, fontWeight: FontWeight.w500)),
            ]),
          ),
        ),
      ),
    );
  }
}
