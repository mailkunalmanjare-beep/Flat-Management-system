import 'package:core/core.dart';
import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';

import '../l10n/app_localizations.dart';
import '../validators.dart';
import 'common.dart';
import 'payment_proofs.dart';
import 'shell.dart';

/// P1-SET-01..04 + P1-BILL-02: organization, billing rules, reminders, subscription, audit log.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.session});

  final AppSession session;

  Future<(Rec, Rec, List<Rec>, List<Rec>, int, int)> _load() async {
    final month = DateTime(DateTime.now().year, DateTime.now().month);
    final r = await Future.wait<dynamic>([
      db.from('org_settings').select().single(),
      db.from('organizations').select('id,name,plan_code,plan_valid_till,status').single(),
      db.from('plans').select('*,plan_features(feature)').order('price_per_flat'),
      // message_logs and audit_logs are OWNER_ADMIN only (RLS): a sub-admin simply sees empty lists
      db.from('audit_logs').select().order('at', ascending: false).limit(100),
      db.from('flats').select('id').isFilter('deleted_at', null).count(CountOption.exact),
      db.from('message_logs').select('id').inFilter('channel', const ['SMS', 'WHATSAPP']).gte('created_at', month.toUtc().toIso8601String()).count(CountOption.exact),
    ]);
    return (
      r[0] as Rec,
      r[1] as Rec,
      (r[2] as List).cast<Rec>(),
      (r[3] as List).cast<Rec>(),
      (r[4] as PostgrestResponse).count,
      (r[5] as PostgrestResponse).count,
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return DefaultTabController(
      length: 4,
      child: AdminShell(
        session: session,
        title: t.navSettings,
        child: Loaded(
          cacheKey: 'settings',
          load: _load,
          builder: (context, data, reload) {
            final (settings, org, plans, audit, flatCount, messagesUsed) = data;
            return Padding(
              padding: pagePadding,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [
                  Tab(text: t.organization),
                  Tab(text: t.billingRules),
                  Tab(text: t.subscription),
                  Tab(text: t.auditLog),
                ]),
                const SizedBox(height: 12),
                Expanded(
                  child: TabBarView(children: [
                    _OrgTab(session: session, org: org, settings: settings, onSaved: () {
                      reload();
                      session.reload();
                    }),
                    _RulesTab(api: session.api, s: settings, onSaved: reload),
                    _plan(context, org, plans, flatCount, messagesUsed),
                    _audit(context, audit),
                  ]),
                ),
              ]),
            );
          },
        ),
      ),
    );
  }

  Widget _plan(BuildContext context, Rec org, List<Rec> plans, int flats, int messages) {
    final t = AppLocalizations.of(context);
    final current = plans.firstWhere((p) => p['code'] == org['plan_code'], orElse: () => plans.first);
    return ListView(children: [
      AppCard(
        child: Wrap(spacing: 24, runSpacing: 16, children: [
          fact(context, t.currentPlan, current['name'] as String),
          fact(context, t.validTill, fmtDate(org['plan_valid_till'])),
          fact(context, t.flatsUsed, current['max_flats'] == null ? '$flats' : '$flats / ${current['max_flats']}'),
          fact(context, t.messagesUsed, '$messages / ${current['monthly_messages']}'),
        ]),
      ),
      sectionTitle(context, t.plans),
      Wrap(spacing: 16, runSpacing: 16, children: [
        for (final p in plans)
          SizedBox(
            width: 260,
            child: TileCard(
              icon: p['code'] == org['plan_code'] ? Icons.check_circle_outline : Icons.workspace_premium_outlined,
              title: p['name'] as String,
              caption: t.planCaption(inr(p['price_per_flat']), p['max_flats'] == null ? t.unlimited : '${p['max_flats']}', p['monthly_messages'] as int),
              footer: Wrap(spacing: 4, runSpacing: 4, children: [
                for (final f in (p['plan_features'] as List)) StatusChip(t.enumLabel(f['feature'] as String), ChipTone.primary),
              ]),
            ),
          ),
      ]),
      const SizedBox(height: 16),
      // ponytail: plan changes go through the operator until self-serve Razorpay subscriptions (P1-SET-03 upgrade flow)
      Text(t.upgradeHelp, style: Theme.of(context).textTheme.bodySmall),
    ]);
  }

  Widget _audit(BuildContext context, List<Rec> rows) {
    final t = AppLocalizations.of(context);
    if (rows.isEmpty) return EmptyState(icon: Icons.history, message: t.noAudit);
    return SingleChildScrollView(
      child: TableCard(
        columns: [t.date, t.entity, t.action, t.changes],
        rows: [
          for (final a in rows)
            [
              Text(fmtDateTime(a['at'])),
              Text(t.enumLabel((a['entity'] as String).toUpperCase())),
              Text(t.enumLabel(a['action'] as String)),
              SizedBox(width: 420, child: Text(_diff(a), maxLines: 2, overflow: TextOverflow.ellipsis)),
            ],
        ],
      ),
    );
  }

  /// "status: UNPAID → PAID, amount_paid: 0 → 5000" (only changed fields).
  static String _diff(Rec a) {
    final before = (a['before'] as Map?) ?? const {};
    final after = (a['after'] as Map?) ?? const {};
    const skip = {'updated_at', 'version', 'created_at', 'id', 'org_id'};
    return {...before.keys, ...after.keys}
        .where((k) => !skip.contains(k) && '${before[k]}' != '${after[k]}')
        .map((k) => '$k: ${before[k] ?? '—'} → ${after[k] ?? '—'}')
        .join(', ');
  }
}

