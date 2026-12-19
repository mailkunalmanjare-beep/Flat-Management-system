// Port of admin_web/lib/screens/agreement_apply.dart (P1-ADM-13, ADR-044): start or change a rent agreement; the details that are used again.
import React, { useState } from 'react';
import { View } from 'react-native';
import { addDays, isoDate, toDate } from '../core/format';
import type { Rec } from '../core/money';
import { api, db, rows } from '../core/session';
import { agreementMonths, PartCard, personForm, personJson, PersonFields, Uploads, type AgrUpload } from '../ui/agreement';
import { Btn, Card, Col, EmptyState, Line, Row, T, Tile } from '../ui/base';
import { Check, DateField, Field, FormDialog, Select, SelectField, useForm, type FormState } from '../ui/form';
import { Ic } from '../ui/icons';
import { useLoad } from '../ui/loaded';
import { openDialog, toast } from '../ui/overlay';
import { usePage } from '../ui/routes';
import { C, usePhone } from '../ui/theme';
import { agreementEditable } from './agreement';
import { leaseDialog } from './occupant_dialogs';
import { amount, amountOf, flatLabel, Frame, liveProperties, Load, Page, pickAndUpload, required, Section, t, useOwner } from './ui';

const upload: AgrUpload = (images) => pickAndUpload('agreements', { images });
const labelOf = (l: Rec) => [flatLabel(l.flats), l.flats?.properties?.name, l.occupants?.name].filter(Boolean).join(' · ');

/** Pick a flat with a tenant, then the form. A tenant without a lease gets the lease first. */
export function ApplyAgreementScreen() {
  const { nav } = useOwner(), { query } = usePage(), [flat, setFlat] = useState<string | null>(query.flat ?? null);
  const q = useLoad(async () => {
    const [leases, people] = await Promise.all([
      rows(db.from('leases').select('flat_id, occupants(name), flats(number, blocks(name), properties(name))').eq('status', 'ACTIVE').is('deleted_at', null)),
      rows(db.from('occupants').select('id, name, flat_id, flats!inner(number, status, blocks(name), properties(name))').eq('status', 'ACTIVE').eq('kind', 'TENANT').neq('flats.status', 'OCCUPIED').is('deleted_at', null)),
    ]);
    const by = new Map<string, Rec>(leases.map((l) => [l.flat_id, l]));
    for (const o of people) { if (!by.has(o.flat_id)) by.set(o.flat_id, { flat_id: o.flat_id, flats: o.flats, occupants: o, noLease: [] }); by.get(o.flat_id)!.noLease?.push(o); }
    return [...by.values()].sort((a, b) => labelOf(a).localeCompare(labelOf(b)));
  });
  return (
    <Frame title={t.agrApply}>
      <Load of={q}>
        {(list, reload) => {
          if (!list.length) return <EmptyState icon="door_front_door_outlined" message={t.agrNoTenants} />;
          const it = list.find((l) => l.flat_id === flat);
          return (
            <Page max={760}>
              <Select testID="agrFlat" label={t.agrPickFlat} value={it ? flat : null} onChange={setFlat} options={list.map((l) => ({ value: l.flat_id as string | null, label: labelOf(l) }))} />
              {it?.noLease ? <Card gap={12}><T>{t.tenantNoLease(it.noLease[0].name)}</T><Btn icon="description_outlined" label={t.addLease} style={{ alignSelf: 'flex-start' }} onPress={() => void leaseDialog({ flatId: flat!, occupants: it.noLease }).then((ok) => (ok ? reload() : undefined))} /></Card>
                : it && <Prefilled key={flat} flatId={flat!} onDone={(m) => { toast(m); nav.go('/agreements'); }} onOwnerDetails={() => nav.push('/agreements/owner')} />}
            </Page>
          );
        }}
      </Load>
    </Frame>
  );
}
type FormProps = { flatId: string; prefill: Rec; onDone: (message: string) => void; onOwnerDetails: () => void };
function Prefilled(p: Omit<FormProps, 'prefill'>) {
  const [first, setFirst] = useState<Rec | null>(null), q = useLoad(async () => { const r = await api.get('/rent-agreements/prefill', { flatId: p.flatId }); setFirst((x) => x ?? r); return r; }, 'prefill:' + p.flatId);
  // the form keeps what it started with: coming back from the owner's details must not reset the typed terms
  return <Load of={q}>{() => first && <ApplyForm {...p} prefill={first} />}</Load>;
}

