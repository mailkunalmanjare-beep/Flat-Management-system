import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import '../ops_session.dart';
import 'common.dart';

/// P1-OPS-05: the platform at a glance (counts and totals only).
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key, required this.session});

  final OpsSession session;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return OpsShell(
      session: session,
      title: t.navDashboard,
      child: Loaded<Rec>(
        load: () => session.api.get('/ops/dashboard'),
        builder: (context, d, reload) => DashboardBody(d: d),
      ),
    );
  }
}

class DashboardBody extends StatelessWidget {
  const DashboardBody({super.key, required this.d});

  final Rec d;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final byPlan = (d['byPlan'] as Map? ?? const {}).entries.map((e) => '${e.key} ${e.value}').join(' · ');
    final months = (d['newOrganizations'] as List? ?? const []).cast<Map>();
    final expiring = (d['expiringSoon'] as List? ?? const []).cast<Map>();
    final failed = d['failedJobs'] as int? ?? 0;
    return ListView(padding: pagePadding, children: [
      KpiGrid(children: [
        KpiCard(
          hero: true,
          label: t.kpiOrganizations,
          value: '${d['organizations']}',
          caption: byPlan,
          tag: d['suspended'] == 0 ? null : t.suspendedCount(d['suspended'] as int),
          tagTone: ChipTone.danger,
          onTap: () => context.go('/organizations'),
        ),
        KpiCard(label: t.kpiFlats, value: '${d['flats']}'),
        KpiCard(label: t.kpiTenants, value: '${d['tenants']}', caption: t.residentLogins(d['residentLogins'] as int)),
        KpiCard(label: t.kpiCollected, value: inr(d['collectedThisMonth']), positive: true, caption: t.collectedCaption),
      ]),
      const SizedBox(height: 16),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          CardHeader(t.newOrganizations),
          const SizedBox(height: 12),
          MonthBars(
            labels: [for (final m in months) fmtPeriod(m['month'] as String).split(' ').first],
            values: [for (final m in months) (m['count'] as num).toDouble()],
            format: (v) => v.toStringAsFixed(0),
            height: 180,
          ),
        ]),
      ),
      const SizedBox(height: 16),
      Wrap(spacing: 16, runSpacing: 16, children: [
        SizedBox(
          width: 520,
          child: AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              CardHeader(t.expiringSoon),
              if (expiring.isEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(t.noneExpiring)),
              for (final o in expiring)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(o['name'] as String),
                  subtitle: Text('${o['planCode']} · ${t.endsOn(fmtDate(o['planValidTill']))}'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.go('/organizations/${o['id']}'),
                ),
            ]),
          ),
        ),
        SizedBox(
          width: 320,
          child: KpiCard(
            label: t.navJobs,
            value: failed < 0 ? '—' : '$failed',
            danger: failed > 0,
            caption: failed == 0 ? t.allJobsOk : t.failedJobsCaption,
            onTap: () => context.go('/jobs'),
          ),
        ),
      ]),
    ]);
  }
}
