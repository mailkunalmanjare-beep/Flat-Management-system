import 'dart:math';

import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import '../web_io.dart';
import 'shell.dart';

/// Data API (reads under RLS, ADR-012). Writes go to Spring through [ApiClient].
SupabaseClient get db => Supabase.instance.client;

typedef Rec = Map<String, dynamic>;

/// Loads once, shows a spinner / error with retry / the content. [reload] re-runs [load].
/// With [cacheKey] the last result shows instantly when the page is opened again and is refreshed in the
/// background (the database is a few hundred ms away). Put every filter that changes the data into the key.
class Loaded<T> extends StatefulWidget {
  const Loaded({super.key, required this.load, required this.builder, this.cacheKey});

  final Future<T> Function() load;
  final String? cacheKey;
  final Widget Function(BuildContext context, T data, VoidCallback reload) builder;

  @override
  State<Loaded<T>> createState() => _LoadedState<T>();
}

/// Last data per signed-in user + [Loaded.cacheKey], for this browser tab.
final _pageCache = <String, Object?>{};

/// The same cache for pages on a plain FutureBuilder: wrap the load in [remember] and pass [recalled] as `initialData`,
/// so the page shows its last data at once while the fresh copy loads.
Future<T> remember<T>(String key, Future<T> f) {
  f.then<void>((v) => _pageCache['${db.auth.currentUser?.id}:$key'] = v, onError: (_) {});
  return f;
}

T? recalled<T>(String key) {
  final v = _pageCache['${db.auth.currentUser?.id}:$key'];
  return v is T ? v : null;
}

class _LoadedState<T> extends State<Loaded<T>> {
  late Future<T> _future = _fetch();

  /// [cached] false after a save: wait for the fresh data instead of flashing the old copy.
  Future<T> _fetch({bool cached = true}) {
    final key = widget.cacheKey == null ? null : '${db.auth.currentUser?.id}:${widget.cacheKey}';
    final f = widget.load();
    if (key == null) return f;
    f.then<void>((v) => _pageCache[key] = v, onError: (_) {});
    final hit = _pageCache[key];
    if (cached && hit is T) {
      // show the cached copy now; swap in the fresh one when it arrives
      f.then<void>((v) {
        if (mounted) {
          setState(() {
            _future = Future.value(v);
          });
        }
      }, onError: (_) {});
      return Future.value(hit);
    }
    return f;
  }

  void _reload() => setState(() {
        _future = _fetch(cached: false);
      });

  @override
  void didUpdateWidget(covariant Loaded<T> old) {
    super.didUpdateWidget(old);
    if (old.load != widget.load) _future = _fetch();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
        future: _future,
        builder: (context, s) {
          if (s.hasError) return loadError(context, s.error!, _reload);
          if (!s.hasData) return const Center(child: Padding(padding: EdgeInsets.all(48), child: CircularProgressIndicator()));
          return widget.builder(context, s.data as T, _reload);
        },
      );
}

/// Page body padding used by every list page (the panel's 28 px inset).
const pagePadding = panelPadding;

/// A dialog with a form: validates, runs [onSave] (API errors shown inline, dialog stays open), pops true on success.
Future<bool> showFormDialog(
  BuildContext context, {
  required String title,
  required List<Widget> Function(StateSetter setState) fields,
  required Future<void> Function() onSave,
  String? saveLabel,
  bool danger = false,
  double width = 480,
}) async {
  final t = AppLocalizations.of(context);
  final form = GlobalKey<FormState>();
  var busy = false;
  ApiFailure? error;
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: width,
          child: Form(
            key: form,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final f in fields(set)) Padding(padding: const EdgeInsets.only(bottom: 12), child: f),
                if (error != null) ErrorBanner(error!.message, traceId: error!.traceId),
              ]),
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: busy ? null : () => Navigator.pop(c, false), child: Text(t.cancel)),
          FilledButton(
            style: danger ? FilledButton.styleFrom(backgroundColor: AppColors.danger) : null,
            onPressed: busy
                ? null
                : () async {
                    if (!form.currentState!.validate()) return;
                    set(() => (busy, error) = (true, null));
                    try {
                      await onSave();
                      if (c.mounted) Navigator.pop(c, true);
                    } on ApiFailure catch (e) {
                      set(() => (busy, error) = (false, e));
                    }
                  },
            child: busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : Text(saveLabel ?? t.save),
          ),
        ],
      ),
    ),
  );
  return ok ?? false;
}

