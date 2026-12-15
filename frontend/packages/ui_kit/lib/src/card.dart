import 'package:flutter/material.dart';

import 'phone.dart';
import 'theme.dart';

/// `.card` — white, 1 px #ECEBEF border, radius 22, padding 22. [dark] = navy card, [hero] = primary card.
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.padding, this.dark = false, this.hero = false, this.color});

  final Widget child;
  final EdgeInsetsGeometry? padding; // null: 22, on phones 16
  final bool dark;
  final bool hero;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final bg = color ?? (dark ? AppColors.navy : hero ? AppColors.primary : AppColors.surface);
    return Container(
      padding: padding ?? EdgeInsets.all(isPhone(context) ? 16 : 22),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppShape.card),
        border: dark || hero || color != null ? null : Border.all(color: AppColors.border),
        boxShadow: hero ? AppShape.raisedShadow : null,
      ),
      // list rows and checkboxes in a card paint their ripple on the nearest Material; the text style stays the same
      child: Material(
        type: MaterialType.transparency,
        textStyle: DefaultTextStyle.of(context).style.copyWith(color: dark || hero ? Colors.white : null),
        child: child,
      ),
    );
  }
}

/// Card title row: `.h2` (18/600) on the left, optional trailing widget on the right.
class CardHeader extends StatelessWidget {
  const CardHeader(this.title, {super.key, this.trailing, this.color});

  final String title;
  final Widget? trailing;
  final Color? color;

  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(color: color))),
        ?trailing,
      ]);
}

/// Inline error banner: what happened + traceId for support.
class ErrorBanner extends StatelessWidget {
  const ErrorBanner(this.message, {super.key, this.traceId});

  final String message;
  final String? traceId;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.dangerSoft, borderRadius: BorderRadius.circular(AppShape.sm)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(message, style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w500)),
          if (traceId != null) SelectableText('# $traceId', style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}
