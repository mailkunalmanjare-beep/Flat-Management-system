import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import 'common.dart';
import 'shell.dart';

/// What a waiting proof row shows: tenant, flat, which bill (or the deposit).
const proofSelect = 'id, amount, utr, file_key, created_at, invoice_id, deposit_id, ai_read, ai_flags, occupants(name, phone), '
    'flats(number, blocks(name), properties(name)), invoices(invoice_no, period, kind)';

/// ADR-037: UPI screenshots waiting for the owner (all, or one flat's). Hidden when [hideEmpty] and none wait.
class ProofList extends StatelessWidget {
  const ProofList({super.key, required this.api, this.flatId, this.hideEmpty = false, this.onDone});

  final ApiClient api;
  final String? flatId;
  final bool hideEmpty;

  /// Called after an approve/reject so the page around reloads its payments and bills.
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) {
    return Loaded<List<Rec>>(
      cacheKey: 'proofs:${flatId ?? 'all'}',
      load: () async {
        var q = db.from('payment_proofs').select(proofSelect).eq('status', 'PENDING');
        if (flatId != null) q = q.eq('flat_id', flatId!);
        return (await q.order('created_at')).cast<Rec>();
      },
      builder: (context, rows, reload) => rows.isEmpty && hideEmpty
          ? const SizedBox()
          : ProofCards(api: api, rows: rows, onDone: () {
              reload();
              onDone?.call();
            }),
    );
  }
}

class ProofCards extends StatelessWidget {
  const ProofCards({super.key, required this.api, required this.rows, required this.onDone});

  final ApiClient api;
  final List<Rec> rows;
  final VoidCallback onDone;

  Future<void> _approve(BuildContext context, Rec p, String who) async {
    final t = AppLocalizations.of(context);
    final warnings = ((p['ai_flags'] as List?) ?? const []).length;
    final text = t.approvePaymentConfirm(inr(p['amount'], detail: true), who, p['utr'] as String) +
        (warnings > 0 ? '\n\n${t.aiWarnings(warnings)}' : '');
    if (!await confirm(context, text, t.approvePayment)) return;
    if (context.mounted && await runWrite(context, () => api.post('/payment-proofs/${p['id']}/approve', const <String, dynamic>{}))) {
      onDone();
    }
  }

  Future<void> _reject(BuildContext context, Rec p) async {
    final t = AppLocalizations.of(context);
    final c = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: Text(t.rejectPayment),
        content: SizedBox(
          width: 420,
          child: TextField(
            key: const ValueKey('rejectPaymentReason'),
            controller: c,
            autofocus: true,
            maxLength: 300,
            maxLines: 3,
            decoration: InputDecoration(labelText: t.rejectReasonLabel, hintText: t.rejectPaymentHint),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: Text(t.cancel)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => c.text.trim().isEmpty ? null : Navigator.pop(d, c.text.trim()),
            child: Text(t.rejectPayment),
          ),
        ],
      ),
    );
    if (reason == null || !context.mounted) return;
    if (await runWrite(context, () => api.post('/payment-proofs/${p['id']}/reject', {'reason': reason}))) onDone();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    if (rows.isEmpty) return EmptyState(icon: Icons.task_alt, message: t.noProofs);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final p in rows)
        Builder(builder: (context) {
          final occ = (p['occupants'] as Map?) ?? const {};
          final flat = (p['flats'] as Map?) ?? const {};
          final inv = p['invoices'] as Map?;
          final who = occ['name'] as String? ?? '';
          final what = inv == null ? t.deposit : '${inv['invoice_no']}${inv['period'] == null ? '' : ' · ${inv['period']}'}';
          final place = [(flat['properties'] as Map?)?['name'], (flat['blocks'] as Map?)?['name'], flat['number']].whereType<String>().join(' · ');
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: AppColors.primarySoft, borderRadius: BorderRadius.circular(AppShape.md)),
            child: Wrap(spacing: 16, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
              SizedBox(
                width: 320,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('$who · $place', style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text('$what · UTR ${p['utr']} · ${fmtDate(p['created_at'])}', style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                ]),
              ),
              Text(inr(p['amount'], detail: true), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              AiCheck(read: p['ai_read'] as Map?, flags: ((p['ai_flags'] as List?) ?? const []).cast<String>()),
              OutlinedButton.icon(
                icon: const Icon(Icons.image_outlined, size: 18),
                label: Text(t.viewScreenshot),
                onPressed: () => openStored(context, api, p['file_key'] as String),
              ),
              FilledButton.icon(
                key: ValueKey('approveProof-${p['id']}'),
                style: FilledButton.styleFrom(backgroundColor: AppColors.success),
                icon: const Icon(Icons.check, size: 18),
                label: Text(t.approvePayment),
                onPressed: () => _approve(context, p, who),
              ),
              OutlinedButton.icon(
                key: ValueKey('rejectProof-${p['id']}'),
                style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
                icon: const Icon(Icons.close, size: 18),
                label: Text(t.rejectPayment),
                onPressed: () => _reject(context, p),
              ),
            ]),
          );
        }),
    ]);
  }
}

