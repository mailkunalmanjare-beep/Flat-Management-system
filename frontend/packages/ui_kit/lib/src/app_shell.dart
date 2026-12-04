import 'package:flutter/material.dart';

import 'theme.dart';

class NavItem {
  const NavItem(this.icon, this.label, this.path);

  final IconData icon;
  final String label;
  final String path;
}

/// Admin website frame (uiux.md AppShell): white sidebar card with nav, page title on top.
/// ≥ 1280 px full sidebar · 1024–1279 icons only · < 1024 drawer.
class AppShell extends StatelessWidget {
  const AppShell({
    super.key,
    required this.productName,
    required this.items,
    required this.currentPath,
    required this.onNavigate,
    required this.title,
    required this.child,
    this.actions = const [],
  });

  final String productName;
  final List<NavItem> items;
  final String currentPath;
  final ValueChanged<String> onNavigate;
  final String title;
  final Widget child;
  final List<Widget> actions;

  bool _active(NavItem i) => i.path == '/' ? currentPath == '/' : currentPath.startsWith(i.path);

  Widget _nav(BuildContext context, {required bool labels}) {
    return Container(
      width: labels ? 240 : 80,
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppShape.xl),
        boxShadow: AppShape.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 8, bottom: 24),
            child: Text(labels ? productName : productName.substring(0, 1),
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: AppColors.primary)),
          ),
          for (final i in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Material(
                color: _active(i) ? AppColors.primarySoft : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => onNavigate(i.path),
                  child: Tooltip(
                    message: labels ? '' : i.label,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      child: Row(children: [
                        Icon(i.icon, size: 22, color: _active(i) ? AppColors.primary : AppColors.textMuted,
                            semanticLabel: i.label),
                        if (labels) ...[
                          const SizedBox(width: 12),
                          Text(i.label,
                              style: TextStyle(
                                  color: _active(i) ? AppColors.primary : AppColors.text,
                                  fontWeight: _active(i) ? FontWeight.w600 : FontWeight.w400)),
                        ],
                      ]),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final drawer = c.maxWidth < 1024;
      final body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 24, 24, 8),
            child: Row(children: [
              if (drawer)
                Builder(builder: (c) => IconButton(icon: const Icon(Icons.menu), onPressed: Scaffold.of(c).openDrawer)),
              Expanded(child: Text(title, style: Theme.of(context).textTheme.headlineSmall)),
              ...actions,
            ]),
          ),
          Expanded(child: child),
        ],
      );
      return Scaffold(
        drawer: drawer ? Drawer(backgroundColor: AppColors.background, child: _nav(context, labels: true)) : null,
        body: drawer ? body : Row(children: [_nav(context, labels: c.maxWidth >= 1280), Expanded(child: body)]),
      );
    });
  }
}
