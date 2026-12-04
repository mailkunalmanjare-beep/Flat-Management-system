import 'package:flutter/material.dart';

import 'theme.dart';
import 'widgets.dart';

/// uiux.md KpiCard: icon tile, caption, big number. Hero = blue gradient (one per row). [danger] colours the value.
class KpiCard extends StatelessWidget {
  const KpiCard({super.key, required this.icon, required this.label, required this.value, this.caption, this.hero = false, this.danger = false, this.onTap});

  final IconData icon;
  final String label;
  final String value;
  final String? caption;
  final bool hero;
  final bool danger;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final fg = hero ? Colors.white : (danger ? AppColors.danger : AppColors.text);
    final muted = hero ? Colors.white70 : AppColors.textMuted;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppShape.xl),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: hero ? null : AppColors.surface,
            gradient: hero ? AppColors.primaryGradient : null,
            borderRadius: BorderRadius.circular(AppShape.xl),
            boxShadow: hero ? AppShape.raisedShadow : AppShape.cardShadow,
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            IconTile(icon, selected: hero),
            const SizedBox(height: 16),
            Text(label, style: text.bodySmall?.copyWith(color: muted)),
            const SizedBox(height: 4),
            Text(value,
                style: text.headlineSmall?.copyWith(color: fg, fontWeight: FontWeight.w600, fontFeatures: const [FontFeature.tabularFigures()])),
            if (caption != null) Text(caption!, style: text.bodySmall?.copyWith(color: muted)),
          ]),
        ),
      ),
    );
  }
}

/// One-series bar chart (uiux.md BarChart): rounded bars in primaryMuted, the last (current) bar primary.
/// Hover/long-press shows the exact value; the title outside names the series, so there is no legend.
class MonthBars extends StatelessWidget {
  const MonthBars({super.key, required this.labels, required this.values, required this.format, this.height = 180});

  final List<String> labels;
  final List<double> values;
  final String Function(double) format;
  final double height;

  @override
  Widget build(BuildContext context) {
    final max = values.fold<double>(0, (a, b) => b > a ? b : a);
    final small = Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textMuted);
    return SizedBox(
      height: height,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (var i = 0; i < values.length; i++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Tooltip(
                message: '${labels[i]}: ${format(values[i])}',
                child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                  if (i == values.length - 1) Text(format(values[i]), style: small?.copyWith(color: AppColors.text)),
                  const SizedBox(height: 4),
                  Container(
                    height: max == 0 ? 2 : (height - 48) * values[i] / max + 2,
                    decoration: BoxDecoration(
                      color: i == values.length - 1 ? AppColors.primary : AppColors.primaryMuted,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(labels[i], style: small),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}

/// Table inside a white card (uiux.md DataTablePage). Horizontal scroll on narrow screens.
class TableCard extends StatelessWidget {
  const TableCard({super.key, required this.columns, required this.rows, this.numeric = const {}, this.onTap});

  final List<String> columns;
  final List<List<Widget>> rows;
  final Set<int> numeric;
  final void Function(int index)? onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppShape.xl), boxShadow: AppShape.cardShadow),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, c) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: c.maxWidth),
            child: DataTable(
              headingRowColor: const WidgetStatePropertyAll(AppColors.surfaceAlt),
              dataRowMinHeight: 56,
              dataRowMaxHeight: 64,
              showCheckboxColumn: false,
              columns: [for (var i = 0; i < columns.length; i++) DataColumn(label: Text(columns[i]), numeric: numeric.contains(i))],
              rows: [
                for (var r = 0; r < rows.length; r++)
                  DataRow(onSelectChanged: onTap == null ? null : (_) => onTap!(r), cells: [for (final w in rows[r]) DataCell(w)]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