/// P1-SET-01 business name + P1-SET-05 branding (owner only): one PUT /organization.
class _OrgTab extends StatefulWidget {
  const _OrgTab({required this.session, required this.org, required this.settings, required this.onSaved});

  final AppSession session;
  final Rec org;
  final Rec settings;
  final VoidCallback onSaved;

  @override
  State<_OrgTab> createState() => _OrgTabState();
}

class _OrgTabState extends State<_OrgTab> {
  late final _name = TextEditingController(text: widget.org['name'] as String);
  late final _brand = TextEditingController(text: widget.settings['brand_name'] as String?);
  late String? _logoKey = widget.settings['logo_key'] as String?;
  late String? _logoUrl = widget.session.me?.logoUrl;
  final _form = GlobalKey<FormState>();

  ApiClient get api => widget.session.api;

  Future<void> _upload() async {
    final t = AppLocalizations.of(context);
    final f = await pickAndUpload(context, api, 'logos', imagesOnly: true, maxBytes: 2 * 1024 * 1024, tooLarge: t.logoTooLarge);
    if (f == null || !mounted) return;
    String? url;
    await runWrite(context, () async => url = (await api.get('/files/download-url', query: {'key': f.key}))['url'] as String);
    setState(() {
      _logoKey = f.key;
      _logoUrl = url;
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final owner = widget.session.me?.role == 'OWNER_ADMIN';
    return Form(
      key: _form,
      child: ListView(children: [
        AppCard(child: textField(_name, t.organizationName, validator: (v) => requiredText(context, v))),
        if (owner) ...[
          const SizedBox(height: 16),
          AppCard(
            key: const ValueKey('brandingCard'),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.branding, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(t.brandingHelp, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 16),
              textField(_brand, t.brandName, hint: t.brandNameHint, validator: (v) => (v ?? '').trim().length > 60 ? t.rangeRule(1, 60) : null),
              const SizedBox(height: 16),
              Text(t.logo, style: Theme.of(context).textTheme.labelLarge),
              const SizedBox(height: 8),
              Row(children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(14)),
                  clipBehavior: Clip.antiAlias,
                  alignment: Alignment.center,
                  child: _logoUrl == null
                      ? const LineIcon(DIcons.house, size: 30, color: Colors.white, stroke: 1.8)
                      : ColoredBox(color: Colors.white, child: Image.network(_logoUrl!, width: 64, height: 64, fit: BoxFit.contain)),
                ),
                const SizedBox(width: 16),
                secondary(t.uploadLogo, Icons.upload_outlined, _upload),
                if (_logoKey != null) ...[
                  const SizedBox(width: 8),
                  TextButton(onPressed: () => setState(() => _logoKey = _logoUrl = null), child: Text(t.remove)),
                ],
              ]),
              const SizedBox(height: 8),
              Text(t.logoRule, style: Theme.of(context).textTheme.bodySmall),
            ]),
          ),
        ],
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: primary(t.save, Icons.check, () async {
            if (!_form.currentState!.validate()) return;
            final body = {
              'name': _name.text.trim(),
              // a sub-admin's save (refused by the API anyway) must not clear the brand
              if (owner) ...{'brandName': _brand.text.trim(), 'logoKey': _logoKey},
            };
            if (await runWrite(context, () => api.put('/organization', body)) && context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.saved)));
              widget.onSaved();
            }
          }),
        ),
      ]),
    );
  }
}

