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
class BuildingView extends StatelessWidget {
  const BuildingView({super.key, required this.title, required this.flats, required this.matches, required this.onOpen});

  final String title;
  final List<FlatRow> flats;
  final bool Function(FlatRow) matches;
  final ValueChanged<FlatRow> onOpen;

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
    int count(String status) => flats.where((f) => f.status == status).length;

    return AppCard(
      padding: EdgeInsets.all(narrow ? 14 : 22),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, children: [
          Text(title, style: theme.titleMedium),
          Text(t.blockSummary(flats.length, count('OCCUPIED'), count('VACANT')), style: theme.bodySmall),
        ]),
        const SizedBox(height: 8),
        for (final floor in order) ...[
          const Divider(height: 1, color: AppColors.divider),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                width: narrow ? 62 : 92,
                child: Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(floorLabel(t, floor),
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.textSecondary)),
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

  // 2 before 10, 99 before 101
  static int _byNumber(FlatRow a, FlatRow b) {
    final byLength = a.number.length.compareTo(b.number.length);
    return byLength != 0 ? byLength : a.number.compareTo(b.number);
  }

  Widget _tile(AppLocalizations t, FlatRow f) {
    // colour never alone: the last line always says it
    final (Color bg, Color fg, String state) = switch (f.status) {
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
            width: 132,
            constraints: const BoxConstraints(minHeight: 76),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: Text(f.number,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                ),
                Text(typeLabel(t, f.type), style: line.copyWith(fontSize: 11, color: AppColors.textSecondary)),
              ]),
              if (f.occupant != null && f.status == 'OCCUPIED')
                Text(f.occupant!, maxLines: 1, overflow: TextOverflow.ellipsis, style: line),
              Text(state, maxLines: 1, overflow: TextOverflow.ellipsis, style: line.copyWith(color: fg, fontWeight: FontWeight.w500)),
            ]),
          ),
        ),
      ),
    );
  }
}