type OwnerForm = { owner: FormState<Rec>; witness: FormState<Rec> };
/** The owner and witness 1, saved once per organization. */
function useOwnerForm(me: Rec | null | undefined, saved: Rec | null): OwnerForm { return { owner: useForm<Rec>(() => personForm(saved?.owner ?? { name: me?.name, mobile: me?.phone, email: me?.email })), witness: useForm<Rec>(() => personForm(saved?.witness, true)) }; }
/** Both are checked, so every missing field shows at once. */
const ownerOk = ({ owner, witness }: OwnerForm) => { const w = witness.ok(), o = owner.ok(); return o && w; };
const saveOwner = ({ owner, witness }: OwnerForm) => api.put('/rent-agreements/profile', { owner: personJson(owner.v), witness: personJson(witness.v, true) });
const WitnessFields = ({ f }: { f: FormState<Rec> }) => <><PersonFields f={f} l={t.agr} witness /><Uploads f={f} keys={['aadhaarKey', 'photoKey']} optional={['photoKey']} l={t.agr} upload={upload} /></>;
const OwnerFields = ({ o }: { o: OwnerForm }) => (
  <Col gap={14}>
    <T c={C.textMuted}>{t.agrOwnerHelp}</T><T w={600}>{t.agr('owner')}</T><PersonFields f={o.owner} l={t.agr} emailRequired /><Uploads f={o.owner} keys={['aadhaarKey', 'panKey', 'photoKey']} l={t.agr} upload={upload} />
    <Line v={6} /><T w={600}>{t.agr('witness1')}</T><WitnessFields f={o.witness} />
  </Col>
);
/** Ownership proof + electricity bill of one property. */
const DocsFields = ({ f }: { f: FormState<Rec> }) => <><SelectField f={f} k="proofType" label={t.agr('proofType') + ' *'} options={['SALE_DEED', 'INDEX_II', 'TAX_RECEIPT'].map((x) => ({ value: x, label: t.agr(x) }))} rule={required} /><Uploads f={f} keys={['ownershipKey', 'electricityKey']} l={t.agr} upload={upload} /></>;
const docsForm = (d?: Rec | null): Rec => ({ proofType: d?.proofType ?? null, ownershipKey: d?.ownershipKey, electricityKey: d?.electricityKey });
const saveDocs = (propertyId: string, { v }: FormState<Rec>) => api.put('/rent-agreements/profile/properties/' + propertyId, { proofType: v.proofType, ownershipKey: v.ownershipKey, electricityKey: v.electricityKey });

/** Steps appear only when something is not saved yet: owner details (once per organization), property documents (once per property), then the terms.
    Also changes a request that is still open to the owner. */