/// Billing rules + reminders + invoice details in one form (one PUT /settings).
class _RulesTab extends StatefulWidget {
  const _RulesTab({required this.api, required this.s, required this.onSaved});

  final ApiClient api;
  final Rec s;
  final VoidCallback onSaved;

  @override
  State<_RulesTab> createState() => _RulesTabState();
}

class _RulesTabState extends State<_RulesTab> {
  final _form = GlobalKey<FormState>();
  late final Rec s = widget.s;
  late final _dueDay = TextEditingController(text: '${s['due_day']}');
  late final _lead = TextEditingController(text: '${s['lead_days']}');
  late final _grace = TextEditingController(text: '${s['grace_days']}');
  late final _fee = TextEditingController(text: '${s['late_fee_value']}');
  late final _offsets = TextEditingController(text: (s['reminder_offsets'] as List).join(', '));
  late final _invPrefix = TextEditingController(text: s['invoice_prefix'] as String);
  late final _rcpPrefix = TextEditingController(text: s['receipt_prefix'] as String);
  late final _upi = TextEditingController(text: s['upi_id'] as String?);
  late final Map bank = (s['bank_details'] as Map?) ?? const {};
  late final _bank = {
    for (final k in const ['accountName', 'accountNumber', 'ifsc', 'bankName', 'branch']) k: TextEditingController(text: bank[k] as String?),
  };
  late String _feeType = s['late_fee_type'] as String;
  late bool _reminders = s['reminders_enabled'] as bool;
  late bool _partial = s['allow_partial_payments'] as bool;

