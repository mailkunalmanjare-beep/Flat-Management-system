import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import '../web_io.dart';
import 'common.dart';
import 'money_screens.dart';
import 'occupant_dialogs.dart';
import 'shell.dart';

const complaintCategories = ['PLUMBING', 'ELECTRICAL', 'CARPENTRY', 'CLEANING', 'SECURITY', 'LIFT', 'PAINTING', 'APPLIANCE', 'OTHER'];
const priorities = ['LOW', 'MEDIUM', 'HIGH', 'URGENT'];

/// P1-CMP-01..04 complaints list with age.
class ComplaintsScreen extends StatefulWidget {
  const ComplaintsScreen({super.key, required this.session});

  final AppSession session;

  @override
  State<ComplaintsScreen> createState() => _ComplaintsScreenState();
}

class _ComplaintsScreenState extends State<ComplaintsScreen> {
  String? _status;
  late Future<List<Rec>> Function() _load = _query;

  Future<List<Rec>> _query() async {
    var q = db.from('complaints').select('*,flats(number,blocks(name)),properties(name)').isFilter('deleted_at', null);
    q = _status == null ? q.inFilter('status', const ['OPEN', 'IN_PROGRESS', 'REOPENED']) : q.eq('status', _status!);
    return (await q.order('created_at', ascending: false).limit(300)).cast<Rec>();
  }

  void _reload() => setState(() => _load = () => _query());

