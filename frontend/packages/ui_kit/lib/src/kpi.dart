import 'package:flutter/material.dart';

import 'theme.dart';
import 'widgets.dart';

/// KPI tile. [large] = dashboard style (title 15/500, value 36, ↗ button when [onTap]);
/// otherwise the compact list-page style (label 13, value 28, note 12). [hero] = the one blue tile in a row.
/// [tag] is the small pill before the caption ("5 flats"); its tone follows [tagTone].
class KpiCard extends StatelessWidget {
  const KpiCard({
    super.key,
    this.icon,
    required this.label,
    required this.value,
    this.caption,
    this.tag,
    this.tagTone = ChipTone.primary,
    this.suffix,
    this.hero = false,
    this.danger = false,
    this.positive = false,
    this.large = false,
    this.onTap,
  });

  final IconData? icon; // kept for callers; the design shows no icon on KPIs
  final String label;
  final String value;
  final String? caption;
  final String? tag;
  final ChipTone tagTone;
  final String? suffix; // "/ 40" after the value
  final bool hero;
  final bool danger;

  /// Green value (money received, e.g. "Paid this year").
  final bool positive;
  final bool large;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fg = hero ? Colors.white : AppColors.text;
    final valueColor = hero ? Colors.white : (danger ? AppColors.danger : (positive ? AppColors.success : AppColors.text));
    final (tagFg, tagBg) = hero ? (Colors.white, Colors.white.withValues(alpha: 0.18)) : StatusChip.colors(tagTone);
    final num = TextStyle(
      fontSize: large ? 36 : 28,
      fontWeight: FontWeight.w600,
      letterSpacing: large ? -0.8 : 0,
      color: valueColor,
      fontFeatures: const [FontFeature.tabularFigures()],
      height: 1.2,
    );
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(large ? AppShape.card : AppShape.lg),
        onTap: onTap,
        child: Ink(
          padding: large
              ? const EdgeInsets.symmetric(horizontal: 22, vertical: 20)
              : const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          decoration: BoxDecoration(
            color: hero ? AppColors.primary : AppColors.surface,
            borderRadius: BorderRadius.circular(large ? AppShape.card : AppShape.lg),
            border: Border.all(color: hero ? AppColors.primary : AppColors.border),
            boxShadow: hero ? AppShape.raisedShadow : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: large
                          ? TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: fg)
                          : TextStyle(fontSize: 13, color: fg.withValues(alpha: 0.85)),
                    ),
                  ),
                  if (large && onTap != null) GoButton(onTap: onTap!, light: hero, label: label),
                ],
              ),
              SizedBox(height: large ? 10 : 6),
              Text.rich(
                TextSpan(
                  text: value,
                  style: num,
                  children: [
                    if (suffix != null)
                      TextSpan(
                        text: ' $suffix',
                        style: TextStyle(
                          fontSize: large ? 20 : 16,
                          fontWeight: FontWeight.w500,
                          color: hero ? Colors.white70 : AppColors.textMuted,
                        ),
                      ),
                  ],
                ),
              ),
              if (caption != null || tag != null) ...[
                SizedBox(height: large ? 10 : 2),
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  children: [
                    if (tag != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(color: tagBg, borderRadius: BorderRadius.circular(6)),
                        child: Text(tag!, style: TextStyle(fontSize: 12, color: tagFg)),
                      ),
                    if (caption != null)
                      Text(
                        caption!,
                        style: TextStyle(
                          fontSize: 12,
                          color: hero ? AppColors.primaryTint : (large ? AppColors.textMuted : fg.withValues(alpha: 0.8)),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 30 px round ↗ button used on KPI tiles and cards ("Open …").
class GoButton extends StatelessWidget {
  const GoButton({super.key, required this.onTap, this.light = false, required this.label});

  final VoidCallback onTap;
  final bool light;
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.surface,
          border: light ? null : Border.all(color: AppColors.hatch),
        ),
        child: Icon(Icons.north_east, size: 14, color: light ? AppColors.primary : AppColors.text),
      ),
    ),
  );
}

/// Month bar chart: pill-shaped bars, past months #A6D2FF, the previous #6DB3FF, the current one primary with
/// a navy value bubble. Hover shows the exact value; the card title names the series.
class MonthBars extends StatelessWidget {
  const MonthBars({super.key, required this.labels, required this.values, required this.format, this.height = 200, this.bubble});

  final List<String> labels;
  final List<double> values;
  final String Function(double) format;
  final double height;
  final String Function(double)? bubble; // short value for the bubble, e.g. ₹2.76L

