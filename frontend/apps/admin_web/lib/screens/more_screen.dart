import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import 'shell.dart';

/// MOB-03: the "More" tab on phones: every page that has no tab of its own.
class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key, required this.session});

  final AppSession session;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final me = session.me;
    Widget card(List<Widget> rows) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Card(margin: EdgeInsets.zero, clipBehavior: Clip.antiAlias, child: Column(children: rows)),
        );
    Widget row(IconData icon, String label, String path, {int badge = 0}) => ListTile(
          leading: Icon(icon),
          title: Text(label),
          trailing: Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
            if (badge > 0) Badge(label: Text('$badge'), backgroundColor: AppColors.primary),
            const Icon(Icons.chevron_right),
          ]),
          onTap: () => openPage(context, path),
        );
    return AdminShell(
      session: session,
      title: t.moreActions,
      child: FutureBuilder<ShellCounts>(
        future: shellCounts(),
        builder: (context, s) => ListView(padding: panelPaddingOf(context), children: [
          card([
            ListTile(
              leading: CircleAvatar(child: Text((me?.name ?? '?').characters.first.toUpperCase())),
              title: Text(me?.name ?? ''),
              subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final s in [me?.organizationName, me?.email]) if (s != null) Text(s, maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
            ),
          ]),
          card([
            row(Icons.people_outline, t.navOccupants, '/occupants'),
            row(Icons.person_add_alt, t.inviteTenant, '/residents'),
            row(Icons.campaign_outlined, t.navNotices, '/notices'),
            row(Icons.account_balance_wallet_outlined, t.navExpenses, '/expenses'),
            row(Icons.bar_chart_outlined, t.navReports, '/reports'),
          ]),
          card([
            row(Icons.local_police_outlined, t.policeVerification, '/police', badge: s.data?.$4 ?? 0),
            row(Icons.description_outlined, t.rentAgreement, '/agreements', badge: s.data?.$5 ?? 0),
          ]),
          card([
            row(Icons.settings_outlined, t.navSettings, '/settings'),
            row(Icons.lock_outline, t.security, '/security'),
            ListTile(leading: const Icon(Icons.help_outline), title: Text(t.navHelp), onTap: () => AdminShell.help(context)),
            ListTile(leading: const Icon(Icons.logout), title: Text(t.signOut), onTap: session.signOut),
          ]),
        ]),
      ),
    );
  }
}