  Future<bool> _create() async {
    final t = AppLocalizations.of(context);
    final api = widget.session.api;
    final flats = await allFlats();
    if (!mounted) return false;
    final title = TextEditingController();
    final desc = TextEditingController();
    final visit = TextEditingController();
    String? flat;
    String? category;
    String? priority = 'MEDIUM';
    final photos = <({String key, String name})>[];
    return showFormDialog(
      context,
      title: t.newComplaint,
      fields: (set) => [
        flatPicker(context, flats, flat, (v) => set(() => flat = v)),
        enumField(context, t.category, category, complaintCategories, (v) => set(() => category = v)),
        enumField(context, t.priority, priority, priorities, (v) => set(() => priority = v)),
        textField(title, t.title, validator: (v) => requiredText(context, v)),
        textField(desc, t.description, maxLines: 3),
        textField(visit, t.preferredVisit),
        Wrap(spacing: 8, children: [
          for (final p in photos) Chip(label: Text(p.name), onDeleted: () => set(() => photos.remove(p))),
          if (photos.length < 5)
            ActionChip(
              avatar: const Icon(Icons.add_a_photo_outlined, size: 18),
              label: Text(t.addPhoto),
              onPressed: () async {
                final f = await pickAndUpload(context, api, 'complaints', imagesOnly: true);
                if (f != null) set(() => photos.add(f));
              },
            ),
        ]),
      ],
      onSave: () => api.post('/complaints', {
        'flatId': flat,
        'category': category,
        'priority': priority,
        'title': title.text.trim(),
        'description': desc.text,
        'preferredVisit': visit.text,
        'photoKeys': [for (final p in photos) p.key],
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AdminShell(
      session: widget.session,
      title: t.navComplaints,
      actions: [
        primary(t.newComplaint, Icons.add, () async {
          if (await _create()) _reload();
        }),
      ],
      child: Loaded<List<Rec>>(
        cacheKey: 'complaints:$_status',
        load: _load,
        builder: (context, rows, reload) => ListView(padding: panelPaddingOf(context), children: [
          filterChips(context, const [null, 'OPEN', 'IN_PROGRESS', 'RESOLVED', 'CLOSED', 'REOPENED'], _status, (v) {
            _status = v;
            _reload();
          }),
          const SizedBox(height: 12),
          if (rows.isEmpty)
            EmptyState(icon: Icons.build_outlined, message: t.noComplaints)
          else
            TableCard(
              columns: [t.title, t.flat, t.category, t.priority, t.age, t.status],
              phoneTrailing: 5,
              onTap: (i) => openPage(context, '/complaints/${rows[i]['id']}', reload),
              rows: [
                for (final c in rows)
                  [
                    Text(c['title'] as String),
                    Text(c['flats'] == null ? (c['properties'] as Map)['name'] as String : flatLabel(c['flats'] as Rec)),
                    Text(t.enumLabel(c['category'] as String)),
                    Text(t.enumLabel(c['priority'] as String),
                        style: TextStyle(color: c['priority'] == 'URGENT' || c['priority'] == 'HIGH' ? AppColors.danger : null)),
                    Text(t.ageDays(DateTime.now().difference(DateTime.parse(c['created_at'] as String)).inDays)),
                    chip(context, c['status'] as String, complaintTone),
                  ],
              ],
            ),
        ]),
      ),
    );
  }
}

/// One complaint: details, photos, status change, thread (internal notes + resident chat share one table).
class ComplaintScreen extends StatelessWidget {
  const ComplaintScreen({super.key, required this.session, required this.complaintId});

  final AppSession session;
  final String complaintId;

  static const _next = {
    'OPEN': ['IN_PROGRESS', 'RESOLVED', 'CLOSED'],
    'IN_PROGRESS': ['RESOLVED'],
    'RESOLVED': ['CLOSED', 'REOPENED'],
    'REOPENED': ['IN_PROGRESS', 'RESOLVED'],
  };

  Future<(Rec, List<Rec>, List<Rec>)> _load() async {
    final r = await Future.wait([
      db.from('complaints').select('*,flats(number,blocks(name)),properties(name)').eq('id', complaintId).single(),
      db.from('complaint_comments').select().eq('complaint_id', complaintId).order('created_at'),
      db.from('complaint_attachments').select().eq('complaint_id', complaintId),
    ]);
    return (r[0] as Rec, (r[1] as List).cast<Rec>(), (r[2] as List).cast<Rec>());
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final api = session.api;
    return Loaded(
      cacheKey: 'complaint:$complaintId',
      page: (session, t.navComplaints),
      load: _load,
      builder: (context, data, reload) {
        final (c, thread, files) = data;
        final note = TextEditingController();
        var internal = true;
        Future<void> status(String s) async {
          final text = TextEditingController();
          final ok = await showFormDialog(context,
              title: t.changeStatusTo(t.enumLabel(s)),
              fields: (_) => [textField(text, t.noteOptional, maxLines: 3)],
              onSave: () => api.post('/complaints/$complaintId/status', {'status': s, 'note': text.text}));
          if (ok) reload();
        }

        final actions = [
            for (final s in _next[c['status']] ?? const <String>[]) ...[
              secondary(t.enumLabel(s), Icons.arrow_forward, () => status(s)),
              const SizedBox(width: 8),
            ],
          ];
        return AdminShell(
          session: session,
          title: c['title'] as String,
          actions: isPhone(context) ? const [] : actions,
          child: ListView(padding: panelPaddingOf(context), children: [
            AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                      child: Text(c['flats'] == null ? (c['properties'] as Map)['name'] as String : flatLabel(c['flats'] as Rec),
                          style: Theme.of(context).textTheme.titleMedium)),
                  chip(context, c['status'] as String, complaintTone),
                ]),
                const SizedBox(height: 12),
                Wrap(spacing: 24, runSpacing: 12, children: [
                  fact(context, t.category, t.enumLabel(c['category'] as String)),
                  fact(context, t.priority, t.enumLabel(c['priority'] as String)),
                  fact(context, t.raisedOn, fmtDateTime(c['created_at'])),
                  fact(context, t.preferredVisit, c['preferred_visit'] as String? ?? '—'),
                ]),
                if (c['description'] != null) ...[const SizedBox(height: 12), Text(c['description'] as String)],
                if (files.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, children: [
                    for (final (i, f) in files.indexed)
                      ActionChip(
                          avatar: const Icon(Icons.image_outlined, size: 18),
                          label: Text('${t.photo} ${i + 1}'),
                          onPressed: () => openStored(context, api, f['file_key'] as String)),
                  ]),
                ],
              ]),
            ),
            if (isPhone(context)) const SizedBox(height: 12),
            phoneActions(context, actions),
            sectionTitle(context, t.thread),
            for (final m in thread)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: m['internal'] == true ? AppColors.warningSoft : AppColors.surface,
                    borderRadius: BorderRadius.circular(AppShape.md),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(
                        [fmtDateTime(m['created_at']), if (m['internal'] == true) t.internalNote, if (m['status_change'] != null) t.enumLabel(m['status_change'] as String)]
                            .join(' · '),
                        style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 4),
                    Text(m['body'] as String),
                  ]),
                ),
              ),
            StatefulBuilder(
              builder: (context, set) => AppCard(
                padding: const EdgeInsets.all(16),
                child: Column(children: [
                  TextField(controller: note, maxLines: 3, decoration: InputDecoration(labelText: t.addNote)),
                  () {
                    final send = primary(t.send, Icons.send, () async {
                      if (note.text.trim().isEmpty) return;
                      if (await runWrite(context, () => api.post('/complaints/$complaintId/comments', {'body': note.text.trim(), 'internal': internal}))) {
                        reload();
                      }
                    });
                    return isPhone(context)
                        ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              controlAffinity: ListTileControlAffinity.leading,
                              value: internal,
                              onChanged: (v) => set(() => internal = v!),
                              title: Text(t.internalNoteHelp),
                            ),
                            send,
                          ])
                        : Row(children: [
                            Checkbox(value: internal, onChanged: (v) => set(() => internal = v!)),
                            Expanded(child: Text(t.internalNoteHelp)),
                            send,
                          ]);
                  }(),
                ]),
              ),
            ),
          ]),
        );
      },
    );
  }
}