/// Text field with a label above-style decoration and an optional validator.
Widget textField(TextEditingController c, String label,
        {String? Function(String?)? validator, TextInputType? keyboard, int maxLines = 1, String? hint, String? prefix, bool obscure = false}) =>
    TextFormField(
      controller: c,
      obscureText: obscure,
      keyboardType: keyboard,
      maxLines: maxLines,
      decoration: InputDecoration(labelText: label, hintText: hint, prefixText: prefix),
      validator: validator,
    );

/// Dropdown over enum values, labels from [enumLabel].
Widget enumField(BuildContext context, String label, String? value, List<String> values, ValueChanged<String?> onChanged,
        {bool required = true}) =>
    DropdownButtonFormField<String>(
      initialValue: value,
      decoration: InputDecoration(labelText: label),
      items: [for (final v in values) DropdownMenuItem(value: v, child: Text(AppLocalizations.of(context).enumLabel(v)))],
      onChanged: onChanged,
      validator: required ? (v) => v == null ? AppLocalizations.of(context).required : null : null,
    );

/// Date picker field showing DD MMM YYYY.
Widget dateField(BuildContext context, String label, DateTime? value, ValueChanged<DateTime> onPicked,
    {DateTime? first, DateTime? last, bool required = true}) {
  final t = AppLocalizations.of(context);
  return FormField<DateTime>(
    initialValue: value,
    validator: required ? (_) => value == null ? t.required : null : null,
    builder: (state) => InkWell(
      onTap: () async {
        final d = await showDatePicker(
          context: context,
          initialDate: value ?? DateTime.now(),
          firstDate: first ?? DateTime(2000),
          lastDate: last ?? DateTime(2100),
        );
        if (d != null) {
          onPicked(d);
          state.didChange(d);
        }
      },
      child: InputDecorator(
        decoration: InputDecoration(labelText: label, errorText: state.errorText, suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18)),
        child: Text(value == null ? '' : fmtDate(value)),
      ),
    ),
  );
}

String? requiredText(BuildContext context, String? v) => (v == null || v.trim().isEmpty) ? AppLocalizations.of(context).required : null;

String? moneyText(BuildContext context, String? v, {bool allowZero = false}) {
  final n = double.tryParse((v ?? '').replaceAll(',', ''));
  if (n == null || n < 0 || (!allowZero && n == 0)) return AppLocalizations.of(context).invalidAmount;
  return null;
}

/// Amount as the API wants it: a plain decimal string, never a double (money stays exact).
String amountOf(TextEditingController c) => c.text.replaceAll(',', '').trim();

