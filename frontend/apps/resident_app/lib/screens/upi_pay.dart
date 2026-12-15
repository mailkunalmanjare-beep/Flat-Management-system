import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:ui_kit/web_io.dart';

import '../l10n/app_localizations.dart';
import '../resident_session.dart';
import 'widgets.dart';

/// ADR-037: each bill's (or the deposit's) latest UPI screenshot, keyed by invoice_id or deposit_id.
Future<Map<String, Rec>> loadProofs(String occupantId) async {
  final rows = (await db
          .from('payment_proofs')
          .select('invoice_id, deposit_id, amount, status, reject_reason, created_at')
          .eq('occupant_id', occupantId)
          .order('created_at', ascending: false))
      .cast<Rec>();
  final out = <String, Rec>{};
  for (final p in rows) {
    out.putIfAbsent((p['invoice_id'] ?? p['deposit_id']) as String, () => p);
  }
  return out;
}

bool proofWaiting(Rec? p) => p?['status'] == 'PENDING';

/// Replaces Pay now while the owner checks a screenshot; shows the owner's reason above Pay now after a rejection.
class ProofGate extends StatelessWidget {
  const ProofGate({super.key, required this.proof, required this.child});

  final Rec? proof;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    final p = proof;
    if (proofWaiting(p)) return StatusChip(t.waitingForOwner(inr(p!['amount'])), ChipTone.primary);
    if (p?['status'] != 'REJECTED') return child;
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
      Text(t.proofRejected(p!['reject_reason'] as String? ?? ''),
          textAlign: TextAlign.end, style: const TextStyle(fontSize: 12, color: AppColors.danger)),
      const SizedBox(height: 4),
      child,
    ]);
  }
}

/// ADR-037 Pay now without a gateway: the owner's UPI ID / QR, then the screenshot + UTR + amount for ONE bill
/// ([invoiceId]) or the deposit ([leaseId]). Returns true when the proof was sent (the owner still has to approve).
Future<bool> showUpiPay(BuildContext context, ResidentSession session,
    {String? invoiceId, String? leaseId, required String title, required num balance}) async {
  final settings = await db.from('org_settings').select('upi_id, upi_qr_key, allow_partial_payments').maybeSingle();
  String? qr;
  final key = settings?['upi_qr_key'] as String?;
  if (key != null) {
    try {
      qr = (await session.api.get('/resident/files', query: {'key': key}))['url'] as String?;
    } on ApiFailure {
      qr = null; // the UPI ID still works
    }
  }
  if (!context.mounted) return false;
  final sent = await Navigator.of(context).push<bool>(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => UpiPayScreen(
      session: session,
      invoiceId: invoiceId,
      leaseId: leaseId,
      title: title,
      balance: balance,
      upiId: settings?['upi_id'] as String? ?? '',
      qrUrl: qr,
      partial: settings?['allow_partial_payments'] == true && leaseId == null,
    ),
  ));
  return sent == true;
}

class UpiPayScreen extends StatefulWidget {
  const UpiPayScreen({
    super.key,
    required this.session,
    this.invoiceId,
    this.leaseId,
    required this.title,
    required this.balance,
    required this.upiId,
    this.qrUrl,
    this.partial = false,
    this.pick,
  });

  final ResidentSession session;
  final String? invoiceId, leaseId;
  final String title, upiId;
  final num balance;
  final String? qrUrl;
  final bool partial;

  /// Test seam: replaces the file picker + upload, returns the stored key.
  final Future<String?> Function()? pick;

  @override
  State<UpiPayScreen> createState() => _UpiPayScreenState();
}

class _UpiPayScreenState extends State<UpiPayScreen> {
  final _form = GlobalKey<FormState>();
  final _utr = TextEditingController();
  late final _amount = TextEditingController(text: widget.balance.toStringAsFixed(2));
  String? _fileKey, _fileName;
  bool _busy = false;

  /// ADR-038: what the AI read from the screenshot (null while none uploaded); [_reading] while it reads.
  Rec? _read;
  bool _reading = false;