/// P1-NOT-01/02/05/06 notices + message log.
class NoticesScreen extends StatelessWidget {
  const NoticesScreen({super.key, required this.session});

  final AppSession session;

  Future<bool> _publish(BuildContext context) async {
    final t = AppLocalizations.of(context);
    final props = (await db.from('properties').select('id,name').isFilter('deleted_at', null).order('name')).cast<Rec>();
    final flats = await allFlats();
    if (!context.mounted) return false;
    final title = TextEditingController();
    final body = TextEditingController();
    String? audience = 'ALL';
    String? property;
    final picked = <String>{};
    final channels = <String>{'PUSH'};
    return showFormDialog(
      context,
      title: t.newNotice,
      saveLabel: t.publish,
      width: 560,
      fields: (set) => [
        textField(title, t.title, validator: (v) => requiredText(context, v)),
        textField(body, t.message, maxLines: 5, validator: (v) => requiredText(context, v)),
        enumField(context, t.audience, audience, const ['ALL', 'PROPERTY', 'FLATS'], (v) => set(() => audience = v)),
        if (audience == 'PROPERTY')
          DropdownButtonFormField<String>(
            isExpanded: true,
            initialValue: property,
            decoration: InputDecoration(labelText: t.property),
            items: [for (final p in props) DropdownMenuItem(value: p['id'] as String, child: Text(p['name'] as String))],
            onChanged: (v) => set(() => property = v),
            validator: (v) => v == null ? t.required : null,
          ),
        if (audience == 'FLATS')
          FormField<void>(
            validator: (_) => picked.isEmpty ? t.required : null,
            builder: (s) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final f in flats)
                  FilterChip(
                    label: Text(flatLabel(f)),
                    selected: picked.contains(f['id']),
                    onSelected: (v) => set(() => v ? picked.add(f['id'] as String) : picked.remove(f['id'])),
                  ),
              ]),
              if (s.hasError) Text(s.errorText!, style: const TextStyle(color: AppColors.danger, fontSize: 12)),
            ]),
          ),
        Text(t.channels, style: Theme.of(context).textTheme.titleSmall),
        Wrap(spacing: 8, children: [
          for (final ch in const ['PUSH', 'SMS', 'WHATSAPP'])
            FilterChip(
              label: Text(t.enumLabel(ch)),
              selected: channels.contains(ch),
              onSelected: (v) => set(() => v ? channels.add(ch) : channels.remove(ch)),
            ),
        ]),
        Text(t.channelsHelp, style: Theme.of(context).textTheme.bodySmall),
      ],
      onSave: () => session.api.post('/notices', {
        'title': title.text.trim(),
        'body': body.text.trim(),
        'audience': audience,
        'propertyId': property,
        'flatIds': picked.toList(),
        'channels': channels.toList(),
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return DefaultTabController(
      length: 2,
      child: Builder(
        builder: (context) => AdminShell(
          session: session,
          title: t.navNotices,
          child: Padding(
            padding: panelPaddingOf(context),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [Tab(text: t.navNotices), Tab(text: t.messageLog)]),
              const SizedBox(height: 12),
              Expanded(
                child: TabBarView(children: [
                  Loaded<List<Rec>>(
                    cacheKey: 'notices',
                    load: () async => (await db.from('notices').select().isFilter('deleted_at', null).order('created_at', ascending: false).limit(200)).cast<Rec>(),
                    builder: (context, rows, reload) => ListView(children: [
                      Align(
                        alignment: Alignment.centerRight,
                        child: primary(t.newNotice, Icons.campaign_outlined, () async {
                          if (await _publish(context)) reload();
                        }),
                      ),
                      const SizedBox(height: 12),
                      if (rows.isEmpty) EmptyState(icon: Icons.campaign_outlined, message: t.noNotices),
                      for (final n in rows)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: AppCard(
                            padding: const EdgeInsets.all(16),
                            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              if (!isPhone(context)) ...[const IconTile(Icons.campaign_outlined), const SizedBox(width: 12)],
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(n['title'] as String, style: Theme.of(context).textTheme.titleMedium),
                                  Text(
                                      [fmtDateTime(n['published_at']), t.enumLabel(n['audience'] as String), ...(n['channels'] as List).map((c) => t.enumLabel(c as String))]
                                          .join(' · '),
                                      style: Theme.of(context).textTheme.bodySmall),
                                  const SizedBox(height: 6),
                                  Text(n['body'] as String),
                                ]),
                              ),
                              IconButton(
                                tooltip: t.remove,
                                onPressed: () async {
                                  if (await confirm(context, t.removeNoticeConfirm, t.remove) && context.mounted) {
                                    if (await runWrite(context, () => session.api.delete('/notices/${n['id']}'))) reload();
                                  }
                                },
                                icon: const Icon(Icons.delete_outline),
                              ),
                            ]),
                          ),
                        ),
                    ]),
                  ),
                  Loaded<List<Rec>>(
                    cacheKey: 'messages',
                    load: () async => (await db.from('message_logs').select().order('created_at', ascending: false).limit(300)).cast<Rec>(),
                    builder: (context, rows, reload) => rows.isEmpty
                        ? EmptyState(icon: Icons.sms_outlined, message: t.noMessages)
                        : SingleChildScrollView(
                            child: TableCard(
                              phoneTitle: 2,
                              phoneTrailing: 4,
                              columns: [t.date, t.channel, t.recipient, t.type, t.status, t.error],
                              rows: [
                                for (final m in rows)
                                  [
                                    Text(fmtDateTime(m['created_at'])),
                                    Text(t.enumLabel(m['channel'] as String)),
                                    Text(m['recipient'] as String),
                                    Text(m['template'] as String),
                                    chip(context, m['status'] as String, messageTone),
                                    Tooltip(message: m['body'] as String? ?? '', child: Text(m['error'] as String? ?? '')),
                                  ],
                              ],
                            ),
                          ),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

const reportNames = ['collection', 'dues', 'expenses', 'income-expense', 'ledger'];

/// P1-RPT-03/04: pick a report, see it, export the same data to PDF / Excel.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key, required this.session, this.initial});

  final AppSession session;
  final String? initial;

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  late String _name = reportNames.contains(widget.initial) ? widget.initial! : 'collection';
  DateTime _from = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _to = DateTime.now();
  String? _property;
  String? _flat;
  late Future<(Rec?, List<Rec>, List<Rec>)> Function() _load = _query;

  Map<String, dynamic> get _params => {
        'from': isoDate(_from),
        'to': isoDate(_to),
        'propertyId': ?_property,
        'flatId': ?_flat,
      };

  Future<(Rec?, List<Rec>, List<Rec>)> _query() async {
    final lists = await Future.wait([
      db.from('properties').select('id,name').isFilter('deleted_at', null).order('name'),
      allFlats(),
    ]);
    final report = _name == 'ledger' && _flat == null ? null : await widget.session.api.get('/reports/$_name', query: _params);
    return (report, (lists[0] as List).cast<Rec>(), (lists[1] as List).cast<Rec>());
  }

  void _set(VoidCallback f) => setState(() {
        f();
        _load = () => _query();
      });

  Future<void> _export(String format) => runWrite(context, () async {
        final bytes = await widget.session.api.getBytes('/reports/$_name', query: {..._params, 'format': format});
        saveBytes('$_name-${isoDate(_from)}-${isoDate(_to)}.$format', bytes,
            format == 'pdf' ? 'application/pdf' : 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
      });

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AdminShell(
      session: widget.session,
      title: t.navReports,
      actions: [
        secondary(t.exportExcel, Icons.table_view_outlined, () => _export('xlsx')),
        const SizedBox(width: 8),
        secondary(t.exportPdf, Icons.picture_as_pdf_outlined, () => _export('pdf')),
      ],
      child: Loaded(
        cacheKey: 'reports:$_from:$_to:$_property:$_flat',
        load: _load,
        builder: (context, data, reload) {
          final (report, properties, flats) = data;
          final money = {...((report?['moneyColumns'] as List?) ?? const []).cast<int>()};
          return ListView(padding: panelPaddingOf(context), children: [
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final r in reportNames) ChoiceChip(label: Text(t.reportName(r.replaceAll('-', '_'))), selected: _name == r, onSelected: (_) => _set(() => _name = r)),
            ]),
            const SizedBox(height: 12),
            Wrap(spacing: 12, runSpacing: 12, children: [
              halfBox(context, 180, dateField(context, t.from, _from, (d) => _set(() => _from = d))),
              halfBox(context, 180, dateField(context, t.to, _to, (d) => _set(() => _to = d))),
              if (_name != 'ledger')
                filterBox(
                  context,
                  220,
                  DropdownButtonFormField<String?>(
                    isExpanded: true,
                    initialValue: _property,
                    decoration: InputDecoration(labelText: t.property),
                    items: [
                      DropdownMenuItem(value: null, child: Text(t.allProperties)),
                      for (final p in properties) DropdownMenuItem(value: p['id'] as String, child: Text(p['name'] as String)),
                    ],
                    onChanged: (v) => _set(() => _property = v),
                  ),
                )
              else
                filterBox(context, 300, flatPicker(context, flats, _flat, (v) => _set(() => _flat = v))),
            ]),
            const SizedBox(height: 16),
            if (report == null)
              EmptyState(icon: Icons.door_front_door_outlined, message: t.chooseFlatForLedger)
            else if ((report['rows'] as List).isEmpty)
              EmptyState(icon: Icons.bar_chart_outlined, message: t.noReportRows)
            else
              TableCard(
                columns: (report['columns'] as List).cast<String>(),
                numeric: money,
                rows: [
                  for (final r in (report['rows'] as List))
                    [
                      for (final (i, v) in (r as List).indexed)
                        Text(v == null
                            ? ''
                            : money.contains(i)
                                ? inr(v, detail: true)
                                : RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch('$v')
                                    ? fmtDate(v)
                                    : RegExp(r'^\d{4}-\d{2}$').hasMatch('$v')
                                        ? fmtPeriod('$v')
                                        : t.enumLabel('$v')),
                    ],
                ],
              ),
          ]);
        },
      ),
    );
  }
}
