import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:ui_kit/web_io.dart';

import '../l10n/app_localizations.dart';
import '../ops_session.dart';
import 'common.dart';

/// P1-OPS-11 (ADR-044): every rent agreement the tenant has submitted, waiting ones first.
class AgreementListScreen extends StatefulWidget {
  const AgreementListScreen({super.key, required this.session});

  final OpsSession session;

  @override
  State<AgreementListScreen> createState() => _AgreementListScreenState();
}

class _AgreementListScreenState extends State<AgreementListScreen> {
  String? _status = 'SUBMITTED';

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return OpsShell(
      session: widget.session,
      title: t.navAgreements,
      subtitle: t.agreementsOpsSubtitle,
      child: ListView(padding: pagePadding, children: [
        Wrap(spacing: 8, children: [
          for (final s in const [null, 'SUBMITTED', 'IN_PROCESS', 'REGISTERED', 'REJECTED'])
            ChoiceChip(
              label: Text(s == null ? t.all : t.agr(s)),
              selected: _status == s,
              onSelected: (_) => setState(() => _status = s),
            ),
        ]),
        const SizedBox(height: 16),
        Loaded<List<dynamic>>(
          key: ValueKey(_status),
          load: () => widget.session.api.getList(Uri(path: '/ops/rent-agreements', queryParameters: {'status': ?_status}).toString()),
          builder: (context, list, _) => list.isEmpty
              ? EmptyState(icon: Icons.description_outlined, message: t.noAgreements)
              : TableCard(
                  columns: [t.organization, t.flat, t.owner, t.resident, t.status, t.submitted],
                  minWidth: 900,
                  onTap: (i) => context.go('/agreements/${list[i]['id']}'),
                  rows: [
                    for (final a in list.cast<Rec>())
                      [
                        Text(a['orgName'] as String),
                        Text(a['flat'] as String? ?? ''),
                        Text(a['ownerName'] as String? ?? '—'),
                        Text(a['tenantName'] as String? ?? '', style: const TextStyle(fontWeight: FontWeight.w600)),
                        StatusChip(t.agr(a['status'] as String), agreementTone(a['status'] as String)),
                        Text(fmtDate(a['submittedAt'])),
                      ],
                  ],
                ),
        ),
      ]),
    );
  }
}

/// One agreement laid out to copy into the state portal; register it with the signed copy, or send it back.
class AgreementDetailScreen extends StatelessWidget {
  const AgreementDetailScreen({super.key, required this.session, required this.id});

  final OpsSession session;
  final String id;

  String get _path => '/ops/rent-agreements/$id';

  Future<void> _open(BuildContext context, String key) =>
      runWrite(context, () async => openUrl((await session.api.get('$_path/file', query: {'key': key}))['url'] as String));

  Future<void> _write(BuildContext context, VoidCallback reload, Future<void> Function() action) async {
    if (await runWrite(context, action)) {
      OpsWaiting.invalidate();
      reload();
    }
  }

  Future<void> _register(BuildContext context, VoidCallback reload) async {
    final t = AppLocalizations.of(context);
    final f = await pickFile('.pdf,.jpg,.jpeg,.png');
    if (!context.mounted) return;
    final lower = f.name.toLowerCase();
    final type = lower.endsWith('.pdf') ? 'application/pdf' : lower.endsWith('.png') ? 'image/png' : 'image/jpeg';
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(t.registerAgreement),
        content: Text(t.registerAgreementBody(f.name)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: Text(t.cancel)),
          FilledButton(key: const ValueKey('confirmRegister'), onPressed: () => Navigator.pop(d, true), child: Text(t.registerAgreement)),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await _write(context, reload, () async {
      final u = await session.api.post('$_path/agreement-url', {'contentType': type, 'size': f.bytes.length});
      await session.api.putToStorage(u['url'] as String, f.bytes, type);
      await session.api.post('$_path/register', {'agreementKey': u['key']});
    });
  }

