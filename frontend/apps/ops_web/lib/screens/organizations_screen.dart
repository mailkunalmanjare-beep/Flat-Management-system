import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import '../ops_session.dart';
import 'common.dart';

/// P1-OPS-01: every organization, searchable by name or owner email / phone; filters by plan and status.
class OrganizationsScreen extends StatefulWidget {
  const OrganizationsScreen({super.key, required this.session});

  final OpsSession session;

  @override
  State<OrganizationsScreen> createState() => _OrganizationsScreenState();
}

class _OrganizationsScreenState extends State<OrganizationsScreen> {
  final _q = TextEditingController();
  String? _plan, _status;
  Key _key = UniqueKey();

  void _search() => setState(() => _key = UniqueKey());

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return OpsShell(
      session: widget.session,
      title: t.navOrganizations,
      child: ListView(padding: pagePadding, children: [
        Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
          SizedBox(
            width: 320,
            child: TextField(
              controller: _q,
              decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: t.searchOrganizations),
              onSubmitted: (_) => _search(),
            ),
          ),
          DropdownButton<String?>(
            value: _plan,
            hint: Text(t.allPlans),
            items: [
              DropdownMenuItem(value: null, child: Text(t.allPlans)),
              for (final p in const ['FREE', 'BASIC', 'PRO', 'PREMIUM']) DropdownMenuItem(value: p, child: Text(p)),
            ],
            onChanged: (v) => setState(() {
              _plan = v;
              _key = UniqueKey();
            }),
          ),
          DropdownButton<String?>(
            value: _status,
            hint: Text(t.allStatuses),
            items: [
              DropdownMenuItem(value: null, child: Text(t.allStatuses)),
              DropdownMenuItem(value: 'ACTIVE', child: Text(t.active)),
              DropdownMenuItem(value: 'SUSPENDED', child: Text(t.suspended)),
            ],
            onChanged: (v) => setState(() {
              _status = v;
              _key = UniqueKey();
            }),
          ),
        ]),
        const SizedBox(height: 16),
        Loaded<List<dynamic>>(
          key: _key,
          load: () => widget.session.api.getList(Uri(path: '/ops/organizations', queryParameters: {
            if (_q.text.trim().isNotEmpty) 'q': _q.text.trim(),
            'plan': ?_plan,
            'status': ?_status,
          }).toString()),
          builder: (context, orgs, _) => orgs.isEmpty
              ? EmptyState(icon: Icons.search_off, message: t.noOrganizations)
              : TableCard(
                  columns: [t.organization, t.owner, t.plan, t.validTill, t.kpiFlats, t.lastActivity, t.status],
                  numeric: const {4},
                  onTap: (i) => context.go('/organizations/${orgs[i]['id']}'),
                  rows: [
                    for (final o in orgs)
                      [
                        Text(o['name'] as String, style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text([o['ownerEmail'], o['ownerPhone']].whereType<String>().join('\n'), style: const TextStyle(fontSize: 12)),
                        Text(o['planCode'] as String),
                        Text(fmtDate(o['planValidTill'])),
                        Text('${o['flats']}'),
                        Text(fmtDateTime(o['lastActivity'])),
                        StatusChip(o['status'] == 'ACTIVE' ? t.active : t.suspended, statusTone(o['status'] as String?)),
                      ],
                  ],
                ),
        ),
      ]),
    );
  }
}

/// P1-OPS-06: one organization — contacts, plan, usage vs limits, who did what. No tenant data.
class OrganizationScreen extends StatelessWidget {
  const OrganizationScreen({super.key, required this.session, required this.id});

  final OpsSession session;
  final String id;

  Future<(Rec, List<dynamic>, List<dynamic>)> _load() async {
    final r = await Future.wait<Object>([
      session.api.get('/ops/organizations/$id'),
      session.api.getList('/ops/organizations/$id/activity'),
      session.api.getList('/ops/plans'),
    ]);
    return (r[0] as Rec, r[1] as List<dynamic>, r[2] as List<dynamic>);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return OpsShell(
      session: session,
      title: t.organization,
      back: (t.allOrganizations, '/organizations'),
      child: Loaded(
        load: _load,
        builder: (context, data, reload) {
          final (o, activity, plans) = data;
          return OrganizationBody(o: o, activity: activity, plans: plans, session: session, reload: reload);
        },
      ),
    );
  }
}

class OrganizationBody extends StatelessWidget {
  const OrganizationBody({super.key, required this.o, required this.activity, required this.plans, required this.session, required this.reload});

  final Rec o;
  final List<dynamic> activity, plans;
  final OpsSession session;
  final VoidCallback reload;

  Future<void> _status(BuildContext context) async {
    final t = AppLocalizations.of(context);
    final suspend = o['status'] == 'ACTIVE';
    final reason = await askReason(context,
        title: suspend ? t.suspend : t.reactivate,
        body: suspend ? t.suspendBody(o['name'] as String) : t.reactivateBody(o['name'] as String),
        action: suspend ? t.suspend : t.reactivate,
        danger: suspend);
    if (reason == null || !context.mounted) return;
    if (await runWrite(context, () => session.api.put('/ops/organizations/${o['id']}/status', {'status': suspend ? 'SUSPENDED' : 'ACTIVE', 'reason': reason}))) {
      reload();
    }
  }

