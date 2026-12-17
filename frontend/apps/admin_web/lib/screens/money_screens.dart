import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';
import 'package:ui_kit/web_io.dart';

import '../l10n/app_localizations.dart';
import 'billing_dialogs.dart';
import 'common.dart';
import 'payment_proofs.dart';
import 'occupant_kyc.dart';
import 'flat_screen.dart';
import 'occupant_dialogs.dart';
import 'shell.dart';

const _flatJoin = 'flats(number,property_id,blocks(name),properties(name))';

/// Status filter chips above a list.
Widget filterChips(BuildContext context, List<String?> values, String? selected, ValueChanged<String?> onSelected) {
  final t = AppLocalizations.of(context);
  final chips = [
    for (final v in values)
      ChoiceChip(label: Text(v == null ? t.all : t.enumLabel(v)), selected: selected == v, onSelected: (_) => onSelected(v)),
  ];
  // one line to swipe on phones instead of three lines above the list
  return isPhone(context)
      ? SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(spacing: 8, children: chips))
      : Wrap(spacing: 8, children: chips);
}

/// P1-OCC-01/07/08 occupants across all flats; leases ending soon flagged.
class OccupantsScreen extends StatefulWidget {
  const OccupantsScreen({super.key, required this.session});

  final AppSession session;

  @override
  State<OccupantsScreen> createState() => _OccupantsScreenState();
}

/// P1-OCC Occupants: a full-width list (name + mobile, flat, rent and payment day, this month, deposit, KYC, call) with
/// search and status filter. A row opens the tenant's own page (`/occupants/:id`); Back returns here with the filter kept.
class _OccupantsScreenState extends State<OccupantsScreen> {
  String? _status = 'ACTIVE';
  String _q = '';

  /// ADR-036: only active tenants whose KYC waits for the owner.
  bool _kycReview = false;
  late Future<List<Rec>> Function() _load = _query;

  Future<List<Rec>> _query() async {
    final now = DateTime.now();
    var q = db
        .from('occupants')
        .select('*,$_flatJoin,leases(end_date,status,monthly_rent,due_day,deposits(status,amount,received)),'
            'invoices(id,kind,period,total,amount_paid,status,due_date,grace_days)')
        .isFilter('deleted_at', null)
        // only bills that can belong to this month (period this month, or a one-time bill due from last month on)
        .gte('invoices.due_date', isoDate(DateTime(now.year, now.month - 1)));
    if (_kycReview) {
      q = q.eq('status', 'ACTIVE').eq('kyc_status', 'SUBMITTED');
    } else if (_status != null) {
      q = q.eq('status', _status!);
    }
    return (await q.order('name')).cast<Rec>();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final api = widget.session.api;
    return AdminShell(
      session: widget.session,
      title: t.navOccupants,
      actions: [
        primary(t.addOccupant, Icons.person_add_alt, () async {
          if (await occupantDialog(context, api)) setState(() => _load = () => _query());
        }),
      ],
      child: Loaded<List<Rec>>(
        cacheKey: 'occupants:$_status:$_kycReview',
        load: _load,
        builder: (context, all, reload) {
          final q = _q.trim().toLowerCase();
          final rows = q.isEmpty
              ? all
              : all.where((o) {
                  final f = o['flats'] as Rec;
                  return [o['name'], o['phone'], o['email'], flatLabel(f), (f['properties'] as Map)['name']]
                      .any((s) => '${s ?? ''}'.toLowerCase().contains(q));
                }).toList();
          return ListView(padding: panelPaddingOf(context), children: [
            Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
              filterBox(
                context,
                420,
                TextField(
                  decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: t.searchOccupantsHint, isDense: true),
                  onChanged: (v) => setState(() => _q = v),
                ),
              ),
              filterChips(context, const ['ACTIVE', 'MOVED_OUT', null], _kycReview ? '' : _status, (v) => setState(() {
                    _status = v;
                    _kycReview = false;
                    _load = () => _query();
                  })),
              ChoiceChip(
                key: const ValueKey('kycReviewFilter'),
                avatar: const Icon(Icons.verified_user_outlined, size: 18),
                label: Text(t.kycToReviewFilter),
                selected: _kycReview,
                onSelected: (on) => setState(() {
                  _kycReview = on;
                  _load = () => _query();
                }),
              ),
            ]),
            const SizedBox(height: 16),
            if (rows.isEmpty)
              EmptyState(icon: Icons.people_outline, message: t.noOccupants)
            else
              AppCard(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(children: [
                  for (final (i, o) in rows.indexed) ...[
                    if (i > 0) const Divider(height: 1, color: AppColors.divider),
                    OccupantRow(o: o, onTap: () => context.push('/occupants/${o['id']}').then((_) => reload())),
                  ],
                ]),
              ),
          ]);
        },
      ),
    );
  }
}