  @override
  void dispose() {
    _utr.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _upload() async {
    String? key, name;
    if (widget.pick != null) {
      key = await widget.pick!();
      name = key?.split('/').last;
    } else {
      final f = await pickAndUpload(context, widget.session.api, 'proofs', imagesOnly: true);
      (key, name) = (f?.key, f?.name);
    }
    if (key == null || !mounted) return;
    setState(() {
      _fileKey = key;
      _fileName = name;
      _read = null;
      _reading = true;
    });
    // ADR-038: the server asks OpenAI to read it; the fields stay editable (the owner sees any change)
    Rec read;
    try {
      read = Map<String, dynamic>.from(await widget.session.api.post('/resident/payment-proofs/read', {'fileKey': key}) as Map);
    } on ApiFailure {
      read = const {'ok': false};
    }
    if (!mounted) return;
    setState(() {
      _reading = false;
      _read = read;
      if (read['ok'] == true) {
        if (read['utr'] is String) _utr.text = read['utr'] as String;
        if (widget.partial && read['amount'] is num) _amount.text = (read['amount'] as num).toStringAsFixed(2);
      }
    });
  }

  /// The line under the upload button: reading…, what was read, or why it couldn't be.
  Widget _readLine(AppLocalizations t) {
    if (_reading) {
      return Row(children: [
        const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
        const SizedBox(width: 8),
        Text(t.readingScreenshot),
      ]);
    }
    final r = _read;
    if (r == null) return const SizedBox();
    final (Color fg, Color bg, String text) = r['ok'] != true
        ? (AppColors.warning, AppColors.warningSoft, t.readFailed)
        : r['status'] != 'SUCCESS'
            ? (AppColors.danger, AppColors.dangerSoft, t.readNotSuccess)
            : (
                AppColors.success,
                AppColors.successSoft,
                t.readOk([
                  if (r['amount'] is num) inr(r['amount'], detail: true),
                  if (r['utr'] != null) 'UTR ${r['utr']}',
                  if (r['paidAt'] != null) '${r['paidAt']}'.replaceFirst('T', ' '),
                  if (r['payeeUpi'] != null || r['payeeName'] != null) '→ ${r['payeeUpi'] ?? r['payeeName']}',
                ].join(' · ')),
              );
    return Container(
      key: const ValueKey('readLine'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppShape.md)),
      child: Text(text, style: TextStyle(color: fg, fontSize: 13)),
    );
  }

  Future<void> _submit() async {
    final t = l10n(context);
    if (!_form.currentState!.validate()) return;
    if (_fileKey == null) {
      toast(context, t.uploadScreenshotFirst);
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.session.api.post('/resident/payment-proofs', {
        'invoiceId': ?widget.invoiceId,
        'leaseId': ?widget.leaseId,
        'amount': num.parse(_amount.text.trim()),
        'utr': _utr.text.trim(),
        'fileKey': _fileKey,
      });
      if (!mounted) return;
      toast(context, t.proofSent);
      Navigator.pop(context, true);
    } on ApiFailure catch (e) {
      if (mounted) toast(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    final link = Uri(scheme: 'upi', host: 'pay', queryParameters: {
      'pa': widget.upiId,
      'pn': 'Owner',
      'am': widget.balance.toStringAsFixed(2),
      'cu': 'INR',
      'tn': widget.title,
    }).toString();
    final step = Theme.of(context).textTheme.titleMedium;
    return Scaffold(
      appBar: AppBar(title: Text(t.payByUpi)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Form(
            key: _form,
            child: ListView(padding: const EdgeInsets.all(20), children: [
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(widget.title, style: const TextStyle(color: AppColors.textMuted)),
                  Text(inr(widget.balance, detail: true), style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 16),
                  Text('1. ${t.scanToPay}', style: step),
                  const SizedBox(height: 12),
                  if (widget.qrUrl != null)
                    Center(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppShape.md),
                        child: Image.network(widget.qrUrl!, key: const ValueKey('upiQr'), width: 240, height: 240, fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => const SizedBox()),
                      ),
                    ),
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(child: SelectableText(widget.upiId, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
                    TextButton.icon(
                      key: const ValueKey('copyUpi'),
                      icon: const Icon(Icons.copy, size: 18),
                      label: Text(t.copyUpi),
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: widget.upiId));
                        if (context.mounted) toast(context, t.upiCopied);
                      },
                    ),
                  ]),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.open_in_new, size: 18),
                    label: Text(t.openUpiApp),
                    onPressed: () => openUrl(link, sameTab: true),
                  ),
                ]),
              ),
              const SizedBox(height: 16),
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('2. ${t.iHavePaid}', style: step),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    key: const ValueKey('uploadScreenshot'),
                    icon: Icon(_fileKey == null ? Icons.upload_outlined : Icons.check_circle, size: 18,
                        color: _fileKey == null ? null : AppColors.success),
                    label: _fileName == null ? Text(t.uploadScreenshot, textAlign: TextAlign.center) : Text(_fileName!, overflow: TextOverflow.ellipsis),
                    onPressed: _busy || _reading ? null : _upload,
                  ),
                  const SizedBox(height: 8),
                  _readLine(t),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const ValueKey('utr'),
                    controller: _utr,
                    keyboardType: TextInputType.number,
                    maxLength: 12,
                    decoration: InputDecoration(labelText: t.utrLabel, helperText: t.utrHint),
                    validator: (v) => RegExp(r'^[0-9]{12}$').hasMatch(v?.trim() ?? '') ? null : t.utrInvalid,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    key: const ValueKey('amountPaid'),
                    controller: _amount,
                    enabled: widget.partial,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(labelText: t.amountPaid, prefixText: '₹ '),
                    validator: (v) {
                      final n = num.tryParse(v?.trim() ?? '');
                      return n == null || n <= 0 || n > widget.balance ? t.amountTooHigh(inr(widget.balance, detail: true)) : null;
                    },
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    key: const ValueKey('sendProof'),
                    onPressed: _busy || _reading ? null : _submit,
                    child: _busy
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : Text(t.sendForApproval, textAlign: TextAlign.center),
                  ),
                  const SizedBox(height: 8),
                  Text(t.upiPendingNote, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
