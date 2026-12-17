import 'package:flutter/material.dart';

import 'app_shell.dart';
import 'line_icon.dart';
import 'theme.dart';

/// MOB-03: the phone layout is for narrow windows and for a phone held sideways.
bool isPhone(BuildContext context) {
  final s = MediaQuery.sizeOf(context);
  return s.width < 700 || s.height < 500;
}

/// Body padding inside a page: [panelPadding], 16 px at the sides on phones.
EdgeInsets panelPaddingOf(BuildContext context) => isPhone(context) ? const EdgeInsets.fromLTRB(16, 8, 16, 24) : panelPadding;

/// What [AppShell] shows on phones instead of the menu and top bar: bottom tabs, a back arrow and buttons in the title bar.
class PhoneNav {
  const PhoneNav({required this.tabs, required this.selected, this.onBack, this.actions = const []});

  final List<NavItem> tabs;
  final int selected;
  final VoidCallback? onBack;
  final List<Widget> actions;
}

/// Title bar (back · title · buttons), the page's subtitle and actions, its content, and the bottom tabs.
class PhoneFrame extends StatelessWidget {
  const PhoneFrame({
    super.key,
    required this.nav,
    required this.onNavigate,
    required this.title,
    this.subtitle,
    this.actions = const [],
    required this.child,
  });

  final PhoneNav nav;
  final ValueChanged<String> onNavigate;
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.surface,
    appBar: AppBar(
      automaticallyImplyLeading: false,
      toolbarHeight: 60,
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      shape: const Border(bottom: BorderSide(color: AppColors.divider)),
      leading: nav.onBack == null
          ? null
          : IconButton(
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              icon: const Icon(Icons.arrow_back),
              onPressed: nav.onBack,
            ),
      titleSpacing: nav.onBack == null ? 16 : 0,
      title: Text(
        title,
        maxLines: 2,
        style: const TextStyle(fontFamily: 'Poppins', fontSize: 19, height: 1.15, fontWeight: FontWeight.w600, color: AppColors.text),
      ),
      actions: [...nav.actions, const SizedBox(width: 4)],
    ),
    body: SafeArea(
      top: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (subtitle != null || actions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              child: Wrap(
                spacing: 10,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (subtitle != null) Text(subtitle!, style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
                  for (final a in actions) if (a is! SizedBox || a.child != null) a, // no spacers: the Wrap has its own
                ],
              ),
            ),
          Expanded(child: child),
        ],
      ),
    ),
    bottomNavigationBar: Material(
      color: AppColors.surface,
      child: DecoratedBox(
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.divider))),
        child: SafeArea(
          top: false,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [for (final (i, t) in nav.tabs.indexed) Expanded(child: _tab(t, i == nav.selected))],
          ),
        ),
      ),
    ),
  );

  Widget _tab(NavItem t, bool on) => Semantics(
    selected: on,
    button: true,
    child: InkWell(
      onTap: () => onNavigate(t.path),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Badge(
              isLabelVisible: t.badge != null,
              label: Text(t.badge ?? ''),
              backgroundColor: AppColors.primary,
              child: LineIcon(t.icon, size: 24, color: on ? AppColors.primary : AppColors.textSecondary),
            ),
            const SizedBox(height: 4),
            // a long word at a large text size shrinks to fit its tab instead of being cut off
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                t.label,
                style: TextStyle(
                  fontSize: 12,
                  color: on ? AppColors.primary : AppColors.textSecondary,
                  fontWeight: on ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// [AlertDialog] on large screens; a full page on phones, with the buttons always visible above the keyboard.
/// For forms and details. A short question stays an [AlertDialog].
/// Open it with `useSafeArea: false`, or grey strips stay above and below it on a phone.
class AppDialog extends StatelessWidget {
  const AppDialog({super.key, this.icon, required this.title, required this.content, required this.actions, this.width = 420});

  final Widget? icon;
  final String title;
  final Widget content;
  final List<Widget> actions;
  final double width;

  @override
  Widget build(BuildContext context) {
    if (!isPhone(context)) {
      return AlertDialog(
        icon: icon,
        title: Text(title),
        content: SizedBox(width: width, child: SingleChildScrollView(child: content)),
        actions: actions,
      );
    }
    return Dialog.fullscreen(
      backgroundColor: AppColors.surface,
      child: Scaffold(
        backgroundColor: AppColors.surface,
        appBar: AppBar(
          toolbarHeight: 60,
          backgroundColor: AppColors.surface,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
          shape: const Border(bottom: BorderSide(color: AppColors.divider)),
          leading: const CloseButton(),
          titleSpacing: 0,
          title: Text(
            title,
            maxLines: 2,
            style: const TextStyle(fontFamily: 'Poppins', fontSize: 19, height: 1.15, fontWeight: FontWeight.w600, color: AppColors.text),
          ),
        ),
        body: SafeArea(
          top: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [if (icon != null) ...[Center(child: icon), const SizedBox(height: 16)], content],
                  ),
                ),
              ),
              if (actions.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: actions.length > 2
                      ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 8, children: actions.reversed.toList())
                      // the main button is the wider one
                      : Row(spacing: 10, children: [for (final a in actions) Expanded(flex: a is FilledButton ? 5 : 3, child: a)]),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Label and value side by side; on phones the label is above the value.
Widget detailRow(BuildContext context, String label, Widget value, {double labelWidth = 150, double? labelSize, double gap = 4}) {
  final k = Text(label, style: TextStyle(color: AppColors.textMuted, fontSize: isPhone(context) ? 13 : labelSize));
  return Padding(
    padding: EdgeInsets.symmetric(vertical: gap),
    child: isPhone(context)
        ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [k, value])
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [SizedBox(width: labelWidth, child: k), Expanded(child: value)],
          ),
  );
}