/// One occupant line: avatar · name + mobile · flat + property · rent and payment day · chips · call · open.
class OccupantRow extends StatelessWidget {
  const OccupantRow({super.key, required this.o, required this.onTap});

  final Rec o;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final f = o['flats'] as Rec;
    final phone = o['phone'] as String?;
    final lease = (o['leases'] as List? ?? const []).cast<Rec>().where((l) => l['status'] == 'ACTIVE').firstOrNull;
    final now = DateTime.now();
    final dep = lease?['deposits'];
    final deposit = dep is List ? dep.firstOrNull as Rec? : dep as Rec?;
    final month =
        lease == null ? null : monthTracker(now.year, (o['invoices'] as List? ?? const []).cast<Rec>(), const [], now)[now.month - 1].state;
    final narrow = MediaQuery.sizeOf(context).width < 900;
    const muted = TextStyle(fontSize: 12, color: AppColors.textMuted);
    final flat = '${flatLabel(f)} · ${(f['properties'] as Map)['name']}';
    final chips = [
      if (o['status'] == 'MOVED_OUT')
        StatusChip(t.enumLabel('MOVED_OUT'), ChipTone.neutral)
      else if (month != null)
        StatusChip(monthStateLabel(t, month), monthTone(month)),
      if (deposit != null && num2(deposit['amount']) > 0 && num2(deposit['received']) < num2(deposit['amount']))
        StatusChip(t.depositDueChip, ChipTone.warning),
      if (o['kind'] != 'FAMILY') kycChip(t, o),
    ];
    final small = isPhone(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: small ? const EdgeInsets.fromLTRB(14, 10, 2, 10) : const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(crossAxisAlignment: small ? CrossAxisAlignment.start : CrossAxisAlignment.center, children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: AppColors.primarySoft,
            child: Text((o['name'] as String).characters.first.toUpperCase(),
                style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w600, fontSize: 13)),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 4,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(o['name'] as String, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
              if (small) ...[
                Text(flat, style: muted),
                if (lease != null) Text('${inr(lease['monthly_rent'])} · ${t.paymentDayShort} ${ordinal(lease['due_day'] as int)}', style: const TextStyle(fontSize: 13)),
                const SizedBox(height: 6),
                Wrap(spacing: 4, runSpacing: 4, children: chips),
              ] else
                Text(narrow ? '${phone ?? '—'} · $flat' : phone ?? '—', maxLines: 1, overflow: TextOverflow.ellipsis, style: muted),
            ]),
          ),
          if (!narrow)
            Expanded(
              flex: 3,
              child: Text(flat, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
            ),
          if (!small) Expanded(
            flex: 3,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(lease == null ? '—' : inr(lease['monthly_rent']), style: const TextStyle(fontWeight: FontWeight.w500)),
              if (lease != null) Text('${t.paymentDayShort} ${ordinal(lease['due_day'] as int)}', style: muted),
            ]),
          ),
          if (!small)
            Expanded(
              flex: 4,
              child: Wrap(spacing: 4, runSpacing: 4, children: chips),
            ),
          SizedBox(
            width: small ? 48 : 44,
            child: phone == null || phone.isEmpty
                ? null
                : IconButton(
                    key: ValueKey('call${o['id']}'),
                    tooltip: t.callTip,
                    icon: const Icon(Icons.call_outlined, color: AppColors.success),
                    onPressed: () => openUrl('tel:$phone', sameTab: true),
                  ),
          ),
          if (!small) const Icon(Icons.chevron_right, color: AppColors.textMuted, size: 20),
        ]),
      ),
    );
  }
}