/// One random key per user action, sent as Idempotency-Key.
String newIdempotencyKey() {
  final r = Random.secure();
  return List.generate(16, (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0')).join();
}

/// PDF from Spring, opened in a new tab.
Future<void> openPdf(BuildContext context, ApiClient api, String path, String name) =>
    runWrite(context, () async => saveBytes('$name.pdf', await api.getBytes(path), 'application/pdf', open: true));

/// Picks a PDF/JPG/PNG, uploads it to Supabase Storage with a signed URL, returns (key, file name).
/// [maxBytes]: refuse bigger files before uploading ([tooLarge] is the message).
Future<({String key, String name})?> pickAndUpload(BuildContext context, ApiClient api, String kind,
    {bool imagesOnly = false, int? maxBytes, String? tooLarge}) async {
  final f = await pickFile(imagesOnly ? '.jpg,.jpeg,.png' : '.pdf,.jpg,.jpeg,.png');
  final lower = f.name.toLowerCase();
  final type = lower.endsWith('.pdf') ? 'application/pdf' : lower.endsWith('.png') ? 'image/png' : 'image/jpeg';
  ({String key, String name})? out;
  if (!context.mounted) return null;
  await runWrite(context, () async {
    if (maxBytes != null && f.bytes.length > maxBytes) throw ApiFailure('FILE_TOO_LARGE', tooLarge ?? '');
    final u = await api.post('/files/upload-url', {'kind': kind, 'contentType': type, 'size': f.bytes.length});
    await api.putToStorage(u['url'] as String, f.bytes, type);
    out = (key: u['key'] as String, name: f.name);
  });
  return out;
}

/// Opens a stored file in a new tab (short-lived signed URL).
Future<void> openStored(BuildContext context, ApiClient api, String key) => runWrite(context, () async {
      final r = await api.get('/files/download-url', query: {'key': key});
      openUrl(r['url'] as String);
    });

ChipTone invoiceTone(String s) => switch (s) {
      'PAID' => ChipTone.success,
      'OVERDUE' => ChipTone.danger,
      'CANCELLED' => ChipTone.neutral,
      _ => ChipTone.warning,
    };

ChipTone complaintTone(String s) => switch (s) {
      'OPEN' => ChipTone.warning,
      'IN_PROGRESS' => ChipTone.primary,
      'RESOLVED' => ChipTone.success,
      'REOPENED' => ChipTone.danger,
      _ => ChipTone.neutral,
    };

ChipTone messageTone(String s) => switch (s) {
      'SENT' => ChipTone.primary,
      'DELIVERED' => ChipTone.success,
      'FAILED' => ChipTone.danger,
      _ => ChipTone.neutral,
    };

/// Status pill with the localized label (colour never alone, uiux.md §4).
Widget chip(BuildContext context, String status, ChipTone Function(String) tone) =>
    StatusChip(AppLocalizations.of(context).enumLabel(status), tone(status));

/// "A-101" from a flats row with blocks(name).
String flatLabel(Rec? f) {
  if (f == null) return '—';
  final block = (f['blocks'] as Map?)?['name'];
  return block == null ? f['number'] as String : '$block-${f['number']}';
}

/// Call + WhatsApp buttons for an occupant (dashboard lists). Nothing when there is no phone.
/// WhatsApp opens a chat with [message] typed in; the owner presses send in WhatsApp.
Widget contactButtons(BuildContext context, String? phone, String message) {
  if (phone == null || phone.isEmpty) return const SizedBox.shrink();
  final t = AppLocalizations.of(context);
  return Row(mainAxisSize: MainAxisSize.min, children: [
    IconButton(
      tooltip: t.callTip,
      icon: const Icon(Icons.call_outlined, color: AppColors.success),
      onPressed: () => openUrl('tel:$phone', sameTab: true),
    ),
    IconButton(
      tooltip: t.whatsappTip,
      icon: const Icon(Icons.chat_outlined, color: AppColors.primary),
      onPressed: () => openUrl('https://wa.me/${phone.replaceAll('+', '')}?text=${Uri.encodeComponent(message)}'),
    ),
  ]);
}

/// Section title used inside pages.
Widget sectionTitle(BuildContext context, String text, {List<Widget> actions = const []}) => Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 12),
      child: Row(children: [
        Expanded(child: Text(text, style: Theme.of(context).textTheme.titleMedium)),
        ...actions,
      ]),
    );

/// A label/value pair used in fact rows.
Widget fact(BuildContext context, String label, String value, {Color? color}) {
  final text = Theme.of(context).textTheme;
  return SizedBox(
    width: 170,
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: text.bodySmall?.copyWith(color: AppColors.textMuted)),
      const SizedBox(height: 4),
      Text(value, style: text.titleMedium?.copyWith(color: color)),
    ]),
  );
}

/// Small blue secondary button (uiux.md SecondaryButton).
Widget secondary(String label, IconData icon, VoidCallback? onPressed) => FilledButton.tonalIcon(
      style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label),
    );

Widget primary(String label, IconData icon, VoidCallback? onPressed) => FilledButton.icon(
      style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label),
    );

/// Month tracker columns and status words (P2-RBL tracker, owner side).
TrackerLabels trackerLabels(AppLocalizations t) => TrackerLabels(
      month: t.trkMonth,
      billed: t.trkBilled,
      paid: t.trkPaid,
      balance: t.trkBalance,
      dueDate: t.trkDue,
      paidOn: t.trkPaidOn,
      status: t.trkStatus,
      receipt: t.trkReceipt,
      late: t.trkLate,
      state: (s) => monthStateLabel(t, s),
    );

String monthStateLabel(AppLocalizations t, MonthState s) => switch (s) {
      MonthState.paid => t.trkStPaid,
      MonthState.partPaid => t.trkStPart,
      MonthState.notPaid => t.trkStNotPaid,
      MonthState.overdue => t.trkStOverdue,
      MonthState.upcoming => t.trkStUpcoming,
      MonthState.noBill => t.trkStNoBill,
    };

/// "₹X of ₹Y received" or the deposit status word.
String depositLabel(AppLocalizations t, Rec? dep) {
  if (dep == null) return '—';
  if (dep['status'] != 'PENDING' && num2(dep['received']) >= num2(dep['amount'])) return t.enumLabel(dep['status'] as String);
  return t.depositState(inr(dep['received']), inr(dep['amount']));
}
