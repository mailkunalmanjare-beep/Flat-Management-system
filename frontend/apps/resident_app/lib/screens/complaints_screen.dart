import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../resident_session.dart';
import 'widgets.dart';

const complaintCategories = ['PLUMBING', 'ELECTRICAL', 'CARPENTRY', 'CLEANING', 'SECURITY', 'LIFT', 'PAINTING', 'APPLIANCE', 'OTHER'];

/// P2-RCM-02 Complaints (RWComplaints): Open / Resolved tabs, the flat's complaints as cards and, from 1100 px,
/// the selected complaint's status and chat beside them.
class ComplaintsScreen extends StatefulWidget {
  const ComplaintsScreen({super.key, required this.session});

  final ResidentSession session;

  @override
  State<ComplaintsScreen> createState() => _ComplaintsScreenState();
}

class _ComplaintsScreenState extends State<ComplaintsScreen> {
  int _tab = 0;
  String? _selected;

  static bool _done(Rec c) => c['status'] == 'RESOLVED' || c['status'] == 'CLOSED';

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    final session = widget.session;
    return Loaded(
      cacheKey: 'complaints:${session.flatId}',
      page: (session, t.navComplaints),
      key: ValueKey(session.flatId),
      load: () async => (await db
              .from('complaints')
              .select('id, title, category, status, created_at, rating')
              .eq('flat_id', session.flatId!)
              .order('created_at', ascending: false))
          .cast<Rec>(),
      builder: (context, all, reload) {
        final open = all.where((c) => !_done(c)).toList(), done = all.where(_done).toList();
        final list = _tab == 0 ? open : done;
        final selected = list.where((c) => c['id'] == _selected).firstOrNull ?? list.firstOrNull;
        return ResidentShell(
          session: session,
          title: t.navComplaints,
          subtitle: t.openResolved(open.length, done.length),
          wide: true,
          actions: [
            PillTabs(labels: [t.tabOpen, t.tabResolved], selected: _tab, onSelect: (i) => setState(() => _tab = i)),
            FilledButton.icon(onPressed: () => context.push('/complaints/new'), icon: const Icon(Icons.add, size: 18), label: Text(t.raiseComplaint)),
          ],
          child: LayoutBuilder(builder: (context, box) {
            final side = box.maxWidth >= 1100;
            final cards = list.isEmpty
                ? EmptyState(icon: Icons.build_outlined, message: t.noComplaints)
                : Column(children: [
                    for (final c in list)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _ComplaintCard(
                          c: c,
                          selected: side && c == selected,
                          onTap: () async {
                            if (side) return setState(() => _selected = c['id'] as String);
                            await context.push('/complaints/${c['id']}');
                            reload();
                          },
                        ),
                      ),
                  ]);
            if (!side || selected == null) return ListView(padding: panelPaddingOf(context), children: [cards]);
            return Padding(
              padding: panelPaddingOf(context),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 4, child: SingleChildScrollView(child: cards)),
                const SizedBox(width: 20),
                Expanded(
                  flex: 5,
                  child: AppCard(
                    padding: EdgeInsets.zero,
                    child: ComplaintScreen(key: ValueKey(selected['id']), session: session, complaintId: selected['id'] as String, embedded: true),
                  ),
                ),
              ]),
            );
          }),
        );
      },
    );
  }
}

IconData complaintIcon(String category) => switch (category) {
      'PLUMBING' => Icons.plumbing,
      'ELECTRICAL' => Icons.bolt,
      'CARPENTRY' => Icons.handyman_outlined,
      'CLEANING' => Icons.cleaning_services_outlined,
      'SECURITY' => Icons.shield_outlined,
      'LIFT' => Icons.elevator_outlined,
      'PAINTING' => Icons.format_paint_outlined,
      'APPLIANCE' => Icons.kitchen_outlined,
      _ => Icons.build_outlined,
    };

class _ComplaintCard extends StatelessWidget {
  const _ComplaintCard({required this.c, required this.selected, required this.onTap});

