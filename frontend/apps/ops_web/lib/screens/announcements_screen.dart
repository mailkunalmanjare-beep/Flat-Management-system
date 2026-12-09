import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import '../ops_session.dart';
import 'common.dart';

/// P1-OPS-08: a banner for owners (all, or one plan) between two dates.
class AnnouncementsScreen extends StatelessWidget {
  const AnnouncementsScreen({super.key, required this.session});

  final OpsSession session;

  Future<void> _edit(BuildContext context, VoidCallback reload, [Rec? a]) async {
    final t = AppLocalizations.of(context);
    final message = TextEditingController(text: a?['message'] as String? ?? '');
    String? plan = a?['planCode'] as String?;
    final now = DateTime.now();
    DateTime starts = a == null ? now : DateTime.parse(a['startsAt'] as String).toLocal();
    DateTime ends = a == null ? now.add(const Duration(days: 7)) : DateTime.parse(a['endsAt'] as String).toLocal();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, set) {
          Future<void> pick(bool start) async {
            final p = await showDatePicker(
                context: d, firstDate: DateTime(now.year - 1), lastDate: DateTime(now.year + 2), initialDate: start ? starts : ends);
            if (p == null) return;
            // a start date opens that morning; an end date closes that night
            set(() => start ? starts = DateTime(p.year, p.month, p.day) : ends = DateTime(p.year, p.month, p.day, 23, 59));
          }

          return AlertDialog(
            title: Text(a == null ? t.newAnnouncement : t.editAnnouncement),
            content: SizedBox(
              width: 480,
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                TextField(
                  key: const ValueKey('announcementMessage'),
                  controller: message,
                  maxLength: 500,
                  maxLines: 3,
                  decoration: InputDecoration(labelText: t.message),
                ),
                DropdownButtonFormField<String?>(
                  initialValue: plan,
                  decoration: InputDecoration(labelText: t.audience),
                  items: [
                    DropdownMenuItem(value: null, child: Text(t.allOwners)),
                    for (final p in const ['FREE', 'BASIC', 'PRO', 'PREMIUM']) DropdownMenuItem(value: p, child: Text(t.planOwners(p))),
                  ],
                  onChanged: (v) => set(() => plan = v),
                ),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: OutlinedButton(onPressed: () => pick(true), child: Text(t.startsOn(fmtDate(starts))))),
                  const SizedBox(width: 8),
                  Expanded(child: OutlinedButton(onPressed: () => pick(false), child: Text(t.endsOn(fmtDate(ends))))),
                ]),
              ]),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(d, false), child: Text(t.cancel)),
              FilledButton(onPressed: () => message.text.trim().isEmpty ? null : Navigator.pop(d, true), child: Text(t.save)),
            ],
          );
        },
      ),
    );
    if (ok != true || !context.mounted) return;
    final body = {
      'message': message.text.trim(),
      'planCode': plan,
      'startsAt': starts.toUtc().toIso8601String(),
      'endsAt': ends.toUtc().toIso8601String(),
    };
    if (await runWrite(context, () => a == null ? session.api.post('/ops/announcements', body) : session.api.put('/ops/announcements/${a['id']}', body))) {
      reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return OpsShell(
      session: session,
      title: t.navAnnouncements,
      subtitle: t.announcementsSubtitle,
      child: Loaded<List<dynamic>>(
        load: () => session.api.getList('/ops/announcements'),
        builder: (context, list, reload) {
          final now = DateTime.now();
          return ListView(padding: pagePadding, children: [
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                key: const ValueKey('newAnnouncement'),
                icon: const Icon(Icons.add, size: 18),
                label: Text(t.newAnnouncement),
                onPressed: () => _edit(context, reload),
              ),
            ),
            const SizedBox(height: 16),
            if (list.isEmpty) EmptyState(icon: Icons.campaign_outlined, message: t.noAnnouncements),
            for (final a in list.cast<Rec>())
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppCard(
                  padding: const EdgeInsets.all(16),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(a['message'] as String),
                        const SizedBox(height: 4),
                        Text('${a['planCode'] == null ? t.allOwners : t.planOwners(a['planCode'] as String)} · '
                            '${fmtDate(a['startsAt'])} – ${fmtDate(a['endsAt'])}', style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                      ]),
                    ),
                    announcementChip(t, a, now),
                    IconButton(tooltip: t.edit, icon: const Icon(Icons.edit_outlined), onPressed: () => _edit(context, reload, a)),
                    IconButton(
                      tooltip: t.delete,
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        if (await runWrite(context, () => session.api.delete('/ops/announcements/${a['id']}'))) reload();
                      },
                    ),
                  ]),
                ),
              ),
          ]);
        },
      ),
    );
  }
}

Widget announcementChip(AppLocalizations t, Rec a, DateTime now) {
  final starts = DateTime.parse(a['startsAt'] as String), ends = DateTime.parse(a['endsAt'] as String);
  if (now.isAfter(ends)) return StatusChip(t.ended, ChipTone.neutral);
  if (now.isBefore(starts)) return StatusChip(t.scheduled, ChipTone.warning);
  return StatusChip(t.live, ChipTone.success);
}
