// Port of resident_app/lib/screens/agreement_screen.dart (P2-RNT-11, ADR-044).
import React, { useState } from 'react';
import { agreementTone, PartCard, personForm, PersonFields, personJson, Uploads } from '../ui/agreement';
import { Btn, Card, Chip, EmptyState, H2, Row, T, Tile } from '../ui/base';
import { Check, useForm } from '../ui/form';
import { Loaded, useLoad } from '../ui/loaded';
import { toast } from '../ui/overlay';
import { agreementNeedsTenant, type Rec } from './session';
import { Frame, Narrow, openStored, pickAndUpload, useTenant } from './ui';

/** The owner starts the rent agreement, the main tenant adds their part, the operator registers it. */
export function AgreementScreen() {
  const { s, t } = useTenant(), [editing, setEditing] = useState(false);
  const q = useLoad(() => (s.isPrimary ? s.api.get('/resident/rent-agreement', { flatId: s.flatId! }) : Promise.resolve({})), `agreement:${s.flatId}:${editing}`);
  return (
    <Frame title={t.rentAgreement} subtitle={t.agreementSubtitle}>
      {!s.isPrimary ? <Narrow><Card pad={14}><Tile icon="info_outline" title={t.agreementMainTenantOnly} /></Card></Narrow> : (
        <Loaded<Rec> of={q} retry={t.retry}>
          {(view) => <Narrow gap={16}>{editing && agreementNeedsTenant(view.agreement) ? <AgreementForm view={view} onDone={() => { setEditing(false); void s.refreshCounts(); }} /> : <AgreementView view={view} onFill={() => setEditing(true)} />}</Narrow>}
        </Loaded>
      )}
    </Frame>
  );
}
/** Status, what to do next, the owner's terms and what the tenant sent. */
function AgreementView({ view, onFill }: { view: Rec; onFill: () => void }) {
  const { s, t } = useTenant(), a = view.agreement;
  if (!a) return <EmptyState icon="description_outlined" message={t.agreementNotStarted} />;
  const open = (key: string) => openStored(s, key), reason = a.rejectReason ?? '', own = a.ownerPart, ten = a.tenantPart;
  const body = a.status === 'WAITING_TENANT' ? t.agreementYourTurn : a.status === 'IN_PROCESS' ? t.agreementInProcessBody : a.status === 'REGISTERED' ? t.agreementRegisteredBody
    : a.status !== 'REJECTED' ? t.agreementSubmittedBody : a.fixBy === 'TENANT' ? t.agreementRejectedTenant(reason) : t.agreementRejectedOwner(reason);
  return (
    <>
      <Card pad={16} gap={10} style={{ alignItems: 'flex-start' }}>
        <H2>{view.flat}</H2><Chip label={t.agr(a.status)} t={agreementTone(a.status)} /><T>{body}</T>
        {agreementNeedsTenant(a) && <Btn testID="fillAgreement" icon="edit_note" label={ten ? t.policeEditResubmit : t.agreementFill} onPress={onFill} />}
        {a.status === 'REGISTERED' && a.agreementKey && <Btn testID="downloadAgreement" icon="download" label={t.agreementDownload} onPress={() => open(a.agreementKey)} />}
      </Card>
      <PartCard title={t.agr('terms')} part={own.terms} l={t.agr} extra={[[t.agr('owner'), own.owner?.name ?? '—'], [t.agr('property'), view.propertyAddress ?? '—']]} />
      {ten && <><PartCard title={t.agreementYourDetails} part={ten.tenant} l={t.agr} onOpen={open} /><PartCard title={t.agr('witness2')} part={ten.witness} l={t.agr} onOpen={open} /></>}
    </>
  );
}
/** The tenant's part: own details, witness 2, documents, declaration. */
function AgreementForm({ view, onDone }: { view: Rec; onDone: () => void }) {
  const { s, t } = useTenant(), a = view.agreement, sent = a.tenantPart, known = view.prefill ?? {}, [sure, setSure] = useState(false);
  const me = useForm(() => personForm(sent?.tenant ?? { ...known, mobile: known.phone, address: known.permanentAddress })), w = useForm(() => personForm(sent?.witness, true));
  const upload = (images: boolean) => pickAndUpload(s.api, 'agreements', images);
  const submit = async () => {
    const other = w.ok(), mine = me.ok(); // the tenant's own first wrong field is scrolled to last, so it wins
    if (!mine || !other) return toast(t.fixHighlighted);
    if (!sure) return toast(t.policeConfirmNeeded);
    await s.api.post('/resident/rent-agreement/' + a.id, { tenant: personJson(me.v), witness: personJson(w.v, true) });
    toast(t.agreementSubmitted); onDone();
  };
  return (
    <>
      <Card pad={16} gap={14} testID="tenantPart"><H2>{t.agreementYourDetails}</H2><PersonFields f={me} l={t.agr} /><Uploads f={me} keys={['aadhaarKey', 'panKey', 'photoKey', 'addressProofKey']} l={t.agr} upload={upload} /></Card>
      <Card pad={16} gap={14} testID="witnessPart"><H2>{t.agr('witness2')}</H2><PersonFields f={w} l={t.agr} witness /><Uploads f={w} keys={['aadhaarKey', 'photoKey']} optional={['photoKey']} l={t.agr} upload={upload} /></Card>
      <Check testID="agreementConfirm" on={sure} onChange={setSure} label={t.policeDeclaration} />
      <Row wrap gap={12}><Btn testID="submitAgreement" label={t.agreementSubmit} onPress={submit} /><Btn kind="text" label={t.cancel} onPress={onDone} /></Row>
    </>
  );
}