  final Rec c;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    final status = c['status'] as String;
    final phone = isPhone(context);
    final chip = StatusChip(t.complaintStatus(status), complaintTone(status));
    return Material(
      color: selected ? AppColors.primarySoft : AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppShape.lg),
        side: BorderSide(color: selected ? AppColors.primary : AppColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppShape.lg),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            IconTile(complaintIcon(c['category'] as String), tone: ChipTone.warning),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c['title'] as String, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 15)),
                const SizedBox(height: 2),
                Text('${t.complaintCategory(c['category'] as String)} · ${t.raisedOn(fmtDate(c['created_at']))}',
                    style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                if (phone) ...[const SizedBox(height: 8), chip],
              ]),
            ),
            if (!phone) ...[const SizedBox(width: 8), chip],
          ]),
        ),
      ),
    );
  }
}

/// P2-RCM-01: category, description, up to 5 photos, preferred visit time.
class NewComplaintScreen extends StatefulWidget {
  const NewComplaintScreen({super.key, required this.session});

  final ResidentSession session;

  @override
  State<NewComplaintScreen> createState() => _NewComplaintScreenState();
}

class _NewComplaintScreenState extends State<NewComplaintScreen> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _visit = TextEditingController();
  String _category = 'PLUMBING';
  final _photos = <({String key, String name})>[];
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    String? req(String? v) => (v == null || v.trim().isEmpty) ? t.required : null;
    return ResidentShell(
      session: widget.session,
      title: t.newComplaint,
      child: Form(
        key: _form,
        child: ListView(padding: listPadding, children: [
          DropdownButtonFormField<String>(
            initialValue: _category,
            style: Theme.of(context).textTheme.bodyLarge,
            decoration: InputDecoration(labelText: t.category),
            items: [for (final c in complaintCategories) DropdownMenuItem(value: c, child: Text(t.complaintCategory(c)))],
            onChanged: (v) => setState(() => _category = v!),
          ),
          const SizedBox(height: 12),
          field(_title, t.title, validator: req),
          field(_description, t.describeProblem, maxLines: 4),
          field(_visit, t.preferredVisit),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final p in _photos) InputChip(label: Text(p.name), onDeleted: () => setState(() => _photos.remove(p))),
            if (_photos.length < 5)
              ActionChip(
                avatar: const Icon(Icons.add_a_photo_outlined, size: 18),
                label: Text(t.addPhotos(_photos.length)),
                onPressed: () async {
                  final f = await pickAndUpload(context, widget.session.api, 'complaints', imagesOnly: true);
                  if (f != null) setState(() => _photos.add(f));
                },
              ),
          ]),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _busy
                ? null
                : () async {
                    if (!_form.currentState!.validate()) return;
                    setState(() => _busy = true);
                    String? id;
                    final ok = await runWrite(context, () async {
                      final r = await widget.session.api.post('/resident/complaints', {
                        'flatId': widget.session.flatId,
                        'category': _category,
                        'title': _title.text.trim(),
                        'description': _description.text.trim(),
                        'preferredVisit': _visit.text.trim().isEmpty ? null : _visit.text.trim(),
                        'photoKeys': [for (final p in _photos) p.key],
                      });
                      id = r['id'] as String;
                    });
                    if (!context.mounted) return;
                    setState(() => _busy = false);
                    if (ok) {
                      widget.session.refreshCounts();
                      context.pushReplacement('/complaints/$id');
                    }
                  },
            child: Text(t.submit),
          ),
        ]),
      ),
    );
  }
}

/// P2-RCM-02/03: status, photos, live chat with the owner, rate or reopen after resolution.
class ComplaintScreen extends StatefulWidget {
  const ComplaintScreen({super.key, required this.session, required this.complaintId, this.embedded = false});

  final ResidentSession session;
  final String complaintId;

  /// Inside the Complaints page (no page frame of its own).
  final bool embedded;

  @override
  State<ComplaintScreen> createState() => _ComplaintScreenState();
}

class _ComplaintScreenState extends State<ComplaintScreen> {
  final _message = TextEditingController();
  RealtimeChannel? _channel;
  Key _reloadKey = UniqueKey();

