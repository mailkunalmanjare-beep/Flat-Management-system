import 'package:flutter/material.dart';

import 'line_icon.dart';
import 'phone.dart';
import 'theme.dart';

/// A sidebar entry. [icon] is design path data ([DIcons]); [badge] is the navy count pill;
/// [onTap] replaces navigation (Logout).
class NavItem {
  const NavItem(this.icon, this.label, this.path, {this.badge, this.onTap});

  final String icon;
  final String label;
  final String path;
  final String? badge;
  final VoidCallback? onTap;
}

/// Admin shell from the design (Main.dc.html): white sidebar (MENU / GENERAL + navy promo card), white top bar,
/// white page panel with the H1, subtitle and actions, on the #F6F6F8 frame colour.
/// Fills the whole window (16 px gutters, no device frame). ≥ 1024 px: 260 px sidebar beside the content;
/// below that a drawer opened from a menu button beside the top bar. Above 1920 px the main column caps at
/// 1600 px, left-aligned. Sidebar and page body each scroll on their own; the top bar stays pinned.
class AppShell extends StatelessWidget {
  const AppShell({
    super.key,
    required this.productName,
    this.logoUrl,
    required this.menu,
    this.general = const [],
    required this.currentPath,
    required this.onNavigate,
    required this.title,
    this.subtitle,
    required this.child,
    this.actions = const [],
    this.topBar,
    this.promo,
    this.largeTitle = false,
    this.generalLabel = 'GENERAL',
    this.back,
    this.phone,
  });

  final String productName;

  /// The organization's logo (P1-SET-05); null or a broken link shows the house mark.
  final String? logoUrl;
  final List<NavItem> menu;
  final List<NavItem> general;
  final String currentPath;
  final ValueChanged<String> onNavigate;
  final String title;
  final String? subtitle;
  final Widget child;
  final List<Widget> actions;
  final Widget? topBar;
  final Widget? promo;
  final bool largeTitle; // the dashboard H1 is 34 px, other pages 32 px
  final String generalLabel; // second sidebar section ("MY ACCOUNT" in the resident app)

  /// Small link above the title ("← Back to bills").
  final (String, VoidCallback)? back;

  /// MOB-03: bottom tabs on phones; null keeps the drawer.
  final PhoneNav? phone;

  bool _active(NavItem i) => i.path == '/' ? currentPath == '/' : currentPath == i.path || currentPath.startsWith('${i.path}/');