/// P1-BILL invoices list: status filter, Generate now, ad hoc.
class InvoicesScreen extends StatefulWidget {
  const InvoicesScreen({super.key, required this.session});

  final AppSession session;

  @override
  State<InvoicesScreen> createState() => _InvoicesScreenState();
}

class _InvoicesScreenState extends State<InvoicesScreen> {
  String? _status;
  late Future<List<Rec>> Function() _load = _query;

  Future<List<Rec>> _query() async {
    var q = db.from('invoices').select('*,$_flatJoin');
    if (_status != null) q = q.eq('status', _status!);
    // ponytail: newest 300; add paging (PageResponse) when an org passes that per filter
    return (await q.order('issue_date', ascending: false).order('invoice_no', ascending: false).limit(300)).cast<Rec>();
  }

  void _reload() => setState(() => _load = () => _query());

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final api = widget.session.api;
    return AdminShell(
      session: widget.session,
      title: t.navInvoices,
      actions: [
        secondary(t.adhocInvoice, Icons.receipt_outlined, () async {
          if (await adhocDialog(context, api)) _reload();
        }),
        const SizedBox(width: 8),
        primary(t.generateInvoices, Icons.auto_awesome_outlined, () async {
          final props = (await db.from('properties').select('id,name').isFilter('deleted_at', null).order('name')).cast<Rec>();
          if (context.mounted && await generateDialog(context, api, props)) _reload();
        }),
      ],
      child: Loaded<List<Rec>>(
        cacheKey: 'invoices:$_status',
        load: _load,
        builder: (context, rows, reload) => ListView(
          padding: panelPaddingOf(context),
          children: [
            filterChips(context, const [null, 'UNPAID', 'PARTIAL', 'OVERDUE', 'PAID', 'CANCELLED'], _status, (v) {
              _status = v;
              _reload();
            }),
            const SizedBox(height: 12),
            invoiceTable(context, api, rows, reload),
          ],
        ),
      ),
    );
  }
}

/// uiux.md "Invoice detail": totals, lines, payments; record payment · link · PDF · cancel.
class InvoiceScreen extends StatelessWidget {
  const InvoiceScreen({super.key, required this.session, required this.invoiceId});

  final AppSession session;
  final String invoiceId;

