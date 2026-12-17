import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:ui_kit/ui_kit.dart';

import '../data/properties.dart';
import '../l10n/app_localizations.dart';
import 'billing_dialogs.dart';
import 'common.dart';
import 'payment_proofs.dart';
import 'occupant_kyc.dart';
import 'occupant_dialogs.dart';
import 'property_screen.dart';
import 'shell.dart';

/// Everything about one flat, read in one go from the Data API.
class FlatData {
  FlatData(this.flat, this.propertyId, this.blocks, this.extra);

  final FlatRow flat;
  final String propertyId;
  final List<BlockRow> blocks;
  final List<dynamic> extra;

  Rec get info => extra[0] as Rec;
  List<Rec> get occupants => (extra[1] as List).cast<Rec>();
  List<Rec> get leases => (extra[2] as List).cast<Rec>();
  List<Rec> get charges => (extra[3] as List).cast<Rec>();
  List<Rec> get invoices => (extra[4] as List).cast<Rec>();
  List<Rec> get payments => (extra[5] as List).cast<Rec>();
  List<Rec> get complaints => (extra[6] as List).cast<Rec>();
  List<Rec> get documents => (extra[7] as List).cast<Rec>();
  Rec? get balance => (extra[8] as List).isEmpty ? null : (extra[8] as List).first as Rec;

  Rec? get activeLease => leases.where((l) => l['status'] == 'ACTIVE').firstOrNull;
  List<Rec> get tenants => currentOccupants.where((o) => o['kind'] == 'TENANT').toList();
  bool get leaseMissing => activeLease == null && tenants.isNotEmpty;
  List<Rec> get currentOccupants => occupants.where((o) => o['status'] == 'ACTIVE').toList();
}

/// P1-PROP-08 flat detail: Overview · Lease · Charges · Invoices · Payments · Complaints (uiux.md §7).
class FlatScreen extends StatefulWidget {
  const FlatScreen({super.key, required this.session, required this.repo, required this.flatId});

  final AppSession session;
  final PropertyRepo repo;
  final String flatId;

  @override
  State<FlatScreen> createState() => _FlatScreenState();
}

class _FlatScreenState extends State<FlatScreen> {
  ApiClient get api => widget.session.api;
  int _year = DateTime.now().year;

  Future<FlatData> _load() async {
    final id = widget.flatId;
    final (flat, propertyId, blocks) = await widget.repo.flat(id);
    final extra = await Future.wait<dynamic>([
      db.from('flats').select('reminders_enabled, reminder_offsets').eq('id', id).single(),
      db.from('occupants').select().eq('flat_id', id).isFilter('deleted_at', null).order('created_at'),
      db.from('leases').select('*,occupants(name),deposits(*)').eq('flat_id', id).isFilter('deleted_at', null).order('start_date', ascending: false),
      db.from('flat_charges').select().eq('flat_id', id).isFilter('deleted_at', null).order('active_from'),
      db.from('invoices').select().eq('flat_id', id).order('issue_date', ascending: false).limit(100),
      db.from('payments').select().eq('flat_id', id).order('paid_at', ascending: false).limit(100),
      db.from('complaints').select().eq('flat_id', id).isFilter('deleted_at', null).order('created_at', ascending: false),
      db.from('occupant_documents').select('*,occupants!inner(flat_id,name)').eq('occupants.flat_id', id).order('created_at'),
      db.from('v_flat_balance').select().eq('flat_id', id),
    ]);
    return FlatData(flat, propertyId, blocks, extra);
  }