  Widget _section(String label, {double top = 0}) => Padding(
    padding: EdgeInsets.fromLTRB(14, top, 14, 6),
    child: Text(
      label,
      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500, letterSpacing: 1, color: AppColors.textMuted),
    ),
  );

  Widget _item(BuildContext context, NavItem i) {
    final on = _active(i);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Material(
            color: on ? AppColors.primarySoft : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              hoverColor: AppColors.primarySoft,
              onTap: () {
                if (Scaffold.maybeOf(context)?.isDrawerOpen ?? false) Navigator.of(context).pop();
                i.onTap != null ? i.onTap!() : onNavigate(i.path);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    LineIcon(i.icon, size: 20, color: on ? AppColors.primary : AppColors.textSecondary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        i.label,
                        style: TextStyle(
                          fontSize: 14,
                          color: on ? AppColors.text : AppColors.textSecondary,
                          fontWeight: on ? FontWeight.w500 : FontWeight.w400,
                        ),
                      ),
                    ),
                    if (i.badge != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(999)),
                        child: Text(
                          i.badge!,
                          style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (on)
            Positioned(
              left: -16,
              top: 8,
              bottom: 8,
              child: Container(
                width: 4,
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.horizontal(right: Radius.circular(4)),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _sidebar(BuildContext context) => Container(
    width: 260,
    decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppShape.xl)),
    child: SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => onNavigate('/'),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 22),
              child: Row(
                children: [
                  _mark(),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      productName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600, letterSpacing: -0.3, color: AppColors.text),
                    ),
                  ),
                ],
              ),
            ),
          ),
          _section('MENU'),
          for (final i in menu) _item(context, i),
          if (general.isNotEmpty) ...[_section(generalLabel, top: 18), for (final i in general) _item(context, i)],
          if (promo != null) ...[const SizedBox(height: 24), promo!],
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (phone != null && isPhone(context)) {
      return PhoneFrame(nav: phone!, onNavigate: onNavigate, title: title, subtitle: subtitle, actions: actions, child: child);
    }
    return LayoutBuilder(
      builder: (context, c) {
        final drawer = c.maxWidth < 1024;
        final narrow = c.maxWidth < 700;
        final header = Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.end,
          spacing: 16,
          runSpacing: 12,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (back != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: InkWell(
                      onTap: back!.$2,
                      child: Text(back!.$1, style: const TextStyle(fontSize: 13, color: AppColors.link, fontWeight: FontWeight.w500)),
                    ),
                  ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (drawer && topBar == null)
                      Builder(
                        builder: (c) => IconButton(tooltip: 'Menu', icon: const Icon(Icons.menu), onPressed: Scaffold.of(c).openDrawer),
                      ),
                    Flexible(
                      child: Text(
                        title,
                        style: TextStyle(
                          fontSize: narrow ? 26 : (largeTitle ? 34 : 32),
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.6,
                          color: AppColors.text,
                          height: 1.2,
                        ),
                      ),
                    ),
                  ],
                ),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(subtitle!, style: const TextStyle(fontSize: 14, color: AppColors.textMuted)),
                  ),
              ],
            ),
            if (actions.isNotEmpty) Wrap(spacing: 10, runSpacing: 10, children: actions),
          ],
        );
        final panel = Container(
          decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppShape.panel)),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(padding: EdgeInsets.fromLTRB(narrow ? 16 : 28, narrow ? 18 : 28, narrow ? 16 : 28, 20), child: header),
              Expanded(child: child),
            ],
          ),
        );
        final menuButton = Builder(
          builder: (c) => Material(
            color: AppColors.surface,
            shape: const CircleBorder(),
            child: IconButton(
              tooltip: 'Menu',
              icon: const Icon(Icons.menu, color: AppColors.text),
              onPressed: Scaffold.of(c).openDrawer,
            ),
          ),
        );
        final main = ConstrainedBox(
          constraints: BoxConstraints(maxWidth: c.maxWidth > 1920 ? 1600 : double.infinity),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (topBar != null) ...[
                drawer
                    ? Row(
                        children: [
                          menuButton,
                          const SizedBox(width: 12),
                          Expanded(child: topBar!),
                        ],
                      )
                    : topBar!,
                const SizedBox(height: 16),
              ],
              Expanded(child: panel),
            ],
          ),
        );
        final gutter = narrow ? 8.0 : 16.0;
        return Scaffold(
          backgroundColor: AppColors.frame,
          drawer: drawer
              ? Drawer(
                  backgroundColor: AppColors.frame,
                  width: 292,
                  child: SafeArea(
                    child: Padding(padding: const EdgeInsets.all(16), child: _sidebar(context)),
                  ),
                )
              : null,
          body: SafeArea(
            child: Padding(
              padding: EdgeInsets.all(gutter),
              child: drawer
                  ? Align(alignment: Alignment.topLeft, child: main)
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _sidebar(context),
                        SizedBox(width: gutter),
                        Expanded(
                          child: Align(alignment: Alignment.topLeft, child: main),
                        ),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }

  Widget _mark() {
    const house = LineIcon(DIcons.house, size: 22, color: Colors.white, stroke: 1.8);
    final box = BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(12));
    if (logoUrl == null) return Container(width: 38, height: 38, decoration: box, alignment: Alignment.center, child: house);
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.network(
        logoUrl!,
        key: const ValueKey('brandLogo'),
        width: 38,
        height: 38,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => Container(width: 38, height: 38, decoration: box, alignment: Alignment.center, child: house),
      ),
    );
  }
}

/// Body padding inside the page panel, matching the panel's 28 px inset.
const panelPadding = EdgeInsets.fromLTRB(28, 0, 28, 28);

/// Top bar from Topbar.dc.html: search pill (Ctrl K), property picker pill, mail and bell buttons, avatar + name + role.
class TopBar extends StatelessWidget {
  const TopBar({
    super.key,
    required this.name,
    required this.role,
    this.searchHint = 'Search flat, tenant or invoice',
    this.onSearch,
    this.property,
    this.onMessages,
    this.onNotifications,
    this.unread = false,
    this.menuItems = const [],
  });

  final String name;
  final String role;
  final String searchHint;
  final ValueChanged<String>? onSearch;
  final Widget? property; // usually a PopupMenuButton showing the current property
  final VoidCallback? onMessages;
  final VoidCallback? onNotifications;
  final bool unread;
  final List<PopupMenuEntry<void>> menuItems; // under the avatar