  Future<(Rec, List<Rec>, List<Rec>)> _load() async {
    final r = await Future.wait([
      db.from('invoices').select('*,$_flatJoin,occupants(name,phone)').eq('id', invoiceId).single(),
      db.from('invoice_items').select().eq('invoice_id', invoiceId).order('charge_type'),
      db.from('payments').select().eq('invoice_id', invoiceId).order('paid_at'),
    ]);
    return (r[0] as Rec, (r[1] as List).cast<Rec>(), (r[2] as List).cast<Rec>());
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final api = session.api;
    return Loaded(
      cacheKey: 'invoice:$invoiceId',
      page: (session, t.navInvoices),
      load: _load,
      builder: (context, data, reload) {
        final (inv, items, payments) = data;
        final open = const ['UNPAID', 'PARTIAL', 'OVERDUE'].contains(inv['status']);
        final balance = num2(inv['total']) - num2(inv['amount_paid']);
        Future<void> after(Future<bool> a) async {
          if (await a) reload();
        }

        final actions = [
            if (open) primary(t.recordPayment, Icons.payments_outlined, () => after(recordPaymentDialog(context, api, inv))),
            const SizedBox(width: 8),
            if (open) secondary(t.sendPaymentLink, Icons.link, () => paymentLinkDialog(context, api, inv)),
            const SizedBox(width: 8),
            secondary(
              t.downloadPdf,
              Icons.picture_as_pdf_outlined,
              () => openPdf(context, api, '/invoices/$invoiceId/pdf', inv['invoice_no'] as String),
            ),
            if (inv['status'] == 'UNPAID' || inv['status'] == 'OVERDUE' && num2(inv['amount_paid']) == 0)
              IconButton(
                tooltip: t.cancelInvoice,
                onPressed: () => after(cancelInvoiceDialog(context, api, inv)),
                icon: const Icon(Icons.block, color: AppColors.danger),
              ),
          ];
        return AdminShell(
          session: session,
          title: inv['invoice_no'] as String,
          actions: isPhone(context) ? const [] : actions,
          child: ListView(
            padding: panelPaddingOf(context),
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            style: TextButton.styleFrom(alignment: Alignment.centerLeft, padding: EdgeInsets.zero),
                            onPressed: () => openPage(context, '/flats/${inv['flat_id']}'),
                            child: Text(
                              '${((inv['flats'] as Map)['properties'] as Map)['name']} · ${flatLabel(inv['flats'] as Rec)}'
                              '${inv['occupants'] == null ? '' : ' · ${(inv['occupants'] as Map)['name']}'}',
                            ),
                          ),
                        ),
                        chip(context, inv['status'] as String, invoiceTone),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 24,
                      runSpacing: 16,
                      children: [
                        fact(
                          context,
                          t.period,
                          inv['period'] == null ? t.enumLabel(inv['kind'] as String) : fmtPeriod(inv['period'] as String),
                        ),
                        fact(context, t.issueDate, fmtDate(inv['issue_date'])),
                        fact(context, t.dueDate, fmtDate(inv['due_date'])),
                        fact(context, t.total, inr(inv['total'], detail: true)),
                        fact(context, t.paid, inr(inv['amount_paid'], detail: true)),
                        fact(context, t.balance, inr(balance, detail: true), color: inv['status'] == 'OVERDUE' ? AppColors.danger : null),
                      ],
                    ),
                    if (inv['cancel_reason'] != null) ...[const SizedBox(height: 12), Text('${t.reason}: ${inv['cancel_reason']}')],
                  ],
                ),
              ),
              if (isPhone(context)) const SizedBox(height: 12),
              phoneActions(context, actions),
              sectionTitle(context, t.lines),
              TableCard(
                phoneTrailing: 3,
                columns: [t.description, t.qty, t.rate, t.amount],
                numeric: const {1, 2, 3},
                rows: [
                  for (final i in items)
                    [
                      Text(i['description'] as String),
                      Text('${i['qty']}'),
                      Text(inr(i['rate'], detail: true)),
                      Text(inr(i['amount'], detail: true)),
                    ],
                ],
              ),
              sectionTitle(context, t.navPayments),
              paymentTable(context, api, payments, reload),
            ],
          ),
        );
      },
    );
  }
}

/// P1-PAY-06 payment history for the org.
class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({super.key, required this.session});

  final AppSession session;

  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