  String? _int(String? v, int min, int max) {
    final n = int.tryParse(v ?? '');
    return n == null || n < min || n > max ? AppLocalizations.of(context).rangeRule(min, max) : null;
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    Widget row(List<Widget> children) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final (i, c) in children.indexed) ...[if (i > 0) const SizedBox(width: 12), Expanded(child: c)],
        ]);
    return Form(
      key: _form,
      child: ListView(children: [
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t.billingRules, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            row([
              textField(_dueDay, t.dueDay, validator: (v) => _int(v, 1, 28)),
              textField(_lead, t.leadDays, validator: (v) => _int(v, 0, 20)),
              textField(_grace, t.graceDays, validator: (v) => _int(v, 0, 30)),
            ]),
            const SizedBox(height: 12),
            row([
              enumField(context, t.lateFee, _feeType, const ['NONE', 'FIXED', 'PERCENT'], (v) => setState(() => _feeType = v!)),
              textField(_fee, _feeType == 'PERCENT' ? t.lateFeePercent : t.lateFeeAmount,
                  validator: (v) => moneyText(context, v, allowZero: true)),
            ]),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(t.allowPartial),
              value: _partial,
              onChanged: (v) => setState(() => _partial = v),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t.reminders, style: Theme.of(context).textTheme.titleMedium),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(t.remindersOn),
              value: _reminders,
              onChanged: (v) => setState(() => _reminders = v),
            ),
            textField(_offsets, t.reminderOffsets, hint: '-3, 0, 3, 7', validator: (v) {
              final parts = (v ?? '').split(',').map((p) => int.tryParse(p.trim())).toList();
              return parts.any((p) => p == null || p < -30 || p > 30) || parts.length > 8 ? t.offsetsRule : null;
            }),
          ]),
        ),
        const SizedBox(height: 16),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t.invoiceDetails, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            row([
              textField(_invPrefix, t.invoicePrefix, validator: (v) => Rules.prefix(v ?? '') ? null : t.invalidPrefix),
              textField(_rcpPrefix, t.receiptPrefix, validator: (v) => Rules.prefix(v ?? '') ? null : t.invalidPrefix),
              textField(_upi, t.upiId, validator: (v) => Rules.upi(v ?? '') ? null : t.invalidUpi),
            ]),
            const SizedBox(height: 12),
            row([textField(_bank['accountName']!, t.accountName), textField(_bank['accountNumber']!, t.accountNumber)]),
            const SizedBox(height: 12),
            row([textField(_bank['ifsc']!, t.ifsc), textField(_bank['bankName']!, t.bankName), textField(_bank['branch']!, t.branch)]),
          ]),
        ),
        const SizedBox(height: 16),
        UpiQrCard(api: widget.api, qrKey: s['upi_qr_key'] as String?),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerLeft,
          child: primary(t.save, Icons.check, () async {
            if (!_form.currentState!.validate()) return;
            final ok = await runWrite(
              context,
              () => widget.api.put('/settings', {
                'dueDay': int.parse(_dueDay.text),
                'leadDays': int.parse(_lead.text),
                'graceDays': int.parse(_grace.text),
                'lateFeeType': _feeType,
                'lateFeeValue': amountOf(_fee),
                'reminderOffsets': [for (final p in _offsets.text.split(',')) int.parse(p.trim())],
                'remindersEnabled': _reminders,
                'allowPartialPayments': _partial,
                'invoicePrefix': _invPrefix.text.trim(),
                'receiptPrefix': _rcpPrefix.text.trim(),
                'upiId': _upi.text.trim(),
                'bankDetails': {for (final e in _bank.entries) if (e.value.text.trim().isNotEmpty) e.key: e.value.text.trim()},
              }),
            );
            if (ok && context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.saved)));
              widget.onSaved();
            }
          }),
        ),
        const SizedBox(height: 16),
        _RazorpayCard(api: widget.api),
      ]),
    );
  }
}

/// ADR-030: the owner connects their own Razorpay account, so online rent lands with them. Secrets go to the server
/// (Supabase Vault) and are never read back.
class _RazorpayCard extends StatefulWidget {
  const _RazorpayCard({required this.api});

  final ApiClient api;

  @override
  State<_RazorpayCard> createState() => _RazorpayCardState();
}

class _RazorpayCardState extends State<_RazorpayCard> {
  late Future<Rec> _status = widget.api.get('/settings/razorpay');