  @override
  void initState() {
    super.initState();
    // New messages and status changes appear without refreshing (Realtime).
    void refresh(PostgresChangePayload _) {
      if (mounted) setState(() => _reloadKey = UniqueKey());
    }

    _channel = db
        .channel('complaint-${widget.complaintId}')
        .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'complaint_comments',
            filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'complaint_id', value: widget.complaintId),
            callback: refresh)
        .onPostgresChanges(
            event: PostgresChangeEvent.update,
            schema: 'public',
            table: 'complaints',
            filter: PostgresChangeFilter(type: PostgresChangeFilterType.eq, column: 'id', value: widget.complaintId),
            callback: refresh)
        .subscribe();
  }

  @override
  void dispose() {
    if (_channel != null) db.removeChannel(_channel!);
    super.dispose();
  }

  Future<(Rec, List<Rec>)> _load() async {
    final r = await Future.wait([
      db.from('complaints').select('*, complaint_attachments(file_key)').eq('id', widget.complaintId).single(),
      db.from('complaint_comments').select('id, author_id, body, status_change, file_keys, created_at')
          .eq('complaint_id', widget.complaintId).order('created_at'),
    ]);
    return (r[0] as Rec, (r[1] as List).cast<Rec>());
  }

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    final api = widget.session.api;
    final body = Loaded(
        key: _reloadKey,
        load: _load,
        builder: (context, data, reload) {
          final (c, thread) = data;
          final status = c['status'] as String;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              child: ListView(padding: EdgeInsets.all(isPhone(context) ? 16 : 20), children: [
                Padding(
                  padding: EdgeInsets.zero,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(c['title'] as String, style: Theme.of(context).textTheme.titleLarge)),
                      if (!isPhone(context)) StatusChip(t.complaintStatus(status), complaintTone(status)),
                    ]),
                    if (isPhone(context)) Padding(padding: const EdgeInsets.only(top: 6), child: StatusChip(t.complaintStatus(status), complaintTone(status))),
                    const SizedBox(height: 4),
                    Text('${t.complaintCategory(c['category'] as String)} · ${t.raisedOn(fmtDate(c['created_at']))}',
                        style: const TextStyle(color: AppColors.textMuted)),
                    if (c['description'] != null) ...[const SizedBox(height: 12), Text(c['description'] as String)],
                    if (c['preferred_visit'] != null) ...[const SizedBox(height: 8), Text('${t.preferredVisit}: ${c['preferred_visit']}')],
                    if ((c['complaint_attachments'] as List).isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Wrap(spacing: 8, children: [
                        for (final (i, a) in (c['complaint_attachments'] as List).cast<Rec>().indexed)
                          ActionChip(
                            avatar: const Icon(Icons.photo_outlined, size: 18),
                            label: Text('${i + 1}'),
                            onPressed: () => openStored(context, api, a['file_key'] as String),
                          ),
                      ]),
                    ],
                    if (c['rating'] != null) ...[const SizedBox(height: 12), Text(t.youRated(c['rating'] as int))],
                    const SizedBox(height: 16),
                    _Steps(status: status),
                  ]),
                ),
                if (status == 'RESOLVED') _rateCard(context, reload),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: AppColors.surfaceAlt, borderRadius: BorderRadius.circular(AppShape.lg)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (thread.isEmpty) Text(t.noMessages, style: const TextStyle(color: AppColors.textMuted)),
                    for (final m in thread) _bubble(context, m),
                  ]),
                ),
              ]),
            ),
            if (status != 'CLOSED')
              SafeArea(
                child: Padding(
                  padding: isPhone(context) ? const EdgeInsets.fromLTRB(16, 4, 16, 10) : const EdgeInsets.fromLTRB(20, 4, 20, 16),
                  child: Row(children: [
                    Expanded(child: TextField(controller: _message, decoration: InputDecoration(hintText: t.writeMessage), minLines: 1, maxLines: 4)),
                    const SizedBox(width: 10),
                    _SendButton(
                      label: t.send,
                      onPressed: () async {
                        final text = _message.text.trim();
                        if (text.isEmpty) return;
                        if (await runWrite(context, () => api.post('/resident/complaints/${widget.complaintId}/comments', {'body': text}))) {
                          _message.clear();
                          reload();
                        }
                      },
                    ),
                  ]),
                ),
              ),
          ]);
        },
      );
    if (widget.embedded) return body;
    return ResidentShell(session: widget.session, title: t.navComplaints, child: body);
  }

  Widget _bubble(BuildContext context, Rec m) {
    final t = l10n(context);
    final mine = m['author_id'] == widget.session.userId;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
        Container(
          constraints: const BoxConstraints(maxWidth: 520),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(color: mine ? AppColors.primary : AppColors.surface, borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(m['body'] as String, style: TextStyle(color: mine ? Colors.white : AppColors.text)),
            if (m['status_change'] != null) ...[
              const SizedBox(height: 6),
              StatusChip(t.complaintStatus(m['status_change'] as String), complaintTone(m['status_change'] as String)),
            ],
          ]),
        ),
        const SizedBox(height: 4),
        Text('${mine ? t.you : t.owner} · ${fmtDateTime(m['created_at'])}', style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
      ]),
    );
  }

  /// P2-RCM-03.
  Widget _rateCard(BuildContext context, VoidCallback reload) {
    final t = l10n(context);
    final api = widget.session.api;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: AppCard(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(t.isItFixed, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          FilledButton.icon(
            icon: const Icon(Icons.star_outline),
            label: Text(t.yesFixed),
            onPressed: () async {
              var rating = 5;
              final feedback = TextEditingController();
              await formDialog(
                context,
                title: t.rateService,
                children: [
                  StatefulBuilder(
                    builder: (c, set) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      for (var i = 1; i <= 5; i++)
                        IconButton(
                          onPressed: () => set(() => rating = i),
                          icon: Icon(i <= rating ? Icons.star : Icons.star_border, color: Colors.amber, size: 32),
                        ),
                    ]),
                  ),
                  field(feedback, t.feedback, maxLines: 3),
                ],
                onSave: () => runWrite(context, () => api.post('/resident/complaints/${widget.complaintId}/rate',
                    {'fixed': true, 'rating': rating, 'feedback': feedback.text.trim()})),
              );
              reload();
            },
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.replay),
            label: Text(t.notFixed),
            onPressed: () async {
              final feedback = TextEditingController();
              await formDialog(
                context,
                title: t.notFixed,
                children: [field(feedback, t.feedback, maxLines: 3)],
                onSave: () => runWrite(context, () => api.post('/resident/complaints/${widget.complaintId}/rate',
                    {'fixed': false, 'feedback': feedback.text.trim()})),
              );
              reload();
            },
          ),
        ]),
      ),
    );
  }
}