export function ApplyForm({ flatId, prefill: p, onDone, onOwnerDetails }: FormProps) {
  const { s } = useOwner(), open: Rec | null = p.open ?? null, had: Rec = open?.ownerPart?.terms ?? p.lease, sent: Rec | null = open?.ownerPart?.witness ?? null;
  const [steps] = useState<string[]>(() => [...(p.profile ? [] : ['owner']), ...(p.propertyDocs ? [] : ['docs']), 'terms']), [step, setStep] = useState(0), now = steps[step];
  // the witness of an open request when it is not the saved one
  const [other, setOther] = useState(() => !!sent && JSON.stringify(sent) !== JSON.stringify(p.profile?.witness));
  const owner = useOwnerForm(s.me, null), docs = useForm<Rec>(docsForm()), witness = useForm<Rec>(() => personForm(other ? sent : null, true));
  const f = useForm<Rec>(() => {
    const d = toDate(had.startDate), text = (k: string) => (had[k] == null ? '' : String(had[k]));
    // an open-ended lease starts as the usual 11 months
    return { startDate: had.startDate, endDate: had.endDate ?? addDays(isoDate(new Date(d.getFullYear(), d.getMonth() + 11, d.getDate())), -1), purpose: had.purpose ?? 'RESIDENTIAL', maintenance: had.maintenance ?? 'INCLUDED', ...Object.fromEntries(['rent', 'deposit', 'lockInMonths', 'noticeMonths', 'maintenanceAmount'].map((k) => [k, text(k)])) };
  }), v = f.v, datesOk = v.endDate > v.startDate;
  if (open && !agreementEditable(open.status, open.fixBy)) return <Card pad={16}><T>{t.agrLocked}</T></Card>;

  const saveTerms = () => {
    const x = f.v, whole = (k: string) => (x[k].trim() ? +x[k] : null);
    const body = {
      terms: { startDate: x.startDate, endDate: x.endDate, months: agreementMonths(x.startDate, x.endDate), rent: amountOf(x.rent), deposit: amountOf(x.deposit), purpose: x.purpose, lockInMonths: whole('lockInMonths'), noticeMonths: whole('noticeMonths'), maintenance: x.maintenance, maintenanceAmount: x.maintenance === 'TENANT' && x.maintenanceAmount.trim() ? amountOf(x.maintenanceAmount) : null },
      witness: other ? personJson(witness.v, true) : null,
    };
    return open ? api.put('/rent-agreements/' + open.id, body) : api.post('/rent-agreements', { flatId, ...body });
  };
  const next = async () => {
    if (now === 'owner') { if (!ownerOk(owner)) return; await saveOwner(owner); } else if (now === 'docs') { if (!docs.ok()) return; await saveDocs(p.propertyId, docs); } else {
      const w = !other || witness.ok();
      if (!f.ok() || !w) return;
      await saveTerms(); onDone(open ? t.agrSaved : t.agrSent); return;
    }
    setStep(step + 1);
  };
  const pick = (k: string, list: string[]) => <SelectField f={f} k={k} label={t.agr(k) + ' *'} options={list.map((x) => ({ value: x, label: t.agr(x) }))} />;
  const months = (k: string, max: number) => <Field f={f} k={k} label={t.agr(k)} inputMode="numeric" rule={(x) => !!x.trim() && (!/^\d+$/.test(x.trim()) || +x > max) && t.agrBadMonths(max)} />;
  const money = (k: string, need: boolean, zero: boolean) => <Field f={f} k={k} label={t.agr(k) + (need ? ' *' : '')} prefix="₹" inputMode="decimal" rule={(x) => (need || !!x.trim()) && amount(zero)(x)} />;
  const terms = () => (
    <Col gap={14}>
      {!steps.includes('owner') && <Tile lead={<Ic n="check_circle" color={C.success} size={24} />} title={t.agrOwnerDetails} sub={t.agrOwnerHelp} trail={<Btn kind="text" label={t.change} onPress={onOwnerDetails} />} />}
      <DateField f={f} k="startDate" label={t.agr('startDate') + ' *'} first="2000-01-01" /><DateField f={f} k="endDate" label={t.agr('endDate') + ' *'} first="2000-01-01" /><T c={datesOk ? C.textMuted : C.danger}>{datesOk ? t.agrPeriod(agreementMonths(v.startDate, v.endDate)) : t.agrEndBeforeStart}</T>
      {money('rent', true, false)}{money('deposit', true, true)}{pick('purpose', ['RESIDENTIAL', 'COMMERCIAL'])}{months('lockInMonths', 60)}{months('noticeMonths', 12)}{pick('maintenance', ['INCLUDED', 'TENANT', 'NONE'])}{v.maintenance === 'TENANT' && money('maintenanceAmount', false, true)}
      <Check testID="otherWitness" on={other} label={t.agrOtherWitness} onChange={setOther} />{other && <WitnessFields f={witness} />}
    </Col>
  );
  return (
    <Col gap={16}>
      <PartCard title={t.agr('property')} l={t.agr} extra={[[t.agr('flat'), p.flat], [t.address, p.propertyAddress ?? '—'], ...(p.areaSqft != null ? [[t.agr('area'), String(p.areaSqft)] as [string, string]] : []), [t.tenant, [p.tenant.name, p.tenant.phone, p.tenant.email].filter(Boolean).join(' · ')]]} />
      {open?.status === 'REJECTED' && <T c={C.danger}>{t.reasonWas(open.rejectReason ?? '')}</T>}
      <Card gap={16}>
        {steps.map((x, i) => (
          <Col key={x} gap={16}>
            <Row gap={12}><View style={{ width: 28, height: 28, borderRadius: 14, alignItems: 'center', justifyContent: 'center', backgroundColor: i <= step ? C.primary : C.hatch }}>{i < step ? <Ic n="check" size={16} color="#fff" /> : <T s={13} w={600} c="#fff">{i + 1}</T>}</View><View style={{ flex: 1 }}><T w={i === step ? 600 : 400}>{x === 'owner' ? t.agrStepOwner : x === 'docs' ? t.agrDocs : t.agr('terms')}</T></View></Row>
            {i === step && (
              <Col gap={16}>
                {x === 'owner' ? <OwnerFields o={owner} /> : x === 'docs' ? <Col gap={14}><T c={C.textMuted}>{t.agrDocsHelp}</T><DocsFields f={docs} /></Col> : terms()}
                <Btn testID={'agrNext-' + x} disabled={x === 'terms' && !datesOk} style={{ alignSelf: 'flex-start' }} label={x !== 'terms' ? t.agrSaveNext : !open ? t.agrSend : open.status === 'REJECTED' ? t.agrResubmit : t.agrSaveChanges} onPress={next} />
              </Col>
            )}
          </Col>
        ))}
      </Card>
    </Col>
  );
}