  Future<void> _connect(Rec current) async {
    final t = AppLocalizations.of(context);
    final keyId = TextEditingController(text: current['keyId'] as String?);
    final secret = TextEditingController();
    final hook = TextEditingController();
    String? required(String? v) => (v ?? "").trim().isEmpty ? t.razorpayKeySecret : null;
    final ok = await showFormDialog(
      context,
      title: t.razorpayConnect,
      fields: (set) => [
        textField(keyId, t.razorpayKeyId,
            validator: (v) => RegExp(r'^rzp_(test|live)_[A-Za-z0-9]+$').hasMatch((v ?? '').trim()) ? null : t.razorpayKeyId),
        textField(secret, t.razorpayKeySecret, validator: required, obscure: true),
        textField(hook, t.razorpayWebhookSecret, validator: required, obscure: true),
      ],
      onSave: () => widget.api.put('/settings/razorpay',
          {'keyId': keyId.text.trim(), 'keySecret': secret.text.trim(), 'webhookSecret': hook.text.trim()}),
    );
    if (ok) setState(() => _status = widget.api.get('/settings/razorpay'));
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AppCard(
      child: FutureBuilder<Rec>(
        future: _status,
        builder: (context, snap) {
          final st = snap.data;
          final connected = st?['connected'] == true;
          final hookUrl = st == null ? '' : Uri.parse(AppConfig.apiBaseUrl).replace(path: st['webhookPath'] as String).toString();
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(t.razorpayTitle, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(t.razorpayHelp, style: const TextStyle(color: AppColors.textMuted)),
            const SizedBox(height: 12),
            if (st == null)
              const LinearProgressIndicator()
            else ...[
              Row(children: [
                Icon(connected ? Icons.check_circle : Icons.info_outline, color: connected ? AppColors.success : AppColors.warning, size: 20),
                const SizedBox(width: 8),
                Expanded(child: Text(connected ? t.razorpayConnected(st['keyId'] as String) : t.razorpayNotConnected)),
              ]),
              const SizedBox(height: 8),
              SelectableText('${t.razorpayWebhookUrl}: $hookUrl'),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: secondary(connected ? t.razorpayChange : t.razorpayConnect, Icons.link, () => _connect(st)),
              ),
            ],
          ]);
        },
      ),
    );
  }
}

/// P1-OPS-01..04 Super Admin: organizations (suspend, plan), plans, failed jobs.
class OpsScreen extends StatelessWidget {
  const OpsScreen({super.key, required this.session});

  final AppSession session;

