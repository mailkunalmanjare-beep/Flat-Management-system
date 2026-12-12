import 'package:flutter/material.dart';
import 'package:ui_kit/ui_kit.dart';

import '../resident_session.dart';
import 'widgets.dart';

/// P2-RNT-11 (ADR-044): the owner starts the rent agreement, the main tenant adds their part, the operator registers it.
class AgreementScreen extends StatefulWidget {
  const AgreementScreen({super.key, required this.session});

  final ResidentSession session;

  @override
  State<AgreementScreen> createState() => _AgreementScreenState();
}

class _AgreementScreenState extends State<AgreementScreen> {
  bool _editing = false;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    final s = widget.session;
    return ResidentShell(
      session: s,
      title: t.rentAgreement,
      subtitle: t.agreementSubtitle,
      child: !s.isPrimary
          ? ListView(padding: listPadding, children: [Card(child: ListTile(leading: const Icon(Icons.info_outline), title: Text(t.agreementMainTenantOnly)))])
          : Loaded<Rec>(
              key: ValueKey('${s.flatId}$_editing'),
              load: () => s.api.get('/resident/rent-agreement', query: {'flatId': s.flatId!}),
              builder: (context, view, _) => _editing && agreementNeedsTenant(view['agreement'] as Map?)
                  ? AgreementForm(
                      session: s,
                      view: view,
                      onDone: () {
                        setState(() => _editing = false);
                        s.refreshCounts();
                      },
                    )
                  : AgreementView(session: s, view: view, onFill: () => setState(() => _editing = true)),
            ),
    );
  }
}

/// Status, what to do next, the owner's terms and what the tenant sent.
class AgreementView extends StatelessWidget {
  const AgreementView({super.key, required this.session, required this.view, required this.onFill});

  final ResidentSession session;
  final Rec view;
  final VoidCallback onFill;

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    final a = view['agreement'] as Map?;
    if (a == null) return ListView(padding: listPadding, children: [EmptyState(icon: Icons.description_outlined, message: t.agreementNotStarted)]);
    final status = a['status'] as String;
    final reason = a['rejectReason'] as String? ?? '';
    final own = a['ownerPart'] as Map, ten = a['tenantPart'] as Map?;
    void open(String key) => openStored(context, session.api, key);
    return ListView(padding: listPadding, children: [
      AppCard(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(view['flat'] as String, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          StatusChip(t.agr(status), agreementTone(status)),
          const SizedBox(height: 12),
          Text(switch (status) {
            'WAITING_TENANT' => t.agreementYourTurn,
            'IN_PROCESS' => t.agreementInProcessBody,
            'REGISTERED' => t.agreementRegisteredBody,
            'REJECTED' => a['fixBy'] == 'TENANT' ? t.agreementRejectedTenant(reason) : t.agreementRejectedOwner(reason),
            _ => t.agreementSubmittedBody,
          }),
          if (agreementNeedsTenant(a)) ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              key: const ValueKey('fillAgreement'),
              icon: const Icon(Icons.edit_note),
              label: Text(ten == null ? t.agreementFill : t.policeEditResubmit),
              onPressed: onFill,
            ),
          ],
          if (status == 'REGISTERED' && a['agreementKey'] != null) ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              key: const ValueKey('downloadAgreement'),
              icon: const Icon(Icons.download),
              label: Text(t.agreementDownload),
              onPressed: () => open(a['agreementKey'] as String),
            ),
          ],
        ]),
      ),
      const SizedBox(height: 16),
      AgreementPartCard(title: t.agr('terms'), part: own['terms'] as Map?, l: t.agr, extra: [
        (t.agr('owner'), (own['owner'] as Map?)?['name'] as String? ?? '—'),
        (t.agr('property'), view['propertyAddress'] as String? ?? '—'),
      ]),
      if (ten != null) ...[
        AgreementPartCard(title: t.agreementYourDetails, part: ten['tenant'] as Map?, l: t.agr, onOpen: open),
        AgreementPartCard(title: t.agr('witness2'), part: ten['witness'] as Map?, l: t.agr, onOpen: open),
      ],
    ]);
  }
}

/// The tenant's part: own details, witness 2, documents, declaration.
class AgreementForm extends StatefulWidget {
  const AgreementForm({super.key, required this.session, required this.view, required this.onDone});

  final ResidentSession session;
  final Rec view;
  final VoidCallback onDone;

  @override
  State<AgreementForm> createState() => _AgreementFormState();
}

class _AgreementFormState extends State<AgreementForm> {
  final _form = GlobalKey<FormState>();
  late final _agreement = widget.view['agreement'] as Map;
  late final _sent = _agreement['tenantPart'] as Map?;
  late final _prefill = widget.view['prefill'] as Map? ?? const {};
  late final _tenant =
      AgreementPerson(_sent?['tenant'] as Map? ?? {..._prefill, 'mobile': _prefill['phone'], 'address': _prefill['permanentAddress']});
  late final _witness = AgreementPerson(_sent?['witness'] as Map?, witness: true);
  bool _confirmed = false, _busy = false;

  Future<({String key, String name})?> _upload(bool images) => pickAndUpload(context, widget.session.api, 'agreements', imagesOnly: images);

  Future<void> _submit() async {
    final t = l10n(context);
    if (!_form.currentState!.validate()) return toast(context, t.fixHighlighted);
    if (!_confirmed) return toast(context, t.policeConfirmNeeded);
    setState(() => _busy = true);
    final ok = await runWrite(context,
        () => widget.session.api.post('/resident/rent-agreement/${_agreement['id']}', {'tenant': _tenant.toJson(), 'witness': _witness.toJson()}));
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) return;
    toast(context, t.agreementSubmitted);
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final t = l10n(context);
    Widget card(String title, List<Widget> children) => Padding(
          padding: const EdgeInsets.only(bottom: 16),
          child: AppCard(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 12),
              ...children,
            ]),
          ),
        );
    // not a ListView: every field must stay built, or the form would not check the ones off screen
    return SingleChildScrollView(
      padding: listPadding,
      child: Form(
        key: _form,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          card(t.agreementYourDetails, [
            AgreementPersonFields(person: _tenant, l: t.agr),
            AgreementUploads(files: _tenant.files, keys: const ['aadhaarKey', 'panKey', 'photoKey', 'addressProofKey'], l: t.agr, upload: _upload),
          ]),
          card(t.agr('witness2'), [
            AgreementPersonFields(person: _witness, l: t.agr),
            AgreementUploads(files: _witness.files, keys: const ['aadhaarKey', 'photoKey'], optional: const {'photoKey'}, l: t.agr, upload: _upload),
          ]),
          CheckboxListTile(
            key: const ValueKey('agreementConfirm'),
            controlAffinity: ListTileControlAffinity.leading,
            contentPadding: EdgeInsets.zero,
            value: _confirmed,
            title: Text(t.policeDeclaration),
            onChanged: (v) => setState(() => _confirmed = v ?? false),
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 12, children: [
            FilledButton(key: const ValueKey('submitAgreement'), onPressed: _busy ? null : _submit, child: Text(t.agreementSubmit)),
            TextButton(onPressed: widget.onDone, child: Text(t.cancel)),
          ]),
        ]),
      ),
    );
  }
}
