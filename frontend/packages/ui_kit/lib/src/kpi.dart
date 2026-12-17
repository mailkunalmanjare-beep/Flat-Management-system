import 'package:flutter/material.dart';

import 'phone.dart';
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
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(large ? AppShape.card : AppShape.lg),
        boxShadow: hero ? AppShape.raisedShadow : null,
      ),
      child: Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(large ? AppShape.card : AppShape.lg),
        onTap: onTap,
        child: Ink(
          padding: isPhone(context)
              ? const EdgeInsets.all(14)
              : large
              ? const EdgeInsets.symmetric(horizontal: 22, vertical: 20)
              : const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          decoration: BoxDecoration(
            color: hero ? AppColors.primary : AppColors.surface,
            borderRadius: BorderRadius.circular(large ? AppShape.card : AppShape.lg),
            border: Border.all(color: hero ? AppColors.primary : AppColors.border),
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
              // half-width tiles on phones: a long amount shrinks instead of breaking over two lines
              _Fit(
                on: isPhone(context),
                child: Text.rich(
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
                softWrap: !isPhone(context),
              )),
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
      ),
    );
  }
}

class _Fit extends StatelessWidget {
  const _Fit({required this.on, required this.child});

  final bool on;
  final Widget child;

  @override
  Widget build(BuildContext context) => on ? FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: child) : child;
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
    final room = MediaQuery.textScalerOf(context).scale(78); // the bubble and the month names
    final narrow = isPhone(context);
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
                  padding: EdgeInsets.symmetric(horizontal: narrow ? 2 : 5),
                  child: Tooltip(
                    message: '${labels[i]}: ${format(values[i])}',
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (i == last)
                          Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: EdgeInsets.symmetric(horizontal: narrow ? 5 : 8, vertical: 3),
                            decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(8)),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                (bubble ?? format)(values[i]),
                                maxLines: 1,
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white),
                              ),
                            ),
                          ),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 54),
                          child: Container(
                            height: max == 0 ? 8 : 8 + (height - room) * values[i] / max,
                            decoration: BoxDecoration(
                              color: i == last ? AppColors.primary : (i == last - 1 ? AppColors.primaryMid : AppColors.primaryMuted),
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          labels[i],
                          maxLines: 1,
                          softWrap: false,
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
/// On phones (MOB-03) each row is a card: [phoneTitle] as its title, [phoneTrailing] (the status) beside it, the other
/// columns as label and value, and a column without a title (the buttons) at the bottom.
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
    this.phoneTitle = 0,
    this.phoneTrailing,
  });

  final List<String> columns;
  final List<List<Widget>> rows;
  final Set<int> numeric;
  final void Function(int index)? onTap;
  final List<int>? flex;
  final double minWidth;
  final bool Function(int index)? dimmed; // cancelled rows at 60 %
  final int phoneTitle;
  final int? phoneTrailing;

  /// A cell without its column alignment.
  static Widget _bare(Widget w) => w is Align ? w.child! : w;

  Widget _card(BuildContext context, int r) {
    final row = rows[r];
    Widget fact(int i) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(columns[i], style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
        const SizedBox(height: 2),
        row[i],
      ],
    );
    final facts = [for (var i = 0; i < columns.length; i++) if (i != phoneTitle && i != phoneTrailing && columns[i].isNotEmpty) i];
    // the smallest phones with large text: one value per line, so words do not break in the middle
    final pair = (MediaQuery.sizeOf(context).width - 72) / 2 >= MediaQuery.textScalerOf(context).scale(110);
    bool blank(Widget w) => w is SizedBox && w.child == null;
    final buttons = [for (var i = 0; i < columns.length; i++) if (columns[i].isEmpty && !blank(row[i])) row[i]];
    return Opacity(
      opacity: dimmed?.call(r) == true ? 0.6 : 1,
      child: Material(
        color: AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppShape.lg),
          side: const BorderSide(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap == null ? null : () => onTap!(r),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: DefaultTextStyle.merge(
              style: const TextStyle(fontSize: 14, color: AppColors.text),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: DefaultTextStyle.merge(
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                          child: row[phoneTitle],
                        ),
                      ),
                      if (phoneTrailing != null && pair) ...[
                        const SizedBox(width: 8),
                        ConstrainedBox(constraints: const BoxConstraints(maxWidth: 170), child: _bare(row[phoneTrailing!])),
                      ],
                    ],
                  ),
                  if (phoneTrailing != null && !pair) ...[const SizedBox(height: 6), Align(alignment: Alignment.centerLeft, child: _bare(row[phoneTrailing!]))],
                  for (var i = 0; i < facts.length; i += pair ? 2 : 1) ...[
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: fact(facts[i])),
                        if (pair && i + 1 < facts.length) ...[const SizedBox(width: 12), Expanded(child: fact(facts[i + 1]))],
                      ],
                    ),
                  ],
                  for (final b in buttons) ...[const SizedBox(height: 10), b],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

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
    if (MediaQuery.sizeOf(context).width < 700) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [for (var r = 0; r < rows.length; r++) _card(context, r)],
      );
    }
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
    decoration: BoxDecoration(color: AppColors.surfaceAlt, borderRadius: BorderRadius.circular(isPhone(context) ? 24 : 999)),
    child: Wrap(
      spacing: isPhone(context) ? 0 : 6,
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
                padding: EdgeInsets.symmetric(horizontal: 14, vertical: isPhone(context) ? 14 : 7),
                constraints: isPhone(context) ? const BoxConstraints(minWidth: 48, minHeight: 48) : null,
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

/// KPI cards in equal-width, equal-height columns by window width: ≥ 1400 → 4, ≥ 1024 → 3, else 2.
/// Below 600 px the blue (hero) tile and a left-over last tile take the full width.
class KpiGrid extends StatelessWidget {
  const KpiGrid({super.key, required this.children, this.gap = 16});

  final List<Widget> children;
  final double gap;

  static int columnsFor(double windowWidth) => windowWidth >= 1400
      ? 4
      : windowWidth >= 1024
      ? 3
      : 2;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final n = columnsFor(width);
    if (width < 600) {
      final first = children.isNotEmpty && children.first is KpiCard && (children.first as KpiCard).hero ? 1 : 0;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          if (first == 1) children.first,
          for (var i = first; i < children.length; i += 2)
            i + 1 == children.length
                ? children[i]
                : IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 12,
                      children: [Expanded(child: children[i]), Expanded(child: children[i + 1])],
                    ),
                  ),
        ],
      );
    }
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