/// "Send" with its icon; on phones the icon alone, so the message keeps the width.
class _SendButton extends StatelessWidget {
  const _SendButton({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => isPhone(context)
      ? IconButton.filled(
          tooltip: label,
          style: IconButton.styleFrom(minimumSize: const Size(48, 48), foregroundColor: Colors.white),
          icon: const Icon(Icons.send, size: 20),
          onPressed: onPressed,
        )
      : FilledButton.icon(label: Text(label), icon: const Icon(Icons.send, size: 18), onPressed: onPressed);
}

/// Raised → Assigned → In progress → Resolved bar.
class _Steps extends StatelessWidget {
  const _Steps({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    final at = switch (status) { 'ASSIGNED' => 1, 'IN_PROGRESS' => 2, 'RESOLVED' || 'CLOSED' => 3, _ => 0 };
    final labels = [t.stepRaised, t.stepAssigned, t.complaintStatus('IN_PROGRESS'), t.complaintStatus('RESOLVED')];
    return Row(children: [
      for (var i = 0; i < 4; i++) ...[
        if (i > 0) const SizedBox(width: 6),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(height: 5, decoration: BoxDecoration(color: i <= at ? AppColors.primary : AppColors.border, borderRadius: BorderRadius.circular(9))),
            const SizedBox(height: 8),
            Text(labels[i],
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: i <= at ? AppColors.text : AppColors.textMuted, fontWeight: i == at ? FontWeight.w600 : null)),
          ]),
        ),
      ],
    ]);
  }
}