  Future<(List<dynamic>, List<dynamic>, List<dynamic>)> _load() async {
    final api = session.api;
    // the API returns JSON arrays here; ApiClient.get wants a map, so read them through dio's list form
    final r = await Future.wait([api.getList('/ops/organizations'), api.getList('/ops/plans'), api.getList('/ops/jobs')]);
    return (r[0], r[1], r[2]);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final api = session.api;
    return DefaultTabController(
      length: 3,
      child: AdminShell(
        session: session,
        title: t.navOperator,
        child: Loaded(
          cacheKey: 'ops',
          load: _load,
          builder: (context, data, reload) {
            final (orgs, plans, jobs) = data;
            final planCodes = [for (final p in plans) p['code'] as String];
            return Padding(
              padding: pagePadding,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [Tab(text: t.organizations), Tab(text: t.plans), Tab(text: t.failedJobs)]),
                const SizedBox(height: 12),
                Expanded(
                  child: TabBarView(children: [
                    SingleChildScrollView(
                      child: TableCard(
                        columns: [t.organization, t.currentPlan, t.validTill, t.flatsUsed, t.lastActivity, t.status, ''],
                        rows: [
                          for (final o in orgs)
                            [
                              Text(o['name'] as String),
                              DropdownButton<String>(
                                value: o['planCode'] as String,
                                underline: const SizedBox(),
                                items: [for (final c in planCodes) DropdownMenuItem(value: c, child: Text(c))],
                                onChanged: (v) async {
                                  if (await runWrite(context, () => api.put('/ops/organizations/${o['id']}/plan', {'planCode': v, 'validTill': o['planValidTill']}))) {
                                    reload();
                                  }
                                },
                              ),
                              Text(fmtDate(o['planValidTill'])),
                              Text('${o['flats']}'),
                              Text(fmtDateTime(o['lastActivity'])),
                              StatusChip(t.enumLabel(o['status'] as String), o['status'] == 'ACTIVE' ? ChipTone.success : ChipTone.danger),
                              TextButton(
                                onPressed: () async {
                                  final next = o['status'] == 'ACTIVE' ? 'SUSPENDED' : 'ACTIVE';
                                  if (next == 'SUSPENDED' && !await confirm(context, t.suspendConfirm(o['name'] as String), t.suspend)) return;
                                  if (context.mounted && await runWrite(context, () => api.put('/ops/organizations/${o['id']}/status', {'status': next}))) {
                                    reload();
                                  }
                                },
                                child: Text(o['status'] == 'ACTIVE' ? t.suspend : t.reactivate),
                              ),
                            ],
                        ],
                      ),
                    ),
                    ListView(children: [
                      for (final p in plans)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: AppCard(
                            padding: const EdgeInsets.all(16),
                            child: Row(children: [
                              Expanded(
                                child: Text('${p['name']} (${p['code']}) · ${t.planCaption(inr(p['pricePerFlat']), p['maxFlats'] == null ? t.unlimited : '${p['maxFlats']}', p['monthlyMessages'] as int)}'
                                    '\n${(p['features'] as List).join(', ')}'),
                              ),
                              IconButton(tooltip: t.edit, onPressed: () async {
                                if (await _editPlan(context, p)) reload();
                              }, icon: const Icon(Icons.edit_outlined)),
                            ]),
                          ),
                        ),
                    ]),
                    jobs.isEmpty
                        ? EmptyState(icon: Icons.check_circle_outline, message: t.noFailedJobs)
                        : SingleChildScrollView(
                            child: TableCard(
                              columns: [t.date, t.queue, t.type, t.error, ''],
                              rows: [
                                for (final j in jobs)
                                  [
                                    Text(fmtDateTime(j['enqueuedAt'])),
                                    Text(j['queue'] as String),
                                    Text('${(j['message'] as Map)['type']}'),
                                    SizedBox(width: 360, child: Text('${(j['message'] as Map)['error']}', maxLines: 2, overflow: TextOverflow.ellipsis)),
                                    TextButton(
                                      onPressed: () async {
                                        if (await runWrite(context, () => api.post('/ops/jobs/${j['queue']}/${j['id']}/retry', const {}))) reload();
                                      },
                                      child: Text(t.retry),
                                    ),
                                  ],
                              ],
                            ),
                          ),
                  ]),
                ),
              ]),
            );
          },
        ),
      ),
    );
  }

  Future<bool> _editPlan(BuildContext context, Map p) {
    final t = AppLocalizations.of(context);
    final name = TextEditingController(text: p['name'] as String);
    final price = TextEditingController(text: '${p['pricePerFlat']}');
    final maxFlats = TextEditingController(text: p['maxFlats'] == null ? '' : '${p['maxFlats']}');
    final messages = TextEditingController(text: '${p['monthlyMessages']}');
    final features = TextEditingController(text: (p['features'] as List).join(', '));
    return showFormDialog(
      context,
      title: '${t.edit} ${p['code']}',
      fields: (_) => [
        textField(name, t.title, validator: (v) => requiredText(context, v)),
        textField(price, t.pricePerFlat, prefix: '₹ ', validator: (v) => moneyText(context, v, allowZero: true)),
        textField(maxFlats, t.maxFlatsBlank),
        textField(messages, t.monthlyMessages, validator: (v) => int.tryParse(v ?? '') == null ? t.invalidNumber : null),
        textField(features, t.features),
      ],
      onSave: () => session.api.put('/ops/plans/${p['code']}', {
        'name': name.text.trim(),
        'pricePerFlat': amountOf(price),
        'maxFlats': int.tryParse(maxFlats.text),
        'monthlyMessages': int.parse(messages.text),
        'features': [for (final f in features.text.split(',')) if (f.trim().isNotEmpty) f.trim().toUpperCase()],
      }),
    );
  }
}
