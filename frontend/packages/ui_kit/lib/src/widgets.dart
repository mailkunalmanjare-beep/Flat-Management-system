import 'package:flutter/material.dart';

import 'card.dart';
import 'theme.dart';

enum ChipTone { success, warning, danger, neutral, primary }

/// Pill with soft background, strong text and a dot; the label is always shown (uiux.md §4).
class StatusChip extends StatelessWidget {
  const StatusChip(this.label, this.tone, {super.key});

  final String label;
  final ChipTone tone;

  static (Color, Color) colors(ChipTone tone) => switch (tone) {
        ChipTone.success => (AppColors.success, AppColors.successSoft),
        ChipTone.warning => (AppColors.warning, AppColors.warningSoft),
        ChipTone.danger => (AppColors.danger, AppColors.dangerSoft),
        ChipTone.neutral => (AppColors.neutral, AppColors.neutralSoft),
        ChipTone.primary => (AppColors.primary, AppColors.primarySoft),
      };

  @override
  Widget build(BuildContext context) {
    final (fg, bg) = colors(tone);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 6, height: 6, decoration: BoxDecoration(color: fg, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w500)),
      ]),
    );
  }
}

/// Pale-blue rounded square holding a line icon (uiux.md §2 "Icon tile").
class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key, this.selected = false});

  final IconData icon;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: selected ? Colors.white.withValues(alpha: 0.2) : AppColors.primarySoft,
        borderRadius: BorderRadius.circular(AppShape.md),
      ),
      child: Icon(icon, size: 22, color: selected ? Colors.white : AppColors.primary),
    );
  }
}

/// Card with icon tile, title, caption and optional trailing widget; tap to open (uiux.md TileCard).
class TileCard extends StatelessWidget {
  const TileCard({
    super.key,
    required this.icon,
    required this.title,
    this.caption,
    this.trailing,
    this.footer,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? caption;
  final Widget? trailing;
  final Widget? footer;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppShape.lg),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppShape.lg),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(AppShape.lg), boxShadow: AppShape.cardShadow),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [IconTile(icon), const Spacer(), ?trailing]),
              const SizedBox(height: 16),
              Text(title, style: theme.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
              if (caption != null) Text(caption!, style: theme.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
              if (footer != null) ...[const SizedBox(height: 12), footer!],
            ],
          ),
        ),
      ),
    );
  }
}

/// Icon tile + one line + primary action, centred (uiux.md EmptyState).
class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.message, this.actionLabel, this.onAction});

  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(48),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          IconTile(icon),
          const SizedBox(height: 16),
          Text(message, textAlign: TextAlign.center),
          if (actionLabel != null) ...[
            const SizedBox(height: 16),
            FilledButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ]),
      ),
    );
  }
}

/// Spinner while the session loads; if the API could not be reached, the message and Retry
/// (instead of sending a signed-in user to a set-up page). [error] is read on every change of [listenable].
class LoadingScreen extends StatelessWidget {
  const LoadingScreen({super.key, required this.listenable, required this.error, required this.onRetry, required this.onSignOut});

  final Listenable listenable;
  final String? Function() error;
  final VoidCallback onRetry;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: ListenableBuilder(
          listenable: listenable,
          builder: (context, _) {
            final message = error();
            return Center(
              child: message == null
                  ? const CircularProgressIndicator()
                  : ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        ErrorBanner(message),
                        const SizedBox(height: 12),
                        FilledButton(onPressed: onRetry, child: const Text('Retry')),
                        TextButton(onPressed: onSignOut, child: const Text('Sign out')),
                      ]),
                    ),
            );
          },
        ),
      );
}