  @override
  Widget build(BuildContext context) {
    Widget round(String icon, String label, VoidCallback? onTap, {bool dot = false}) => Tooltip(
      message: label,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: AppColors.surface,
            border: Border.all(color: AppColors.inputBorder),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              LineIcon(icon, size: 18, color: AppColors.text, stroke: 1.6, semanticLabel: label),
              if (dot)
                Positioned(
                  top: 8,
                  right: 9,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    return LayoutBuilder(
      builder: (context, c) {
        final small = c.maxWidth < 760 * MediaQuery.textScalerOf(context).scale(14) / 14; // large text needs the compact bar sooner
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppShape.xl)),
          child: Row(
            children: [
              if (onSearch != null)
                Flexible(
                  flex: 3,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: Container(
                      height: 42,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(color: AppColors.surfaceAlt, borderRadius: BorderRadius.circular(999)),
                      child: Row(
                        children: [
                          const LineIcon(DIcons.search, size: 18, color: AppColors.textMuted, stroke: 1.8),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              onSubmitted: onSearch,
                              style: const TextStyle(fontSize: 13, color: AppColors.text),
                              decoration: InputDecoration(
                                hintText: searchHint,
                                hintStyle: const TextStyle(fontSize: 13, color: AppColors.textMuted),
                                isDense: true,
                                filled: false,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                          ),
                          if (!small)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(color: const Color(0xFFE6E5EA), borderRadius: BorderRadius.circular(6)),
                              child: const Text('Ctrl K', style: TextStyle(fontSize: 11, color: AppColors.textLabel)),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              const Spacer(),
              if (property != null && !small) ...[property!, const SizedBox(width: 12)],
              if (!small) ...[round(DIcons.mail, 'Messages', onMessages), const SizedBox(width: 12)],
              round(DIcons.bell, unread ? 'Notifications, unread' : 'Notifications', onNotifications, dot: unread),
              const SizedBox(width: 12),
              PopupMenuButton<void>(
                tooltip: name,
                offset: const Offset(0, 52),
                itemBuilder: (_) => menuItems,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      alignment: Alignment.center,
                      decoration: const BoxDecoration(color: AppColors.primaryMuted, shape: BoxShape.circle),
                      child: Text(
                        _initials(name),
                        style: const TextStyle(color: AppColors.navy, fontWeight: FontWeight.w600, fontSize: 15),
                      ),
                    ),
                    if (!small) ...[
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            name,
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.text, height: 1.25),
                          ),
                          Text(role, style: const TextStyle(fontSize: 12, color: AppColors.textMuted, height: 1.25)),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  static String _initials(String n) {
    final parts = n.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return (parts.first[0] + (parts.length > 1 ? parts.last[0] : '')).toUpperCase();
  }
}

/// `.btn3` — grey pill (#F3F2F5), 38 high, 13 px; dropdown-looking filters and small actions.
class GreyPill extends StatelessWidget {
  const GreyPill({super.key, required this.label, this.onTap, this.icon, this.height = 38, this.dropdown = false});

  final String label;
  final VoidCallback? onTap;
  final String? icon;
  final double height;
  final bool dropdown;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.chip,
    shape: const StadiumBorder(),
    child: InkWell(
      customBorder: const StadiumBorder(),
      onTap: onTap,
      child: Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[LineIcon(icon!, size: 16, color: AppColors.text, stroke: 1.8), const SizedBox(width: 8)],
            Text(label, style: const TextStyle(fontSize: 13, color: AppColors.text)),
            if (dropdown) ...[const SizedBox(width: 6), const LineIcon(DIcons.chevronDown, size: 14, color: AppColors.text, stroke: 2)],
          ],
        ),
      ),
    ),
  );
}

/// Navy "Resident app" card at the bottom of the sidebar.
class PromoCard extends StatelessWidget {
  const PromoCard({super.key, required this.title, required this.body, required this.action, required this.onAction, this.eyebrow});

  final String? eyebrow; // small line above the title ("Your owner"); replaces the phone icon

  final String title;
  final String body;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(color: AppColors.navy, borderRadius: BorderRadius.circular(AppShape.lg)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (eyebrow != null)
          Text(eyebrow!, style: const TextStyle(fontSize: 12, color: AppColors.navyMuted))
        else
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: const BoxDecoration(color: AppColors.primaryMuted, shape: BoxShape.circle),
            child: const LineIcon(DIcons.phone, size: 18, color: AppColors.navy, stroke: 1.8),
          ),
        SizedBox(height: eyebrow != null ? 6 : 12),
        Text(
          title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white),
        ),
        const SizedBox(height: 6),
        Text(body, style: const TextStyle(fontSize: 12, color: AppColors.navyMuted)),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: Material(
            color: AppColors.primaryMuted,
            shape: const StadiumBorder(),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: onAction,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Text(
                  action,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.navy),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
