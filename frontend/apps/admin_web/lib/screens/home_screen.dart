import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import 'common.dart';
import 'shell.dart';

/// P1-RPT-01/02 dashboard: one `dashboard_summary` RPC (sums of the same rows the lists show) + top defaulters.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.session});

  final AppSession session;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _month = isoMonth(DateTime.now());
  String? _property;

  Future<(Rec, List<Rec>, List<Rec>, List<Rec>)> _load() async {
    final today = DateTime.now();
    final r = await Future.wait<dynamic>([
      db.rpc('dashboard_summary', params: {'p_month': _month, 'p_property': _property}),
      (_property == null ? db.from('v_defaulters').select() : db.from('v_defaulters').select().eq('property_id', _property!))
          .order('amount', ascending: false)
          .limit(5),
      db.from('properties').select('id,name').isFilter('deleted_at', null).order('name'),
      // P1-OCC-08: leases ending in the next 60 days (flagged at 60 / 30 / 7)
      db
          .from('leases')
          .select('id,flat_id,end_date,occupants(name,phone),flats!inner(number,property_id,blocks(name))')
          .eq('status', 'ACTIVE')
          .isFilter('deleted_at', null)
          .gte('end_date', isoDate(today))
          .lte('end_date', isoDate(today.add(const Duration(days: 60))))
          .order('end_date'),
    ]);
    var ending = (r[3] as List).cast<Rec>();
    if (_property != null) ending = ending.where((l) => (l['flats'] as Map)['property_id'] == _property).toList();
    return (r[0] as Rec, (r[1] as List).cast<Rec>(), (r[2] as List).cast<Rec>(), ending);
  }

  late Future<(Rec, List<Rec>, List<Rec>, List<Rec>)> Function() _loader = _load;

  void _set(VoidCallback f) => setState(() {
    f();
    _loader = () => _load(); // new closure → Loaded reloads
  });

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final now = DateTime.now();
    final months = [for (var i = 0; i < 12; i++) DateTime(now.year, now.month - i)];
    return ListenableBuilder(
      listenable: widget.session,
      builder: (context, _) => AdminShell(
        session: widget.session,
        title: t.welcome(widget.session.me?.name ?? ''),
        child: Loaded(
          cacheKey: 'dashboard',
          load: _loader,
          builder: (context, data, reload) {
            final (s, defaulters, properties, ending) = data;
            final flats = (s['flats'] as num).toInt();
            final occupied = (s['occupied'] as num).toInt();
            final collected = num2(s['collected']);
            final expenses = num2(s['expenses']);
            final complaints = (s['openComplaints'] as Map?)?.values.fold<int>(0, (a, b) => a + (b as num).toInt()) ?? 0;
            final byMonth = (s['byMonth'] as List).cast<Rec>();
            return ListView(
              padding: pagePadding.copyWith(top: 10),
              children: [
                // top padding: the floating "Property" / "Month" labels sit above the field outline
                Wrap(
                  spacing: 12,
                  runSpacing: 16,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 240,
                      child: DropdownButtonFormField<String?>(
                        initialValue: _property,
                        decoration: InputDecoration(labelText: t.property),
                        items: [
                          DropdownMenuItem(value: null, child: Text(t.allProperties)),
                          for (final p in properties) DropdownMenuItem(value: p['id'] as String, child: Text(p['name'] as String)),
                        ],
                        onChanged: (v) => _set(() => _property = v),
                      ),
                    ),
                    SizedBox(
                      width: 180,
                      child: DropdownButtonFormField<String>(
                        initialValue: _month,
                        decoration: InputDecoration(labelText: t.month),
                        items: [for (final m in months) DropdownMenuItem(value: isoMonth(m), child: Text(fmtPeriod(isoMonth(m))))],
                        onChanged: (v) => _set(() => _month = v!),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                KpiGrid(
                  children: [
                    KpiCard(
                      hero: true,
                      icon: Icons.savings_outlined,
                      label: t.kpiCollected,
                      value: inr(collected),
                      caption: t.kpiBilled(inr(s['billed'])),
                      onTap: () => context.go('/payments'),
                    ),
                    KpiCard(
                      icon: Icons.hourglass_bottom,
                      label: t.kpiPending,
                      value: inr(s['pending']),
                      onTap: () => context.go('/invoices'),
                    ),
                    KpiCard(
                      icon: Icons.warning_amber_outlined,
                      label: t.kpiOverdue,
                      value: inr(s['overdue']),
                      danger: num2(s['overdue']) > 0,
                      caption: t.kpiOverdueFlats(s['overdueFlats'] as int),
                      onTap: () => context.go('/reports?r=dues'),
                    ),
                    KpiCard(
                      icon: Icons.apartment_outlined,
                      label: t.kpiOccupancy,
                      value: flats == 0 ? '—' : '${(occupied * 100 / flats).round()}%',
                      caption: t.kpiOccupancyCaption(occupied, flats, (s['properties'] as num).toInt()),
                      onTap: () => context.go('/properties'),
                    ),
                    KpiCard(
                      icon: Icons.account_balance_wallet_outlined,
                      label: t.kpiExpenses,
                      value: inr(expenses),
                      onTap: () => context.go('/expenses'),
                    ),
                    KpiCard(icon: Icons.trending_up, label: t.kpiNet, value: inr(collected - expenses), danger: collected - expenses < 0),
                    KpiCard(
                      icon: Icons.build_outlined,
                      label: t.kpiComplaints,
                      value: '$complaints',
                      onTap: () => context.go('/complaints'),
                    ),
                    KpiCard(
                      icon: Icons.event_outlined,
                      label: t.kpiLeasesEnding,
                      value: '${s['leasesEnding30']}',
                      onTap: () => context.go('/occupants'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Builder(
                  builder: (context) {
                    final chart = AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(t.collectionByMonth, style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 16),
                          MonthBars(
                            height: 280,
                            labels: [for (final m in byMonth) fmtPeriod(m['month'] as String).substring(0, 3)],
                            values: [for (final m in byMonth) num2(m['collected'])],
                            format: inr,
                          ),
                        ],
                      ),
                    );
                    final top = AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(t.topOverdue, style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(height: 8),
                          if (defaulters.isEmpty) Padding(padding: const EdgeInsets.all(16), child: Text(t.noOverdue)),
                          for (final d in defaulters)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const IconTile(Icons.door_front_door_outlined),
                              title: Text('${d['flat_number']} · ${d['occupant_name'] ?? '—'}'),
                              subtitle: Text(t.daysOverdue(d['days_overdue'] as int)),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  contactButtons(
                                    context,
                                    d['occupant_phone'] as String?,
                                    t.overdueMessage(d['occupant_name'] as String? ?? '', inr(d['amount']), d['flat_number'] as String),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    inr(d['amount']),
                                    style: const TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                              onTap: () => context.go('/flats/${d['flat_id']}'),
                            ),
                        ],
                      ),
                    );
                    return MediaQuery.sizeOf(context).width >= 1024
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(flex: 2, child: chart),
                              const SizedBox(width: 16),
                              Expanded(child: top),
                            ],
                          )
                        : Column(children: [chart, const SizedBox(height: 16), top]);
                  },
                ),
                if (ending.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t.leasesEndingSoon, style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 8),
                        for (final l in ending)
                          () {
                            final days = DateTime.parse(l['end_date'] as String).difference(DateTime(now.year, now.month, now.day)).inDays;
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const IconTile(Icons.event_outlined),
                              title: Text('${flatLabel(l['flats'] as Rec)} · ${(l['occupants'] as Map?)?['name'] ?? '—'}'),
                              subtitle: Text(fmtDate(l['end_date'])),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  contactButtons(
                                    context,
                                    (l['occupants'] as Map?)?['phone'] as String?,
                                    t.leaseEndMessage(
                                      (l['occupants'] as Map?)?['name'] as String? ?? '',
                                      flatLabel(l['flats'] as Rec),
                                      fmtDate(l['end_date']),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  StatusChip(
                                    t.daysLeft(days),
                                    days <= 7
                                        ? ChipTone.danger
                                        : days <= 30
                                        ? ChipTone.warning
                                        : ChipTone.neutral,
                                  ),
                                ],
                              ),
                              onTap: () => context.go('/flats/${l['flat_id']}'),
                            );
                          }(),
                      ],
                    ),
                  ),
                ],
                if (flats == 0) ...[
                  const SizedBox(height: 16),
                  EmptyState(
                    icon: Icons.apartment_outlined,
                    message: t.homeNext,
                    actionLabel: t.navProperties,
                    onAction: () => context.go('/properties'),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
