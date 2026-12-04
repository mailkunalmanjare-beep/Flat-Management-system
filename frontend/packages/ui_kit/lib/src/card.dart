import 'package:flutter/material.dart';

import 'theme.dart';

/// White radius-24 card with the soft blue shadow; no border (uiux.md §2).
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.padding = const EdgeInsets.all(24)});

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppShape.xl),
        boxShadow: AppShape.cardShadow,
      ),
      child: child,
    );
  }
}

/// Inline error banner: what happened + traceId for support (uiux.md Toast rule).
class ErrorBanner extends StatelessWidget {
  const ErrorBanner(this.message, {super.key, this.traceId});

  final String message;
  final String? traceId;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.dangerSoft,
        borderRadius: BorderRadius.circular(AppShape.sm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(message, style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w500)),
          if (traceId != null)
            SelectableText('# $traceId', style: Theme.of(context).textTheme.bodySmall),
        ],
      ),
    );
  }
}