  Future<void> _reject(BuildContext context, VoidCallback reload) async {
    final body = await showDialog<Map<String, String>>(context: context, builder: (_) => const RejectAgreementDialog());
    if (body == null || !context.mounted) return;
    await _write(context, reload, () => session.api.post('$_path/reject', body));
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return OpsShell(
      session: session,
      title: t.navAgreements,
      back: (t.allAgreements, '/agreements'),
      child: Loaded<Rec>(
        load: () => session.api.get(_path),
        builder: (context, r, reload) {
          final a = r['agreement'] as Map;
          final own = a['ownerPart'] as Map, ten = a['tenantPart'] as Map? ?? const {};
          final status = a['status'] as String;
          void open(String key) => _open(context, key);
          Widget part(String title, Object? m, [List<(String, String)> extra = const []]) =>
              AgreementPartCard(title: title, part: m as Map?, l: t.agr, onOpen: open, extra: extra);
          return ListView(padding: pagePadding, children: [
            AppCard(
              padding: const EdgeInsets.all(16),
              child: Wrap(spacing: 16, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${r['tenantName']} · ${r['flat']}', style: Theme.of(context).textTheme.titleLarge),
                  Text('${r['orgName']} · ${t.submittedOn(fmtDate(a['submittedAt']))}', style: const TextStyle(color: AppColors.textMuted)),
                ]),
                StatusChip(t.agr(status), agreementTone(status)),
                if (status == 'REJECTED') ...[
                  Text(t.reasonWas(a['rejectReason'] as String? ?? '')),
                  Text(t.waitingForFix(a['fixBy'] == 'OWNER' ? t.fixOwner : t.fixTenant)),
                ],
                if (a['agreementKey'] != null)
                  OutlinedButton.icon(
                      icon: const Icon(Icons.verified_outlined, size: 18), label: Text(t.registeredAgreement), onPressed: () => open(a['agreementKey'] as String)),
                if (status == 'SUBMITTED')
                  OutlinedButton(
                    key: const ValueKey('inProcess'),
                    onPressed: () => _write(context, reload, () => session.api.post('$_path/in-process', const {})),
                    child: Text(t.markInProcess),
                  ),
                if (status == 'SUBMITTED' || status == 'IN_PROCESS') ...[
                  FilledButton.icon(
                    key: const ValueKey('registerAgreement'),
                    icon: const Icon(Icons.upload_file, size: 18),
                    label: Text(t.registerAgreement),
                    onPressed: () => _register(context, reload),
                  ),
                  TextButton(
                    key: const ValueKey('rejectAgreement'),
                    style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                    onPressed: () => _reject(context, reload),
                    child: Text(t.rejectAgreement),
                  ),
                ],
              ]),
            ),
            const SizedBox(height: 16),
            part(t.agr('property'), own['property'], [
              (t.agr('flat'), '${r['flat']} — ${r['propertyAddress']}'),
              if (r['areaSqft'] != null) (t.agr('area'), '${r['areaSqft']}'),
            ]),
            part(t.agr('terms'), own['terms']),
            part(t.agr('owner'), own['owner'], [
              for (final o in (r['owners'] as List? ?? const []).cast<Map>())
                (t.ownerLogin, [o['name'], o['phone'], o['email']].whereType<String>().join(' · ')),
            ]),
            part(t.agr('tenantPart'), ten['tenant'], [
              (t.tenantContact, [r['tenantName'], r['tenantPhone']].whereType<String>().join(' · ')),
            ]),
            part(t.agr('witness1'), own['witness']),
            part(t.agr('witness2'), ten['witness']),
          ]);
        },
      ),
    );
  }
}

/// A rejection needs a reason and who must fix it. Pops `{reason, fixBy}`.
class RejectAgreementDialog extends StatefulWidget {
  const RejectAgreementDialog({super.key});

  @override
  State<RejectAgreementDialog> createState() => _RejectAgreementDialogState();
}

class _RejectAgreementDialogState extends State<RejectAgreementDialog> {
  final _reason = TextEditingController();
  String? _fixBy;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(t.rejectAgreement),
      content: SizedBox(
        width: 440,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t.rejectAgreementBody),
          const SizedBox(height: 16),
          Text(t.whoFixes, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(spacing: 8, children: [
            for (final (v, label) in [('OWNER', t.fixOwner), ('TENANT', t.fixTenant)])
              ChoiceChip(key: ValueKey('fix-$v'), label: Text(label), selected: _fixBy == v, onSelected: (_) => setState(() => _fixBy = v)),
          ]),
          const SizedBox(height: 16),
          TextField(
            key: const ValueKey('reason'),
            controller: _reason,
            maxLength: 300,
            maxLines: 2,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(labelText: t.reason),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(t.cancel)),
        FilledButton(
          key: const ValueKey('confirmReject'),
          style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
          onPressed: _fixBy == null || _reason.text.trim().isEmpty
              ? null
              : () => Navigator.pop(context, {'reason': _reason.text.trim(), 'fixBy': _fixBy!}),
          child: Text(t.rejectAgreement),
        ),
      ],
    );
  }
}