/// ADR-038: what OpenAI read from the screenshot, checked against what the resident sent. Advisory: the owner decides.
class AiCheck extends StatelessWidget {
  const AiCheck({super.key, required this.read, required this.flags});

  final Map? read;
  final List<String> flags;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final r = read ?? const {};
    if (flags.isEmpty) {
      final seen = [
        if (r['utr'] != null) 'UTR ${r['utr']}',
        if (r['paidAt'] != null) '${r['paidAt']}'.replaceFirst('T', ' '),
        if (r['payeeUpi'] != null || r['payeeName'] != null) '→ ${r['payeeUpi'] ?? r['payeeName']}',
      ].join(' · ');
      return Tooltip(message: seen, child: StatusChip(t.aiVerified, ChipTone.success));
    }
    String label(String f) => switch (f) {
          'READ_FAILED' => t.aiReadFailed,
          'NOT_SUCCESS' => t.aiNotSuccess,
          'UTR_CHANGED' => t.aiUtrChanged('${r['utr']}'),
          'AMOUNT_CHANGED' => t.aiAmountChanged(r['amount'] is num ? inr(r['amount'], detail: true) : '?'),
          'PAYEE_MISMATCH' => t.aiPayeeMismatch('${r['payeeUpi']}'),
          'AMOUNT_NOT_BILL' => t.aiAmountNotBill,
          'DATE_OLD' => t.aiDateOld,
          _ => f,
        };
    const red = {'READ_FAILED', 'NOT_SUCCESS', 'PAYEE_MISMATCH'};
    return Wrap(spacing: 6, runSpacing: 6, children: [
      for (final f in flags) StatusChip(label(f), red.contains(f) ? ChipTone.danger : ChipTone.warning),
    ]);
  }
}

/// Settings → Billing: the UPI QR picture residents scan (saved at once, separate from the form's Save).
class UpiQrCard extends StatefulWidget {
  const UpiQrCard({super.key, required this.api, this.qrKey});

  final ApiClient api;
  final String? qrKey;

  @override
  State<UpiQrCard> createState() => _UpiQrCardState();
}

class _UpiQrCardState extends State<UpiQrCard> {
  late String? _key = widget.qrKey;
  String? _url;

  @override
  void initState() {
    super.initState();
    _preview();
  }

  Future<void> _preview() async {
    final k = _key;
    if (k == null) return setState(() => _url = null);
    try {
      final r = await widget.api.get('/files/download-url', query: {'key': k});
      if (mounted) setState(() => _url = r['url'] as String?);
    } on ApiFailure {
      if (mounted) setState(() => _url = null);
    }
  }

  Future<void> _set(String? key) async {
    if (await runWrite(context, () => widget.api.put('/settings/upi-qr', {'key': key}))) {
      _key = key;
      await _preview();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(t.upiQr, style: Theme.of(context).textTheme.titleMedium),
        Text(t.upiQrHint, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 140,
            height: 140,
            decoration: BoxDecoration(color: AppColors.surfaceAlt, borderRadius: BorderRadius.circular(AppShape.md)),
            child: _url == null
                ? const Icon(Icons.qr_code_2, size: 48, color: AppColors.textMuted)
                : ClipRRect(
                    borderRadius: BorderRadius.circular(AppShape.md),
                    child: Image.network(_url!, fit: BoxFit.contain, errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined)),
                  ),
          ),
          const SizedBox(width: 16),
          Wrap(direction: Axis.vertical, spacing: 8, children: [
            FilledButton.icon(
              key: const ValueKey('uploadQr'),
              icon: const Icon(Icons.upload_outlined, size: 18),
              label: Text(_key == null ? t.uploadQr : t.replaceQr),
              onPressed: () async {
                final f = await pickAndUpload(context, widget.api, 'qr', imagesOnly: true);
                if (f != null && mounted) await _set(f.key);
              },
            ),
            if (_key != null)
              TextButton.icon(
                icon: const Icon(Icons.delete_outline, size: 18),
                label: Text(t.removeQr),
                onPressed: () => _set(null),
              ),
          ]),
        ]),
      ]),
    );
  }
}
