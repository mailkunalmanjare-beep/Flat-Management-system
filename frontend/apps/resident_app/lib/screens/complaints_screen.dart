import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../resident_session.dart';
import 'widgets.dart';

const complaintCategories = ['PLUMBING', 'ELECTRICAL', 'CARPENTRY', 'CLEANING', 'SECURITY', 'LIFT', 'PAINTING', 'APPLIANCE', 'OTHER'];

/// P2-RCM-02: complaints of the selected flat with status.
class ComplaintsScreen extends StatelessWidget {
  const ComplaintsScreen({super.key, required this.session});

  final ResidentSession session;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    return ResidentShell(
      session: session,
      title: t.navComplaints,
      tab: 2,
      fab: FloatingActionButton.extended(
        onPressed: () => context.push('/complaints/new'),
        icon: const Icon(Icons.add),
        label: Text(t.newComplaint),
      ),
      child: ListenableBuilder(
        listenable: session,
        builder: (context, _) => Loaded(
          cacheKey: 'complaints:${session.flatId}',
          key: ValueKey(session.flatId),
          load: () async => (await db.from('complaints').select('id, title, category, status, created_at, rating')
                  .eq('flat_id', session.flatId!).order('created_at', ascending: false))
              .cast<Rec>(),
          builder: (context, list, reload) => list.isEmpty
              ? EmptyState(icon: Icons.build_outlined, message: t.noComplaints)
              : ListView(padding: listPadding, children: [
                  for (final c in list)
                    Card(
                      child: ListTile(
                        title: Text(c['title'] as String),
                        subtitle: Text('${t.complaintCategory(c['category'] as String)} · ${t.raisedOn(fmtDate(c['created_at']))}'),
                        trailing: StatusChip(t.complaintStatus(c['status'] as String), complaintTone(c['status'] as String)),
                        onTap: () async {
                          await context.push('/complaints/${c['id']}');
                          reload();
                        },
                      ),
                    ),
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
                    if (ok) context.pushReplacement('/complaints/$id');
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
  const ComplaintScreen({super.key, required this.session, required this.complaintId});

  final ResidentSession session;
  final String complaintId;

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
    return ResidentShell(
      session: widget.session,
      title: t.navComplaints,
      child: Loaded(
        key: _reloadKey,
        load: _load,
        builder: (context, data, reload) {
          final (c, thread) = data;
          final status = c['status'] as String;
          return Column(children: [
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 16), children: [
                AppCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(c['title'] as String, style: Theme.of(context).textTheme.titleLarge)),
                      StatusChip(t.complaintStatus(status), complaintTone(status)),
                    ]),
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
                  ]),
                ),
                if (status == 'RESOLVED') _rateCard(context, reload),
                sectionTitle(context, t.conversation),
                if (thread.isEmpty) Text(t.noMessages, style: const TextStyle(color: AppColors.textMuted)),
                for (final m in thread) _bubble(context, m),
              ]),
            ),
            if (status != 'CLOSED')
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: Row(children: [
                    Expanded(child: TextField(controller: _message, decoration: InputDecoration(hintText: t.writeMessage), minLines: 1, maxLines: 4)),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      tooltip: t.send,
                      icon: const Icon(Icons.send),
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
      ),
    );
  }

  Widget _bubble(BuildContext context, Rec m) {
    final t = l10n(context);
    final mine = m['author_id'] == widget.session.userId;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 520),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: mine ? AppColors.primarySoft : AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${mine ? t.you : t.owner} · ${fmtDateTime(m['created_at'])}', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.textMuted)),
          const SizedBox(height: 4),
          Text(m['body'] as String),
          if (m['status_change'] != null) ...[
            const SizedBox(height: 6),
            StatusChip(t.complaintStatus(m['status_change'] as String), complaintTone(m['status_change'] as String)),
          ],
        ]),
      ),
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