  @override
  Widget build(BuildContext context) {
    final max = values.fold<double>(0, (a, b) => b > a ? b : a);
    final last = values.length - 1;
    return Semantics(
      label: [for (var i = 0; i < values.length; i++) '${labels[i]} ${format(values[i])}'].join(', '),
      child: SizedBox(
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < values.length; i++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: Tooltip(
                    message: '${labels[i]}: ${format(values[i])}',
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (i == last)
                          Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(8)),
                            child: Text(
                              (bubble ?? format)(values[i]),
                              maxLines: 1,
                              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white),
                            ),
                          ),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 54),
                          child: Container(
                            height: max == 0 ? 8 : 8 + (height - 78) * values[i] / max,
                            decoration: BoxDecoration(
                              color: i == last ? AppColors.primary : (i == last - 1 ? AppColors.primaryMid : AppColors.primaryMuted),
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          labels[i],
                          style: TextStyle(
                            fontSize: 12,
                            color: i == last ? AppColors.text : AppColors.textMuted,
                            fontWeight: i == last ? FontWeight.w600 : FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// `.tbl` — grey header row with pill ends (12/500 #5E6270), 14 px cells, #F0EFF3 row lines, no card around it.
/// Horizontal scroll below [minWidth]. Tapping a row calls [onTap]. [flex] sets column widths (default 1 each).
class TableCard extends StatelessWidget {
  const TableCard({
    super.key,
    required this.columns,
    required this.rows,
    this.numeric = const {},
    this.onTap,
    this.flex,
    this.minWidth = 720,
    this.dimmed,
  });

  final List<String> columns;
  final List<List<Widget>> rows;
  final Set<int> numeric;
  final void Function(int index)? onTap;
  final List<int>? flex;
  final double minWidth;
  final bool Function(int index)? dimmed; // cancelled rows at 60 %

  Widget _cells(List<Widget> cells, {required bool head}) => Row(
    children: [
      for (var i = 0; i < cells.length; i++)
        Expanded(
          flex: flex?[i] ?? 1,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Align(alignment: numeric.contains(i) ? Alignment.centerRight : Alignment.centerLeft, child: cells[i]),
          ),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final table = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(color: AppColors.surfaceAlt, borderRadius: BorderRadius.circular(AppShape.sm)),
          child: DefaultTextStyle.merge(
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.textSecondary),
            child: _cells([for (final c in columns) Text(c, maxLines: 1, overflow: TextOverflow.ellipsis)], head: true),
          ),
        ),
        for (var r = 0; r < rows.length; r++)
          Opacity(
            opacity: dimmed?.call(r) == true ? 0.6 : 1,
            child: InkWell(
              onTap: onTap == null ? null : () => onTap!(r),
              child: Container(
                constraints: const BoxConstraints(minHeight: 56),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: const BoxDecoration(
                  border: Border(bottom: BorderSide(color: AppColors.divider)),
                ),
                child: DefaultTextStyle.merge(
                  style: const TextStyle(fontSize: 13, color: AppColors.text),
                  child: _cells(rows[r], head: false),
                ),
              ),
            ),
          ),
      ],
    );
    return LayoutBuilder(
      builder: (context, c) => c.maxWidth >= minWidth
          ? table
          : SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(width: minWidth, child: table),
            ),
    );
  }
}

/// Pill tab group on #F6F6F8 (`role=tablist`): the selected tab is a white pill with a soft shadow.
/// [counts] are shown faded after each label.
class PillTabs extends StatelessWidget {
  const PillTabs({super.key, required this.labels, required this.selected, required this.onSelect, this.counts});

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;
  final List<Object?>? counts;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(color: AppColors.surfaceAlt, borderRadius: BorderRadius.circular(999)),
    child: Wrap(
      spacing: 6,
      runSpacing: 4,
      children: [
        for (var i = 0; i < labels.length; i++)
          Semantics(
            selected: i == selected,
            button: true,
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => onSelect(i),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: i == selected ? AppColors.surface : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                  boxShadow: i == selected ? const [BoxShadow(color: Color(0x0F000000), blurRadius: 6, offset: Offset(0, 2))] : null,
                ),
                child: Text.rich(
                  TextSpan(
                    text: labels[i],
                    style: TextStyle(
                      fontSize: 13,
                      color: i == selected ? AppColors.text : AppColors.textSecondary,
                      fontWeight: i == selected ? FontWeight.w500 : FontWeight.w400,
                    ),
                    children: [
                      if (counts != null && counts![i] != null)
                        TextSpan(
                          text: ' ${counts![i]}',
                          style: TextStyle(
                            color: (i == selected ? AppColors.text : AppColors.textSecondary).withValues(alpha: 0.6),
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// KPI cards in equal-width, equal-height columns by window width: ≥ 1400 → 4, ≥ 1024 → 3, ≥ 600 → 2, else 1.
class KpiGrid extends StatelessWidget {
  const KpiGrid({super.key, required this.children, this.gap = 16});

  final List<Widget> children;
  final double gap;

  static int columnsFor(double windowWidth) => windowWidth >= 1400
      ? 4
      : windowWidth >= 1024
      ? 3
      : windowWidth >= 600
      ? 2
      : 1;

  @override
  Widget build(BuildContext context) {
    final n = columnsFor(MediaQuery.sizeOf(context).width);
    return Column(
      children: [
        for (var i = 0; i < children.length; i += n) ...[
          if (i > 0) SizedBox(height: gap),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var j = i; j < i + n; j++) ...[
                  if (j > i) SizedBox(width: gap),
                  Expanded(child: j < children.length ? children[j] : const SizedBox.shrink()),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}