  Future<void> _plan(BuildContext context) async {
    final t = AppLocalizations.of(context);
    var code = o['planCode'] as String;
    DateTime? till = o['planValidTill'] == null ? null : DateTime.parse(o['planValidTill'] as String);
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, set) => AlertDialog(
          title: Text(t.changePlan),
          content: SizedBox(
            width: 400,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              DropdownButtonFormField<String>(
                initialValue: code,
                decoration: InputDecoration(labelText: t.plan),
                items: [for (final p in plans) DropdownMenuItem(value: p['code'] as String, child: Text('${p['name']} (${p['code']})'))],
                onChanged: (v) => set(() => code = v ?? code),
              ),
              const SizedBox(height: 12),
              if (code != 'FREE')
                OutlinedButton.icon(
                  icon: const Icon(Icons.event, size: 18),
                  label: Text(till == null ? t.pickValidTill : t.validTillDate(fmtDate(till))),
                  onPressed: () async {
                    final now = DateTime.now();
                    final p = await showDatePicker(context: d, firstDate: now, lastDate: DateTime(now.year + 5), initialDate: till ?? now.add(const Duration(days: 30)));
                    if (p != null) set(() => till = p);
                  },
                ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: Text(t.cancel)),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: Text(t.save)),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    if (await runWrite(context, () => session.api.put('/ops/organizations/${o['id']}/plan', {'planCode': code, 'validTill': till == null ? null : isoDate(till!)}))) {
      reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final admins = (o['admins'] as List? ?? const []).cast<Map>();
    String of(Object? used, Object? max) => max == null ? '$used' : '$used / $max';
    final over = o['maxFlats'] != null && (o['flats'] as int) > (o['maxFlats'] as int);
    return ListView(padding: pagePadding, children: [
      AppCard(
        child: Wrap(spacing: 24, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(o['name'] as String, style: Theme.of(context).textTheme.headlineSmall),
            Text(t.since(fmtDate(o['createdAt'])), style: const TextStyle(color: AppColors.textMuted)),
          ]),
          StatusChip(o['status'] == 'ACTIVE' ? t.active : t.suspended, statusTone(o['status'] as String?)),
          if (o['statusReason'] != null) Text(t.reasonWas(o['statusReason'] as String), style: const TextStyle(color: AppColors.textMuted)),
          Text('${o['planCode']} · ${o['planValidTill'] == null ? t.noEndDate : t.validTillDate(fmtDate(o['planValidTill']))}'),
          OutlinedButton.icon(key: const ValueKey('changePlan'), icon: const Icon(Icons.edit_outlined, size: 18), label: Text(t.changePlan), onPressed: () => _plan(context)),
          FilledButton.icon(
            key: const ValueKey('orgStatus'),
            style: o['status'] == 'ACTIVE' ? FilledButton.styleFrom(backgroundColor: AppColors.danger) : null,
            icon: Icon(o['status'] == 'ACTIVE' ? Icons.block : Icons.check_circle_outline, size: 18),
            label: Text(o['status'] == 'ACTIVE' ? t.suspend : t.reactivate),
            onPressed: () => _status(context),
          ),
        ]),
      ),
      const SizedBox(height: 16),
      KpiGrid(children: [
        KpiCard(label: t.kpiFlats, value: of(o['flats'], o['maxFlats']), danger: over, caption: t.propertiesCount(o['properties'] as int)),
        KpiCard(label: t.kpiTenants, value: '${o['tenants']}', caption: t.residentLogins(o['residentLogins'] as int)),
        KpiCard(label: t.messagesThisMonth, value: of(o['messagesThisMonth'], o['monthlyMessages'])),
        KpiCard(label: t.lastActivity, value: o['lastActivity'] == null ? '—' : fmtDate(o['lastActivity'])),
      ]),
      const SizedBox(height: 16),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          CardHeader(t.ownerAndStaff),
          for (final a in admins)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Initials(a['name'] as String? ?? '?'),
              title: Text('${a['name']} · ${a['role'] == 'OWNER_ADMIN' ? t.owner : t.staff}'),
              subtitle: SelectableText([a['email'], a['phone']].whereType<String>().join(' · ')),
              trailing: a['active'] == true ? null : StatusChip(t.disabled, ChipTone.danger),
            ),
        ]),
      ),
      const SizedBox(height: 16),
      CardHeader(t.recentActivity),
      const SizedBox(height: 8),
      activity.isEmpty
          ? EmptyState(icon: Icons.history, message: t.noActivity)
          : TableCard(
              columns: [t.when, t.who, t.what],
              flex: const [2, 2, 4],
              minWidth: 560,
              rows: [
                for (final a in activity)
                  [
                    Text(fmtDateTime(a['at'])),
                    Text(a['who'] as String? ?? ''),
                    Text(activityLabel(t, a as Rec)),
                  ],
              ],
            ),
    ]);
  }
}

/// "Payment added", "Lease changed", "Suspended (operator)" — never the values.
String activityLabel(AppLocalizations t, Rec a) {
  final op = a['op'] as String?;
  if (op != null) return t.operatorAction(op);
  final entity = (a['entity'] as String).replaceAll('_', ' ');
  return t.entityAction(entity, (a['action'] as String).toLowerCase());
}