/// All payments, or (ADR-037) the residents' UPI screenshots waiting for approval.
class _PaymentsScreenState extends State<PaymentsScreen> {
  bool _toApprove = false;
  int _tick = 0;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final session = widget.session;
    return AdminShell(
      session: session,
      title: t.navPayments,
      child: Loaded<(List<Rec>, int)>(
        key: ValueKey(_tick),
        cacheKey: 'payments',
        load: () async {
          final r = await Future.wait<List>([
            db.from('payments').select('*,$_flatJoin').order('paid_at', ascending: false).limit(300),
            db.from('payment_proofs').select('id').eq('status', 'PENDING'),
          ]);
          return (r[0].cast<Rec>(), r[1].length);
        },
        builder: (context, data, reload) {
          final (rows, waiting) = data;
          return Padding(
            padding: panelPaddingOf(context),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Wrap(spacing: 8, children: [
                ChoiceChip(label: Text(t.allPayments), selected: !_toApprove, onSelected: (_) => setState(() => _toApprove = false)),
                ChoiceChip(
                  key: const ValueKey('toApprove'),
                  label: Text(t.toApprove(waiting)),
                  selected: _toApprove,
                  onSelected: (_) => setState(() => _toApprove = true),
                ),
              ]),
              const SizedBox(height: 16),
              Expanded(
                child: _toApprove
                    ? SingleChildScrollView(child: ProofList(api: session.api, onDone: () => setState(() => _tick++)))
                    : paymentTable(context, session.api, rows, reload, showFlat: true),
              ),
            ]),
          );
        },
      ),
    );
  }
}

const expenseCategories = ['REPAIR', 'ELECTRICITY', 'WATER', 'SALARY', 'TAX', 'CLEANING', 'SECURITY', 'OTHER'];

