import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import '../ops_session.dart';
import 'common.dart';

/// P1-OPS-03: plans, prices, limits and features.
class PlansScreen extends StatelessWidget {
  const PlansScreen({super.key, required this.session});

  final OpsSession session;

  Future<void> _edit(BuildContext context, Rec p, VoidCallback reload) async {
    final t = AppLocalizations.of(context);
    final name = TextEditingController(text: p['name'] as String);
    final price = TextEditingController(text: '${p['pricePerFlat']}');
    final maxFlats = TextEditingController(text: p['maxFlats'] == null ? '' : '${p['maxFlats']}');
    final messages = TextEditingController(text: '${p['monthlyMessages']}');
    final features = TextEditingController(text: (p['features'] as List).join(', '));
    final form = GlobalKey<FormState>();
    Widget field(TextEditingController c, String label, {String? Function(String?)? validator}) =>
        Padding(padding: const EdgeInsets.only(bottom: 12), child: TextFormField(controller: c, decoration: InputDecoration(labelText: label), validator: validator));
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text('${t.edit} ${p['code']}'),
        content: SizedBox(
          width: 440,
          child: Form(
            key: form,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              field(name, t.planName, validator: (v) => (v ?? '').trim().isEmpty ? t.required : null),
              field(price, t.pricePerFlat, validator: (v) => num.tryParse((v ?? '').trim()) == null ? t.invalidNumber : null),
              field(maxFlats, t.maxFlatsBlank, validator: (v) => (v ?? '').trim().isEmpty || int.tryParse(v!.trim()) != null ? null : t.invalidNumber),
              field(messages, t.monthlyMessages, validator: (v) => int.tryParse((v ?? '').trim()) == null ? t.invalidNumber : null),
              field(features, t.features),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(t.cancel)),
          FilledButton(onPressed: () => form.currentState!.validate() ? Navigator.pop(d, true) : null, child: Text(t.save)),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final saved = await runWrite(context, () => session.api.put('/ops/plans/${p['code']}', {
          'name': name.text.trim(),
          'pricePerFlat': price.text.trim(),
          'maxFlats': int.tryParse(maxFlats.text.trim()),
          'monthlyMessages': int.parse(messages.text.trim()),
          'features': [for (final f in features.text.split(',')) if (f.trim().isNotEmpty) f.trim().toUpperCase()],
        }));
    if (saved) reload();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return OpsShell(
      session: session,
      title: t.navPlans,
      child: Loaded<List<dynamic>>(
        load: () => session.api.getList('/ops/plans'),
        builder: (context, plans, reload) => ListView(padding: pagePadding, children: [
          for (final p in plans.cast<Rec>())
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AppCard(
                padding: const EdgeInsets.all(16),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${p['name']} (${p['code']})', style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text(t.planCaption(inr(p['pricePerFlat']), p['maxFlats'] == null ? t.unlimited : '${p['maxFlats']}', p['monthlyMessages'] as int)),
                      Text((p['features'] as List).join(', '), style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                    ]),
                  ),
                  IconButton(tooltip: t.edit, icon: const Icon(Icons.edit_outlined), onPressed: () => _edit(context, p, reload)),
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}

/// P1-OPS-04: failed background jobs (dead-letter queues) and retry.
class JobsScreen extends StatelessWidget {
  const JobsScreen({super.key, required this.session});

  final OpsSession session;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return OpsShell(
      session: session,
      title: t.navJobs,
      child: Loaded<List<dynamic>>(
        load: () => session.api.getList('/ops/jobs'),
        builder: (context, jobs, reload) => jobs.isEmpty
            ? EmptyState(icon: Icons.check_circle_outline, message: t.allJobsOk)
            : ListView(padding: pagePadding, children: [
                TableCard(
                  columns: [t.when, t.queue, t.type, t.error, ''],
                  rows: [
                    for (final j in jobs.cast<Rec>())
                      [
                        Text(fmtDateTime(j['enqueuedAt'])),
                        Text(j['queue'] as String),
                        Text('${(j['message'] as Map)['type']}'),
                        Text('${(j['message'] as Map)['error']}', maxLines: 2, overflow: TextOverflow.ellipsis),
                        TextButton(
                          onPressed: () async {
                            if (await runWrite(context, () => session.api.post('/ops/jobs/${j['queue']}/${j['id']}/retry', const {}))) reload();
                          },
                          child: Text(t.retry),
                        ),
                      ],
                  ],
                ),
              ]),
      ),
    );
  }
}