/** Change what is used again: owner + witness 1, and each property's documents. */
export function OwnerDetailsScreen() {
  const { nav } = useOwner(), phone = usePhone(), q = useLoad(() => api.get('/rent-agreements/profile'));
  return (
    <Frame title={t.agrOwnerDetails}>
      <Load of={q}>
        {(profile) => (
          <Page max={760}>
            {!phone && <Btn kind="text" icon="arrow_back" label={t.back} style={{ alignSelf: 'flex-start' }} onPress={() => { nav.back(); }} />}
            <OwnerCard saved={profile} /><Section title={t.agrDocs} /><PropertyDocs />
          </Page>
        )}
      </Load>
    </Frame>
  );
}
function OwnerCard({ saved }: { saved: Rec }) {
  const { s } = useOwner(), o = useOwnerForm(s.me, saved);
  return <Card gap={16}><OwnerFields o={o} /><Btn testID="saveOwner" label={t.save} style={{ alignSelf: 'flex-start' }} onPress={async () => { if (ownerOk(o)) { await saveOwner(o); toast(t.agrOwnerSaved); } }} /></Card>;
}
/** Loads on its own, so saving a property's documents does not reset what is typed above. */
function PropertyDocs() {
  const q = useLoad(async () => { const [profile, properties] = await Promise.all([api.get('/rent-agreements/profile'), liveProperties()]); return { docs: (profile.propertyDocs ?? {}) as Rec, properties }; });
  return (
    <Load of={q}>
      {({ docs, properties }, reload) => (
        <Card pad={12}>
          {properties.map((p) => { const d = docs[p.id]; return <Tile key={p.id} lead={<Ic n={d ? 'check_circle' : 'upload_file'} size={24} color={d ? C.success : C.textSecondary} />} title={p.name} sub={d ? t.agrDocsSaved : t.agrDocsMissing} trail={<Btn kind="outlined" small label={d ? t.change : t.agr('upload')} onPress={() => void openDialog((close) => <DocsDialog p={p} saved={d} close={close} />).then((ok) => (ok ? reload() : undefined))} />} />; })}
        </Card>
      )}
    </Load>
  );
}
function DocsDialog({ p, saved, close }: { p: Rec; saved?: Rec; close: (v?: any) => void }) {
  const f = useForm<Rec>(docsForm(saved));
  return <FormDialog title={p.name} close={close} f={f} save={() => saveDocs(p.id, f)}><DocsFields f={f} /></FormDialog>;
}