  Future<void> _edit(FlatData d, VoidCallback reload) async {
    final r = await showDialog<String>(
      context: context,
      useSafeArea: false,
      builder: (_) => FlatDialog(repo: widget.repo, propertyId: d.propertyId, blocks: d.blocks, flat: d.flat),
    );
    if (!mounted || r == null) return;
    r == 'archived' ? context.go('/properties/${d.propertyId}') : reload();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Loaded<FlatData>(
      cacheKey: 'flat:${widget.flatId}',
      page: (widget.session, t.flat),
      load: _load,
      builder: (context, d, reload) {
        final f = d.flat;
        final text = Theme.of(context).textTheme;
        final due = num2(d.balance?['due']);
        final open = d.invoices.where((i) => const ['UNPAID', 'PARTIAL', 'OVERDUE'].contains(i['status'])).toList();
        Future<void> after(Future<bool> action) async {
          if (await action) reload();
        }

        final phone = isPhone(context);
        final actions = [
            if (d.leaseMissing)
              primary(t.addLease, Icons.description_outlined, () => after(leaseDialog(context, api, flatId: widget.flatId, occupants: d.tenants))),
            if (open.isNotEmpty) primary(t.recordPayment, Icons.payments_outlined, () => after(recordPaymentDialog(context, api, open.last))),
            const SizedBox(width: 8),
            secondary(t.editFlat, Icons.edit_outlined, () => _edit(d, reload)),
          ];
        final tabs = TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [
          Tab(text: t.tabOverview),
          Tab(text: t.tabLease),
          Tab(text: t.tabCharges),
          Tab(text: t.navInvoices),
          Tab(text: t.navPayments),
          Tab(text: t.navComplaints),
        ]);
        final property = TextButton(
          style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: Size(0, phone ? 48 : 32)),
          onPressed: () => openPage(context, '/properties/${d.propertyId}', reload),
          child: Text([f.propertyName ?? '', if (f.blockName != null) '${t.block} ${f.blockName}'].join(' · ')),
        );
        final people = Text(d.currentOccupants.map((o) => o['name']).join(', ').ifEmpty(t.noOccupant), style: text.bodySmall);
        final balance = fact(context, t.balance, inr(due, detail: true), color: num2(d.balance?['overdue']) > 0 ? AppColors.danger : null);
        final status = flatChip(t, f.status, leaseMissing: d.leaseMissing);

        final payments = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ProofList(api: api, flatId: widget.flatId, hideEmpty: true, onDone: reload),
          paymentTable(context, api, d.payments, reload),
        ]);

        return AdminShell(
          session: widget.session,
          title: f.number,
          actions: phone ? const [] : actions,
          child: DefaultTabController(
            length: 6,
            // on phones the whole page scrolls, with the chosen tab's content under the tabs
            child: phone ? ListView(padding: panelPaddingOf(context), children: [
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [status, people]),
                  property,
                  balance,
                ]),
              ),
              const SizedBox(height: 12),
              phoneActions(context, actions),
              tabs,
              const SizedBox(height: 12),
              Builder(builder: (context) {
                final tab = DefaultTabController.of(context);
                return ListenableBuilder(
                  listenable: tab,
                  builder: (context, _) => switch (tab.index) {
                    0 => _overview(context, d, reload),
                    1 => _lease(context, d, reload),
                    2 => _charges(context, d, reload),
                    3 => invoiceTable(context, api, d.invoices, reload, flatLevel: true),
                    4 => payments,
                    _ => _complaints(context, d),
                  },
                );
              }),
            ]) : Padding(
              padding: panelPaddingOf(context),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                AppCard(
                  child: Row(children: [
                    const IconTile(Icons.door_front_door_outlined),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(f.number, style: text.headlineSmall),
                        property,
                        people,
                      ]),
                    ),
                    balance,
                    status,
                  ]),
                ),
                const SizedBox(height: 8),
                tabs,
                const SizedBox(height: 12),
                Expanded(
                  child: TabBarView(children: [
                    _overview(context, d, reload),
                    _lease(context, d, reload),
                    _charges(context, d, reload),
                    invoiceTable(context, api, d.invoices, reload, flatLevel: true),
                    SingleChildScrollView(child: payments),
                    _complaints(context, d),
                  ]),
                ),
              ]),
            ),
          ),
        );
      },
    );
  }

  /// A tab's content: its own list, on phones a part of the page's list.
  Widget _body(BuildContext context, List<Widget> children) =>
      isPhone(context) ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children) : ListView(children: children);

  Widget _overview(BuildContext context, FlatData d, VoidCallback reload) {
    final t = AppLocalizations.of(context);
    final f = d.flat;
    final lease = d.activeLease;
    final dep = lease?['deposits'];
    final deposit = dep is List ? dep.firstOrNull as Rec? : dep as Rec?;
    // the current tenant's bills only (earlier tenants of this flat have their own record)
    final mine = lease == null ? d.invoices : d.invoices.where((i) => i['occupant_id'] == lease['occupant_id']).toList();
    final now = DateTime.now();
    final thisMonth = monthTracker(now.year, mine, d.payments, now)[now.month - 1].state;
    final years = {now.year, ...mine.map((i) => billMonth(i).year)}.toList()..sort((a, b) => b - a);
    return _body(context, [
      AppCard(
        child: Wrap(spacing: 24, runSpacing: 16, children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(t.thisMonth, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 4),
            StatusChip(monthStateLabel(t, thisMonth), monthTone(thisMonth)),
          ]),
          fact(context, t.depositStatus, depositLabel(t, deposit)),
          fact(context, t.flatType, f.type),
          fact(context, t.floor, f.floor?.toString() ?? '—'),
          fact(context, t.area, f.areaSqft?.toStringAsFixed(0) ?? '—'),
          fact(context, t.monthlyRent, lease == null ? '—' : t.rentDueOn(inr(lease['monthly_rent']), ordinal(lease['due_day'] as int))),
          fact(context, t.leaseEnds, fmtDate(lease?['end_date'])),
          fact(context, t.nextDue, fmtDate(d.balance?['next_due_date'])),
        ]),
      ),
      const SizedBox(height: 16),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(t.trkTitle, style: Theme.of(context).textTheme.titleMedium)),
            DropdownButton<int>(
              value: years.contains(_year) ? _year : now.year,
              underline: const SizedBox(),
              items: [for (final y in years) DropdownMenuItem(value: y, child: Text('$y'))],
              onChanged: (y) => setState(() => _year = y ?? _year),
            ),
          ]),
          const SizedBox(height: 12),
          MonthTrackerTable(
            rows: monthTracker(years.contains(_year) ? _year : now.year, mine, d.payments, now),
            labels: trackerLabels(t),
            onReceipt: (p) => openPdf(context, api, '/payments/${p['id']}/receipt', p['receipt_no'] as String),
          ),
        ]),
      ),
      const SizedBox(height: 16),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(t.remindersForFlat),
            subtitle: Text(t.remindersForFlatHelp),
            value: d.info['reminders_enabled'] as bool,
            onChanged: (v) async {
              final body = {'enabled': v, 'offsets': d.info['reminder_offsets']};
              if (await runWrite(context, () => api.put('/flats/${widget.flatId}/reminders', body))) reload();
            },
          ),
          // P1-NOT-04: this flat's own reminder days (empty = the ones in Settings → Billing rules).
          if (d.info['reminders_enabled'] as bool)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(t.reminderDays),
              subtitle: Text(d.info['reminder_offsets'] == null
                  ? t.sameAsSettings
                  : (d.info['reminder_offsets'] as List).map((o) => _dayLabel(t, o as int)).join(' · ')),
              trailing: OutlinedButton(onPressed: () => _editReminderDays(context, d, reload), child: Text(t.change)),
            ),
        ]),
      ),
    ]);
  }

  static String _dayLabel(AppLocalizations t, int o) => o == 0 ? t.onDueDay : (o < 0 ? t.daysBefore(-o) : t.daysAfter(o));

  Future<void> _editReminderDays(BuildContext context, FlatData d, VoidCallback reload) async {
    final t = AppLocalizations.of(context);
    final days = TextEditingController(text: ((d.info['reminder_offsets'] as List?) ?? const []).join(', '));
    final ok = await showFormDialog(
      context,
      title: t.reminderDays,
      fields: (_) => [
        Text(t.reminderDaysHelp, style: const TextStyle(color: AppColors.textMuted)),
        const SizedBox(height: 12),
        textField(days, t.reminderOffsets, hint: '-3, 0, 3, 7', validator: (v) {
          if ((v ?? '').trim().isEmpty) return null; // empty = same as Settings
          final parts = v!.split(',').map((p) => int.tryParse(p.trim())).toList();
          return parts.any((p) => p == null || p < -30 || p > 30) || parts.length > 8 ? t.offsetsRule : null;
        }),
      ],
      onSave: () => api.put('/flats/${widget.flatId}/reminders', {
        'enabled': true,
        'offsets': days.text.trim().isEmpty ? null : [for (final p in days.text.split(',')) int.parse(p.trim())],
      }),
    );
    if (ok) reload();
  }

  Widget _lease(BuildContext context, FlatData d, VoidCallback reload) {
    final t = AppLocalizations.of(context);
    final lease = d.activeLease;
    // deposits.lease_id is unique, so the API embeds one object (not a list)
    final dep = lease?['deposits'];
    final deposit = dep is List ? dep.firstOrNull as Rec? : dep as Rec?;
    Future<void> after(Future<bool> a) async {
      if (await a) reload();
    }

    return _body(context, [
      sectionTitle(context, t.occupants, actions: [
        secondary(t.addOccupant, Icons.person_add_alt, () => after(occupantDialog(context, api, flatId: widget.flatId))),
      ]),
      if (d.currentOccupants.isEmpty) AppCard(child: Text(t.noOccupant)),
      for (final o in d.currentOccupants)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: AppCard(
            padding: const EdgeInsets.all(16),
            child: () {
              final person = [
              CircleAvatar(
                  backgroundColor: AppColors.primarySoft,
                  child: Text((o['name'] as String).characters.first, style: const TextStyle(color: AppColors.primary))),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(o['name'] as String, style: Theme.of(context).textTheme.titleMedium),
                  Text([t.enumLabel(o['kind'] as String), o['phone'] ?? '', o['email'] ?? ''].where((s) => s != '').join(' · '),
                      style: Theme.of(context).textTheme.bodySmall),
                ]),
              ),
              ];
              final extras = [
              if (o['kind'] != 'FAMILY') ...[kycChip(t, o), const SizedBox(width: 4)],
              IconButton(tooltip: t.viewKyc, onPressed: () async {
                await showKycDialog(context, api, o['id'] as String);
                reload();
              }, icon: const Icon(Icons.verified_user_outlined)),
              IconButton(tooltip: t.addDocument, onPressed: () => after(documentDialog(context, api, o['id'] as String)), icon: const Icon(Icons.attach_file)),
              IconButton(tooltip: t.edit, onPressed: () => after(occupantDialog(context, api, occupant: o)), icon: const Icon(Icons.edit_outlined)),
              ];
              return isPhone(context)
                  ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: person),
                      const SizedBox(height: 8),
                      Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: extras),
                    ])
                  : Row(children: [...person, ...extras]);
            }(),
          ),
        ),
      const SizedBox(height: 8),
      sectionTitle(context, t.tabLease, actions: [
        if (lease == null)
          primary(t.newLease, Icons.description_outlined,
              () => after(leaseDialog(context, api, flatId: widget.flatId, occupants: d.currentOccupants.where((o) => o['kind'] != 'FAMILY').toList())))
        else ...[
          secondary(t.edit, Icons.edit_outlined, () => after(leaseDialog(context, api, flatId: widget.flatId, lease: lease))),
          const SizedBox(width: 8),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger, minimumSize: const Size(0, 44)),
            onPressed: () => after(moveOutDialog(context, api, lease)),
            icon: const Icon(Icons.logout, size: 18),
            label: Text(t.moveOut),
          ),
        ],
      ]),
      if (lease == null)
        AppCard(child: Text(d.leaseMissing ? t.tenantNoLease(d.tenants.first['name'] as String) : t.noLease))
      else
        AppCard(
          child: Wrap(spacing: 24, runSpacing: 16, children: [
            fact(context, t.occupant, (lease['occupants'] as Map?)?['name'] as String? ?? '—'),
            fact(context, t.startDate, fmtDate(lease['start_date'])),
            fact(context, t.endDate, fmtDate(lease['end_date'])),
            fact(context, t.monthlyRent, inr(lease['monthly_rent'], detail: true)),
            fact(context, t.paymentDay, ordinal(lease['due_day'] as int)),
            fact(context, t.graceDays, '${lease['grace_days']}'),
            fact(context, t.rentIncrease, '${lease['rent_increase_pct']}%'),
          ]),
        ),
      if (lease != null && deposit != null) ...[
        sectionTitle(context, t.deposit, actions: [
          if (num2(deposit['received']) < num2(deposit['amount']))
            secondary(t.recordDeposit, Icons.savings_outlined,
                () => after(depositPaymentDialog(context, api, lease, num2(deposit['amount']) - num2(deposit['received'])))),
          const SizedBox(width: 8),
          secondary(t.deductions, Icons.remove_circle_outline, () => after(deductionsDialog(context, api, deposit))),
        ]),
        AppCard(
          child: Wrap(spacing: 24, runSpacing: 16, children: [
            fact(context, t.depositDue, inr(deposit['amount'], detail: true)),
            fact(context, t.depositReceived, inr(deposit['received'], detail: true)),
            fact(context, t.depositRefunded, inr(deposit['refunded'], detail: true)),
            fact(context, t.deductions,
                inr((deposit['deductions'] as List? ?? const []).fold<double>(0, (a, x) => a + num2(x['amount'])), detail: true)),
            fact(context, t.status, t.enumLabel(deposit['status'] as String)),
          ]),
        ),
      ],
      if (d.documents.isNotEmpty) ...[
        sectionTitle(context, t.documents),
        TableCard(
          columns: [t.documentType, t.fileName, t.occupant, ''],
          rows: [
            for (final doc in d.documents)
              [
                Text(t.enumLabel(doc['doc_type'] as String)),
                Text(doc['file_name'] as String? ?? '—'),
                Text((doc['occupants'] as Map)['name'] as String),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(tooltip: t.open, onPressed: () => openStored(context, api, doc['file_key'] as String), icon: const Icon(Icons.open_in_new)),
                  IconButton(
                    tooltip: t.remove,
                    onPressed: () async {
                      if (await confirm(context, t.removeDocumentConfirm, t.remove) && context.mounted) {
                        if (await runWrite(context, () => api.delete('/documents/${doc['id']}'))) reload();
                      }
                    },
                    icon: const Icon(Icons.delete_outline),
                  ),
                ]),
              ],
          ],
        ),
      ],
      sectionTitle(context, t.history),
      TableCard(
        phoneTrailing: 4,
        columns: [t.occupant, t.startDate, t.endDate, t.monthlyRent, t.status, ''],
        numeric: const {3},
        rows: [
          for (final l in d.leases)
            [
              Text((l['occupants'] as Map?)?['name'] as String? ?? '—'),
              Text(fmtDate(l['start_date'])),
              Text(fmtDate(l['ended_on'] ?? l['end_date'])),
              Text(inr(l['monthly_rent'])),
              Text(t.enumLabel(l['status'] as String)),
              l['status'] == 'ENDED'
                  ? TextButton(onPressed: () => openPdf(context, api, '/leases/${l['id']}/settlement', 'settlement'), child: Text(t.settlement))
                  : const SizedBox(),
            ],
        ],
      ),
    ]);
  }

  Widget _charges(BuildContext context, FlatData d, VoidCallback reload) {
    final t = AppLocalizations.of(context);
    return _body(context, [
      sectionTitle(context, t.chargesHelp, actions: [
        secondary(t.addCharge, Icons.add, () async {
          if (await addChargeDialog(context, api, widget.flatId)) reload();
        }),
      ]),
      if (d.charges.isEmpty)
        EmptyState(icon: Icons.request_quote_outlined, message: t.noCharges)
      else
        TableCard(
          phoneTrailing: 2,
          columns: [t.chargeType, t.calculation, t.rate, t.activeFrom, t.activeTo, ''],
          numeric: const {2},
          rows: [
            for (final c in d.charges)
              [
                Text([t.enumLabel(c['charge_type'] as String), if (c['label'] != null) '(${c['label']})'].join(' ')),
                Text(t.enumLabel(c['calc'] as String)),
                Text(inr(c['rate'], detail: true)),
                Text(fmtDate(c['active_from'])),
                Text(fmtDate(c['active_to'])),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(
                      tooltip: t.edit,
                      onPressed: () async {
                        if (await chargeDialog(context, api, widget.flatId, charge: c)) reload();
                      },
                      icon: const Icon(Icons.edit_outlined)),
                  IconButton(
                      tooltip: t.remove,
                      onPressed: () async {
                        if (await confirm(context, t.removeChargeConfirm, t.remove) && context.mounted) {
                          if (await runWrite(context, () => api.delete('/charges/${c['id']}'))) reload();
                        }
                      },
                      icon: const Icon(Icons.delete_outline)),
                ]),
              ],
          ],
        ),
    ]);
  }

  Widget _complaints(BuildContext context, FlatData d) {
    final t = AppLocalizations.of(context);
    if (d.complaints.isEmpty) return EmptyState(icon: Icons.build_outlined, message: t.noComplaints);
    return SingleChildScrollView(
      child: TableCard(
        phoneTrailing: 3,
        columns: [t.title, t.category, t.priority, t.status, t.raisedOn],
        onTap: (i) => openPage(context, '/complaints/${d.complaints[i]['id']}'),
        rows: [
          for (final c in d.complaints)
            [
              Text(c['title'] as String),
              Text(t.enumLabel(c['category'] as String)),
              Text(t.enumLabel(c['priority'] as String)),
              chip(context, c['status'] as String, complaintTone),
              Text(fmtDate(c['created_at'])),
            ],
        ],
      ),
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

/// Invoices table shared by the flat page and the invoices page; row tap opens the invoice.
Widget invoiceTable(BuildContext context, ApiClient api, List<Rec> invoices, VoidCallback reload, {bool flatLevel = false}) {
  final t = AppLocalizations.of(context);
  if (invoices.isEmpty) return EmptyState(icon: Icons.receipt_long_outlined, message: t.noInvoices);
  return SingleChildScrollView(
    child: TableCard(
      phoneTitle: flatLevel ? 0 : 1,
      phoneTrailing: flatLevel ? 5 : 6,
      columns: [t.invoiceNo, if (!flatLevel) t.flat, t.period, t.dueDate, t.total, t.balance, t.status],
      numeric: flatLevel ? const {3, 4} : const {4, 5},
      onTap: (i) => openPage(context, '/invoices/${invoices[i]['id']}', reload),
      rows: [
        for (final i in invoices)
          [
            Text(i['invoice_no'] as String),
            if (!flatLevel) Text(flatLabel(i['flats'] as Rec?)),
            Text(i['period'] == null ? t.enumLabel(i['kind'] as String) : fmtPeriod(i['period'] as String)),
            Text(fmtDate(i['due_date'])),
            Text(inr(i['total'])),
            Text(inr(num2(i['total']) - num2(i['amount_paid'])),
                style: TextStyle(color: i['status'] == 'OVERDUE' ? AppColors.danger : null)),
            chip(context, i['status'] as String, invoiceTone),
          ],
      ],
    ),
  );
}

/// Payments table shared by the flat page and the payments page: receipt PDF + reverse.
Widget paymentTable(BuildContext context, ApiClient api, List<Rec> payments, VoidCallback reload, {bool showFlat = false}) {
  final t = AppLocalizations.of(context);
  if (payments.isEmpty) return EmptyState(icon: Icons.payments_outlined, message: t.noPayments);
  final reversed = {for (final p in payments) if (p['reverses_payment_id'] != null) p['reverses_payment_id']};
  return SingleChildScrollView(
    child: TableCard(
      phoneTitle: showFlat ? 2 : 0,
      phoneTrailing: showFlat ? 5 : 4,
      columns: [t.date, t.receiptNo, if (showFlat) t.flat, t.type, t.mode, t.amount, ''],
      numeric: {showFlat ? 5 : 4},
      rows: [
        for (final p in payments)
          [
            Text(fmtDate(p['paid_at'])),
            Text(p['receipt_no'] as String? ?? '—'),
            if (showFlat) Text(flatLabel(p['flats'] as Rec?)),
            Text(t.enumLabel(p['type'] as String) + (reversed.contains(p['id']) ? ' · ${t.enumLabel('REVERSED')}' : '')),
            Text(t.enumLabel(p['mode'] as String)),
            Text((p['type'] == 'REVERSAL' || p['type'] == 'REFUND' ? '− ' : '') + inr(p['amount'], detail: true)),
            Row(mainAxisSize: MainAxisSize.min, children: [
              if (p['receipt_no'] != null)
                IconButton(
                    tooltip: t.receipt,
                    onPressed: () => openPdf(context, api, '/payments/${p['id']}/receipt', p['receipt_no'] as String),
                    icon: const Icon(Icons.picture_as_pdf_outlined)),
              if (p['source'] == 'MANUAL' && const ['INVOICE', 'DEPOSIT'].contains(p['type']) && p['mode'] != 'DEPOSIT' && !reversed.contains(p['id']))
                IconButton(
                    tooltip: t.reverse,
                    onPressed: () async {
                      if (await reverseDialog(context, api, p)) reload();
                    },
                    icon: const Icon(Icons.undo)),
            ]),
          ],
      ],
    ),
  );
}