/// P1-EXP-01..03 expenses with bill attachment, filters and total.
class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key, required this.session});

  final AppSession session;

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  String? _category;
  String _month = isoMonth(DateTime.now());
  late Future<(List<Rec>, List<Rec>)> Function() _load = _query;

  Future<(List<Rec>, List<Rec>)> _query() async {
    final start = DateTime.parse('$_month-01');
    var q = db
        .from('expenses')
        .select('*,properties(name)')
        .isFilter('deleted_at', null)
        .gte('expense_date', isoDate(start))
        .lt('expense_date', isoDate(DateTime(start.year, start.month + 1)));
    if (_category != null) q = q.eq('category', _category!);
    final r = await Future.wait([
      q.order('expense_date', ascending: false),
      db.from('properties').select('id,name').isFilter('deleted_at', null).order('name'),
    ]);
    return ((r[0] as List).cast<Rec>(), (r[1] as List).cast<Rec>());
  }

  void _reload() => setState(() => _load = () => _query());

  Future<bool> _dialog(List<Rec> properties, {Rec? e}) {
    final t = AppLocalizations.of(context);
    final api = widget.session.api;
    final amount = TextEditingController(text: e?['amount']?.toString());
    final vendor = TextEditingController(text: e?['vendor_name'] as String?);
    final note = TextEditingController(text: e?['note'] as String?);
    String? property = e?['property_id'] as String? ?? (properties.length == 1 ? properties.first['id'] as String : null);
    String? category = e?['category'] as String?;
    DateTime? date = e == null ? DateTime.now() : DateTime.parse(e['expense_date'] as String);
    String? billKey = e?['bill_key'] as String?;
    String? billName = billKey == null ? null : t.billAttached;
    return showFormDialog(
      context,
      title: e == null ? t.addExpense : t.editExpense,
      fields: (set) => [
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: property,
          decoration: InputDecoration(labelText: t.property),
          items: [for (final p in properties) DropdownMenuItem(value: p['id'] as String, child: Text(p['name'] as String))],
          onChanged: (v) => set(() => property = v),
          validator: (v) => v == null ? t.required : null,
        ),
        enumField(context, t.category, category, expenseCategories, (v) => set(() => category = v)),
        textField(amount, t.amount, prefix: '₹ ', keyboard: TextInputType.number, validator: (v) => moneyText(context, v)),
        dateField(context, t.date, date, (d) => set(() => date = d), last: DateTime.now()),
        textField(vendor, t.vendorOptional),
        textField(note, t.noteOptional),
        OutlinedButton.icon(
          onPressed: () async {
            final f = await pickAndUpload(context, api, 'expenses');
            if (f != null) set(() => (billKey, billName) = (f.key, f.name));
          },
          icon: const Icon(Icons.upload_file),
          label: Text(billName ?? t.attachBill),
        ),
      ],
      onSave: () async {
        final body = {
          'propertyId': property,
          'category': category,
          'amount': amountOf(amount),
          'expenseDate': isoDate(date!),
          'vendorName': vendor.text,
          'note': note.text,
          'billKey': billKey,
        };
        e == null ? await api.post('/expenses', body) : await api.put('/expenses/${e['id']}', body);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final api = widget.session.api;
    final now = DateTime.now();
    return AdminShell(
      session: widget.session,
      title: t.navExpenses,
      child: Loaded(
        cacheKey: 'expenses:$_category:$_month',
        load: _load,
        builder: (context, data, reload) {
          final (rows, properties) = data;
          final total = rows.fold<double>(0, (a, e) => a + num2(e['amount']));
          return ListView(
            padding: panelPaddingOf(context),
            children: [
              Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  halfBox(
                    context,
                    180,
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: _month,
                      decoration: InputDecoration(labelText: t.month),
                      items: [
                        for (var i = 0; i < 24; i++)
                          DropdownMenuItem(
                            value: isoMonth(DateTime(now.year, now.month - i)),
                            child: Text(fmtPeriod(isoMonth(DateTime(now.year, now.month - i)))),
                          ),
                      ],
                      onChanged: (v) {
                        _month = v!;
                        _reload();
                      },
                    ),
                  ),
                  halfBox(
                    context,
                    200,
                    DropdownButtonFormField<String?>(
                      isExpanded: true,
                      initialValue: _category,
                      decoration: InputDecoration(labelText: t.category),
                      items: [
                        DropdownMenuItem(value: null, child: Text(t.all)),
                        for (final c in expenseCategories) DropdownMenuItem(value: c, child: Text(t.enumLabel(c))),
                      ],
                      onChanged: (v) {
                        _category = v;
                        _reload();
                      },
                    ),
                  ),
                  fact(context, t.total, inr(total, detail: true)),
                  primary(
                    t.addExpense,
                    Icons.add,
                    properties.isEmpty
                        ? null
                        : () async {
                            if (await _dialog(properties)) _reload();
                          },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (rows.isEmpty)
                EmptyState(icon: Icons.account_balance_wallet_outlined, message: t.noExpenses)
              else
                TableCard(
                  phoneTitle: 2,
                  phoneTrailing: 4,
                  flex: const [3, 4, 3, 4, 3, 4], // room for three buttons
                  columns: [t.date, t.property, t.category, t.vendorOptional, t.amount, ''],
                  numeric: const {4},
                  rows: [
                    for (final e in rows)
                      [
                        Text(fmtDate(e['expense_date'])),
                        Text((e['properties'] as Map)['name'] as String),
                        Text(t.enumLabel(e['category'] as String)),
                        Text(e['vendor_name'] as String? ?? '—'),
                        Text(inr(e['amount'], detail: true)),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (e['bill_key'] != null)
                              IconButton(
                                tooltip: t.bill,
                                onPressed: () => openStored(context, api, e['bill_key'] as String),
                                icon: const Icon(Icons.attach_file),
                              ),
                            IconButton(
                              tooltip: t.edit,
                              onPressed: () async {
                                if (await _dialog(properties, e: e)) _reload();
                              },
                              icon: const Icon(Icons.edit_outlined),
                            ),
                            IconButton(
                              tooltip: t.remove,
                              onPressed: () async {
                                if (await confirm(context, t.removeExpenseConfirm, t.remove) && context.mounted) {
                                  if (await runWrite(context, () => api.delete('/expenses/${e['id']}'))) _reload();
                                }
                              },
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ],
                        ),
                      ],
                  ],
                ),
            ],
          );
        },
      ),
    );
  }
}
