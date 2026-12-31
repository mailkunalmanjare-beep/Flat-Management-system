// Port of admin_web/lib/screens/occupant_dialogs.dart: tenants, invites, leases, deposits, move-out, documents. Each resolves with true when something was saved.
import * as Clipboard from 'expo-clipboard';
import React, { useRef, useState } from 'react';
import { Pressable, View } from 'react-native';
import { LANGUAGES, type Lang } from '../core/lang';
import { addDays, fmtDate, inr, isoDate, num, ordinal, toDate, today } from '../core/format';
import type { Rec } from '../core/money';
import { Rules } from '../core/rules';
import { api, db, row, rows } from '../core/session';
import { openUrl } from '../device';
import { Btn, Col, IconBtn, Note, Row, T } from '../ui/base';
import { Art } from '../ui/art';
import { Choices, Bind, Check, DateField, Field, FormDialog, SelectField, useForm, type FormState } from '../ui/form';
import { confirm, Dialog, openDialog, toast } from '../ui/overlay';
import { Steps, type Step } from '../ui/steps';
import { C, R, usePhone } from '../ui/theme';
import { payModes } from './billing_dialogs';
import { bachelorsBody, documents, HouseChoice, PaperRow, PAPERS, payerOf, PayerChoice, PeopleList, persons, type House, type Mate, type Papers } from './household';
import { depositPaid } from './paid';
import { counts, allFlats, amount, amountOf, fetched, FieldRow, FlatField, flatLabel, newKey, openPdf, options, pickAndUpload, refreshCounts, required, t } from './ui';

type Close = (v?: any) => void;
const ask = async (render: (close: Close) => React.ReactNode) => { const ok = !!(await openDialog<unknown>(render)); if (ok) refreshCounts(); return ok; };
const local = (e164?: string | null) => (e164 ?? '').replace('+91', ''), digits = (v: string) => v.replace(/\s/g, ''), e164 = (v: string) => '+91' + digits(v);
const tenDigits = (v: string) => !/^[6-9]\d{9}$/.test(digits(v)) && t.tenDigitMobile;
const optionalEmail = (v: string) => !!v.trim() && !Rules.email(v.trim()) && t.invalidEmail;
const whole = (lo: number, hi: number) => (v: string) => (!/^\d+$/.test(v.trim()) || +v < lo || +v > hi) && t.invalidNumber;
const Mobile = ({ f }: { f: FormState<any> }) => <Field f={f} k="phone" label={t.mobile} prefix="+91" inputMode="tel" placeholder="9876543210" rule={tenDigits} />;
const Money = ({ f, k, label, rule }: { f: FormState<any>; k: string; label: string; rule: (v: string) => string | false }) => <Field f={f} k={k} label={label} prefix="₹" inputMode="decimal" rule={rule} />;
const DayFields = ({ f }: { f: FormState<any> }) => (
  <Row top gap={12}><View style={{ flex: 1 }}><Field f={f} k="dueDay" label={t.paymentDay} inputMode="numeric" rule={whole(1, 28)} /></View><View style={{ flex: 1 }}><Field f={f} k="grace" label={t.graceDaysLease} inputMode="numeric" rule={whole(0, 15)} /></View></Row>
);
const orgDays = () => row(db.from('org_settings').select('due_day, grace_days').maybeSingle());
const days = (s?: Rec | null) => ({ dueDay: String(s?.due_day ?? 5), grace: String(Math.min(15, Math.max(0, s?.grace_days ?? 3))) });
/** Light meter when the tenant moves in (P3-OPR-06): the first light bill counts from it. Optional. */
const meterStart = () => ({ meter: '', meterOn: today() });
const meterTerms = (v: Rec) => v.meter.trim() ? { meterReading: amountOf(v.meter), meterReadOn: v.meterOn } : {};
const MeterStart = ({ f }: { f: FormState<any> }) => (
  <Col gap={10}>
    <T w={600}>{t.meterStart}</T><T s={13} c={C.textMuted}>{t.meterStartHelp}</T>
    <FieldRow><Field f={f} k="meter" label={t.meterStartReading} inputMode="decimal" rule={(x) => !!x.trim() && amount(true)(x)} />{!!f.v.meter.trim() && <DateField f={f} k="meterOn" label={t.meterStartDate} last={today()} />}</FieldRow>
  </Col>
);
/** P1-NOT-07: '' = the language of all messages (Settings). */
const MessagesIn = ({ f }: { f: FormState<any> }) => <SelectField f={f} k="language" label={t.messagesInLanguage} options={[{ value: '', label: `${t.sameForAll} (${LANGUAGES.find((l) => l.value === counts.language)!.label})` }, ...LANGUAGES]} />;
const Invite = ({ f }: { f: FormState<any> }) => <Check on={f.v.invite} label={t.sendResidentInvite} sub={t.sendResidentInviteHelp} onChange={(invite) => f.set({ invite })} />;
/** The current people of a flat (tenants, family, owner living there). */
const occupantsOf = (flatId: string) => rows(db.from('occupants').select('id, name, phone, kind').eq('flat_id', flatId).eq('status', 'ACTIVE').is('deleted_at', null).order('created_at'));

/** ADR-050: the login ID and password after an invite. `invite` is the server's answer: {id, appUrl, password}. The password is shown only now. */
export function showInvited({ name, phone, invite, language }: { name: string; phone: string; invite: Rec; language?: Lang | '' }) {
  const message = counts.texts(phone, language).inviteMessage(name, invite.appUrl ?? '', local(phone), invite.password ?? ''), line = (k: string, v: string) => <Row gap={8} style={{ paddingVertical: 4 }}><View style={{ width: 130 }}><T c={C.textMuted}>{k}</T></View><View style={{ flex: 1 }}><T w={600} sel>{v}</T></View></Row>;
  return openDialog((close) => (
    <Dialog title={t.inviteCreated} icon={<Art pic="welcome" size={140} />} close={() => close()} actions={[
      { label: t.close, kind: 'text', onPress: () => close() }, { label: t.copyDetails, icon: 'copy', kind: 'text', onPress: async () => { await Clipboard.setStringAsync(message); toast(t.detailsCopied); } },
      { label: t.shareWhatsapp, icon: 'chat_outlined', onPress: () => openUrl(`https://wa.me/${phone.replace('+', '')}?text=${encodeURIComponent(message)}`) },
    ]}>{line(t.website, invite.appUrl ?? '')}{line(t.loginId, local(phone))}{line(t.password, invite.password ?? '')}<T s={13} c={C.textMuted} style={{ marginTop: 8 }}>{t.passwordOnce}</T></Dialog>
  ));
}
/** The sign-in details again: the password is not kept, so the tenant gets a new one. Invites the tenant when that was never done. */
export async function shareLogin(id: string, { name, phone }: Rec): Promise<void> {
  const had = await row(db.from('resident_invites').select('id, name, phone').eq('occupant_id', id).eq('relation', 'PRIMARY').is('revoked_at', null).limit(1).maybeSingle());
  if (had) await newPassword(had); else await showInvited({ name, phone, invite: await api.post(`/occupants/${id}/invite`, { name, phone }) });
}
export async function newPassword({ id, name, phone }: Rec): Promise<void> {
  if (await confirm({ title: t.makePassword, body: t.newPasswordHelp(name), ok: t.makePassword, cancel: t.cancel })) await showInvited({ name, phone, invite: await api.post(`/invites/${id}/password`, {}) });
}

/** P1-OCC-01 add / edit occupant. The tenant fills in everything else through KYC in the resident app.
    A vacant flat (or none chosen yet): tenant with rent terms; an occupied one: a person only. */
export async function occupantDialog({ flatId, occupant, easy }: { flatId?: string; occupant?: Rec; /** Phones: the steps also for a tenant without a lease. */ easy?: boolean }): Promise<boolean> {
  if (!occupant) {
    const now = await fetched(async () => {
      const status = flatId ? (await row(db.from('flats').select('status').eq('id', flatId).single()))!.status : null;
      // a tenant saved without a lease gets the lease, not a second tenant
      return { status, tenants: flatId && status !== 'OCCUPIED' ? (await occupantsOf(flatId)).filter((o) => o.kind === 'TENANT') : [] };
    });
    if (!now) return false;
    if (now.status !== 'OCCUPIED') return now.tenants.length && !easy ? leaseDialog({ flatId: flatId!, occupants: now.tenants }) : onboardDialog({ flatId, tenant: now.tenants[0] });
  }
  let invited: Parameters<typeof showInvited>[0] | undefined;
  const ok = await ask((close) => <OccupantDialog flatId={flatId ?? occupant?.flat_id} o={occupant} close={close} onInvited={(x) => { invited = x; }} />);
  if (ok && invited) await showInvited(invited);
  return ok;
}
function OccupantDialog({ flatId, o, close, onInvited }: { flatId: string; o?: Rec; close: Close; onInvited: (x: Parameters<typeof showInvited>[0]) => void }) {
  const f = useForm({ name: o?.name ?? '', phone: local(o?.phone), email: o?.email ?? '', invite: !o, language: (o?.message_language ?? '') as Lang | '' });
  const save = async () => {
    const name = f.v.name.trim(), phone = e164(f.v.phone), body = { flatId, name, phone, email: f.v.email.trim() || null, kind: o?.kind ?? 'TENANT', ...(f.v.language !== (o?.message_language ?? '') ? { messageLanguage: f.v.language } : {}) };
    if (o) return api.put('/occupants/' + o.id, body);
    // ADR-039: a number that belongs to someone else stops the save here, before the tenant exists
    if (f.v.invite) await api.post('/invites/check', { name, phone });
    const r = await api.post('/occupants', body);
    if (f.v.invite) onInvited({ name, phone, language: f.v.language, invite: await api.post(`/occupants/${r.id}/invite`, { name, phone }) });
    return true;
  };
  return (
    <FormDialog title={o ? t.editOccupant : t.addOccupant} width={520} close={close} f={f} save={save}>
      <T c={C.textMuted}>{t.occupantShortHelp}</T><Field f={f} k="name" label={t.fullName} autoCapitalize="words" rule={required} /><Mobile f={f} /><Field f={f} k="email" label={t.email} inputMode="email" autoCapitalize="none" rule={optionalEmail} /><MessagesIn f={f} />{!o && <Invite f={f} />}
    </FormDialog>
  );
}

/** P1-OCC-02/03 new lease (flat → OCCUPIED, deposit due created) or edit: rent, payment day, grace, and fixed monthly maintenance / water (flat charges).
    Changes apply from the next bill; the audit log keeps who changed what. */
export async function leaseDialog({ flatId, occupants = [], lease }: { flatId: string; occupants?: Rec[]; lease?: Rec }): Promise<boolean> {
  const r = await fetched(() => Promise.all([orgDays(), rows(db.from('flat_charges').select('id, charge_type, calc, rate, label, active_from, active_to').eq('flat_id', flatId).is('deleted_at', null).is('active_to', null).eq('calc', 'FIXED').in('charge_type', ['MAINTENANCE', 'WATER']))]));
  return r ? ask((close) => <LeaseDialog flatId={flatId} occupants={occupants} lease={lease} settings={r[0]} charges={r[1]} close={close} />) : false;
}
function LeaseDialog({ flatId, occupants, lease, settings, charges, close }: { flatId: string; occupants: Rec[]; lease?: Rec; settings: Rec | null; charges: Rec[]; close: Close }) {
  const had = useRef<Record<string, Rec | undefined>>(Object.fromEntries(charges.map((c) => [c.charge_type, c])));
  const f = useForm(() => ({
    occupant: occupants.length === 1 ? occupants[0].id : null, start: lease?.start_date ?? today(), end: lease?.end_date ?? null, deposit: String(lease?.deposit_amount ?? '0'), rent: String(lease?.monthly_rent ?? ''), increase: String(lease?.rent_increase_pct ?? '0'),
    ...(lease ? { dueDay: String(lease.due_day), grace: String(lease.grace_days) } : days(settings)), maintenance: String(had.current.MAINTENANCE?.rate ?? ''), water: String(had.current.WATER?.rate ?? ''), ...meterStart(),
  }));
  const optionalMoney = (v: string) => !!v.trim() && amount(true)(v);
  /** A fixed monthly charge: added, changed, or (blank) ended. */
  const saveCharge = async (type: string, text: string) => {
    const old = had.current[type], rate = amountOf(text);
    if (old ? rate && num(old.rate) === num(rate) : !rate) return;
    // a new lease has it from its first month; a change applies from next month
    const d = lease ? new Date() : toDate(f.v.start), from = isoDate(new Date(d.getFullYear(), d.getMonth() + (lease ? 1 : 0), 1));
    if (old) {
      const last = addDays(from, -1); // close the old amount at the end of the month before, or remove it if it never applied
      if (old.active_from > last) await api.delete('/charges/' + old.id);
      else await api.put('/charges/' + old.id, { flatId, chargeType: type, calc: 'FIXED', rate: String(old.rate), label: old.label ?? '', activeFrom: old.active_from, activeTo: last });
      had.current[type] = undefined; // a second Save must not close it again
    }
    if (rate) had.current[type] = { id: (await api.post('/charges', { flatId, chargeType: type, calc: 'FIXED', rate, label: '', activeFrom: from, activeTo: null })).id, rate, label: '', active_from: from };
  };
  const both = async () => { await saveCharge('MAINTENANCE', f.v.maintenance); await saveCharge('WATER', f.v.water); };
  const save = async () => {
    const v = f.v, terms = { monthlyRent: amountOf(v.rent), rentIncreasePct: v.increase.trim(), dueDay: +v.dueDay, graceDays: +v.grace };
    if (lease) { await api.put('/leases/' + lease.id, { endDate: v.end, ...terms }); return both(); }
    await both(); // ADR-040: charges first, so the first bill (made when the lease is saved) already has them
    await api.post('/leases', { flatId, occupantId: v.occupant, startDate: v.start, endDate: v.end, depositAmount: amountOf(v.deposit), ...terms, ...meterTerms(v) });
  };
  return (
    <FormDialog title={lease ? t.editLease : t.newLease} width={520} close={close} f={f} save={save}>
      {!lease && <><SelectField f={f} k="occupant" label={t.occupant} options={occupants.map((o) => ({ value: o.id, label: o.name }))} rule={(v) => !v && t.addOccupantFirst} /><DateField f={f} k="start" label={t.startDate} /></>}
      <DateField f={f} k="end" label={t.endDateOptional} first={f.v.start} clear />{!lease && <Money f={f} k="deposit" label={t.depositAmount} rule={amount(true)} />}
      <T w={600}>{t.rentAndPayment}</T><Money f={f} k="rent" label={t.monthlyRent} rule={amount()} /><DayFields f={f} />
      <FieldRow><Money f={f} k="maintenance" label={t.maintenancePerMonth} rule={optionalMoney} /><Money f={f} k="water" label={t.waterPerMonth} rule={optionalMoney} /></FieldRow>
      <Field f={f} k="increase" label={t.rentIncrease} inputMode="decimal" rule={(v) => !(v.trim() !== '' && +v >= 0 && +v <= 100) && t.invalidNumber} />{lease ? <T c={C.textMuted}>{t.rentChangeNote}</T> : <MeterStart f={f} />}
    </FormDialog>
  );
}

/** P1-PAY-07 deposit received (a DEPOSIT payment with a receipt). */
export async function depositPaymentDialog(lease: Rec, due: number) {
  const p = await openDialog<Rec>((close) => <DepositPayment lease={lease} due={due} close={close} />);
  if (!p) return false;
  refreshCounts();
  void depositPaid(lease.occupant_id, { id: p.id, receiptNo: p.receiptNo, amount: p.amount, what: t.deposit, left: due - Number(p.amount) });
  return true;
}
function DepositPayment({ lease, due, close }: { lease: Rec; due: number; close: Close }) {
  const f = useForm({ amount: due > 0 ? due.toFixed(2) : '', mode: 'UPI', reference: '' }), [key] = useState(newKey);
  return <FormDialog title={t.recordDeposit} close={close} f={f} save={async () => ({ amount: amountOf(f.v.amount), ...(await api.post(`/leases/${lease.id}/deposit-payments`, { amount: amountOf(f.v.amount), mode: f.v.mode, reference: f.v.reference }, key)) })}><Money f={f} k="amount" label={t.amount} rule={amount()} /><Choices label={t.mode} value={f.v.mode} options={options(payModes)} onChange={(mode) => f.set({ mode })} /><Field f={f} k="reference" label={t.reference} /></FormDialog>;
}
/** P1-OCC-05 deductions kept from the deposit at move-out. */
export const deductionsDialog = (deposit: Rec) => ask((close) => <Deductions deposit={deposit} close={close} />);
function Deductions({ deposit, close }: { deposit: Rec; close: Close }) {
  const had: Rec[] = deposit.deductions ?? [], next = useRef(had.length), [lines, setLines] = useState(had.map((_, i) => i));
  const f = useForm<Rec>(() => Object.fromEntries(had.flatMap((d, i) => [['label' + i, d.label], ['amount' + i, String(d.amount)]])));
  return (
    <FormDialog title={t.deductions} width={520} close={close} f={f} save={() => api.put(`/deposits/${deposit.id}/deductions`, lines.map((i) => ({ label: f.v['label' + i].trim(), amount: amountOf(f.v['amount' + i]) })))}>
      <T s={13} c={C.textMuted}>{t.deductionsHelp}</T>
      {lines.map((i) => <Row key={i} top gap={8}><View style={{ flex: 3 }}><Field f={f} k={'label' + i} label={t.description} rule={required} /></View><View style={{ flex: 2 }}><Money f={f} k={'amount' + i} label={t.amount} rule={amount()} /></View><IconBtn n="close" label={t.remove} onPress={() => setLines(lines.filter((x) => x !== i))} /></Row>)}
      <Btn kind="text" icon="add" label={t.addLine} style={{ alignSelf: 'flex-start' }} onPress={() => { const i = next.current++; f.set({ ['label' + i]: '', ['amount' + i]: '' }); setLines([...lines, i]); }} />
    </FormDialog>
  );
}

/** P1-OCC-06 move-out: final invoice → deposit pays dues → deductions kept → refund. Shows the settlement after. */
export async function moveOutDialog(lease: Rec, photos?: () => void): Promise<boolean> {
  const r = await openDialog<Rec>((close) => <MoveOut lease={lease} photos={photos} close={close} />);
  if (!r) return false;
  refreshCounts();
  const line = (k: string, v: string, c?: string, w?: 600) => <Row key={k} gap={8} style={{ paddingVertical: 6 }}><View style={{ flex: 1 }}><T>{k}</T></View><T w={w} c={c}>{v}</T></Row>;
  await openDialog((close) => (
    <Dialog title={t.settlement} close={() => close()} actions={[{ label: t.downloadPdf, kind: 'text', onPress: () => openPdf(`/leases/${lease.id}/settlement`, 'settlement') }, { label: t.close, onPress: () => close() }]}>
      {line(t.depositHeld, inr(r.depositHeld, true))}{(r.deductions as Rec[]).map((d, i) => <View key={i}>{line(d.label, '− ' + inr(d.amount, true))}</View>)}{line(t.duesFromDeposit, '− ' + inr(r.duesPaidFromDeposit, true))}{line(t.refund, inr(r.refund, true), undefined, 600)}{num(r.advanceReturned) > 0 && line(t.advanceBack, inr(r.advanceReturned, true), undefined, 600)}{num(r.duesLeft) > 0 && line(t.duesLeft, inr(r.duesLeft, true), C.danger)}
    </Dialog>
  ));
  return true;
}
function MoveOut({ lease, photos, close }: { lease: Rec; photos?: () => void; close: Close }) {
  const f = useForm({ end: today() < lease.start_date ? lease.start_date : today(), mode: 'BANK' });
  return (
    <FormDialog title={t.moveOut} saveLabel={t.moveOutConfirm} danger close={close} f={f} save={() => api.post(`/leases/${lease.id}/move-out`, { endDate: f.v.end, refundMode: f.v.mode })}>
      {photos && <Note icon="photo_camera" action={<Btn testID="photosFirst" small kind="outlined" label={t.roomPhotos} onPress={() => { close(); photos(); }} />}>{t.roomFirst}</Note>}
      <T>{t.moveOutHelp}</T><DateField f={f} k="end" label={t.moveOutDate} first={lease.start_date} /><Choices label={t.refundMode} value={f.v.mode} options={options(payModes)} onChange={(mode) => f.set({ mode })} />
    </FormDialog>
  );
}

/** P1-OCC-04 attach a document (uploaded to storage first). */
export const documentDialog = (occupantId: string) => ask((close) => <DocumentDialog id={occupantId} close={close} />);
function DocumentDialog({ id, close }: { id: string; close: Close }) {
  const f = useForm({ type: 'AGREEMENT', file: null as { key: string; name: string } | null });
  return (
    <FormDialog title={t.addDocument} close={close} f={f} save={() => api.post(`/occupants/${id}/documents`, { docType: f.v.type, fileKey: f.v.file!.key, fileName: f.v.file!.name })}>
      <SelectField f={f} k="type" label={t.documentType} options={options(['AADHAAR', 'PAN', 'PASSPORT', 'PHOTO', 'FAMILY_PHOTO', 'SIGNATURE', 'POLICE_VERIFICATION', 'AGREEMENT', 'ID_PROOF', 'OTHER'])} />
      <Bind f={f} k="file" rule={(v) => !v && t.chooseFileFirst}>
        <Btn kind="outlined" icon="upload_file" label={f.v.file?.name ?? t.uploadFile} style={{ alignSelf: 'flex-start' }} onPress={async () => { const file = await pickAndUpload('documents'); if (file) f.set({ file }); }} />{f.err.file && <T s={12} c={C.danger}>{f.err.file}</T>}
      </Bind>
    </FormDialog>
  );
}

/** When the first bill is due. Same rule as the server (ADR-040): always a full month; the move-in month is due on the payment day,
    or on the move-in day when that is later; never in the past. Months before this one are not billed. */
export function firstBillDue(start: string, dueDay: number, now: string): string {
  const day = `${(start > now ? start : now).slice(0, 7)}-${String(dueDay).padStart(2, '0')}`, due = start > day ? start : day;
  return due < now ? now : due;
}

/** P1-OCC-01/02 Add occupant: one request saves occupant + lease + deposit together or not at all; optionally invites the tenant.
    `inviteTenant` = "Invite tenant" (P2-RES-01): any flat, always invites; the rent part shows only when the flat has no lease yet, so an invited tenant always ends up with one. */
export async function onboardDialog({ flatId, inviteTenant = false, tenant }: { flatId?: string; inviteTenant?: boolean; tenant?: Rec }): Promise<boolean> {
  const r = await fetched(() => Promise.all([allFlats(), orgDays()]));
  return r ? tenantForm({ flats: r[0].filter((f) => inviteTenant || f.status === 'VACANT' || f.id === flatId), settings: r[1], occupantsOf, flatId, inviteTenant, tenant }) : false;
}
type TenantForm = { flats: Rec[]; settings?: Rec | null; occupantsOf: (flatId: string) => Promise<Rec[]>; flatId?: string; inviteTenant?: boolean; /** Already lives there, without a lease. */ tenant?: Rec };
/** The form of onboardDialog, with its data passed in. */
export async function tenantForm(p: TenantForm): Promise<boolean> {
  let invited: Parameters<typeof showInvited>[0] | undefined;
  const ok = await ask((close) => <TenantDialog {...p} close={close} onInvited={(x) => { invited = x; }} />);
  if (ok && invited) await showInvited(invited);
  return ok;
}
function TenantDialog({ flats, settings, occupantsOf: people, flatId, inviteTenant, tenant: here, close, onInvited }: TenantForm & { close: Close; onInvited: (x: Parameters<typeof showInvited>[0]) => void }) {
  const phone = usePhone(), [more, setMore] = useState(false), leased = useRef(false); // saved by an earlier try whose invite failed
  // tenant = already in the chosen flat, without a lease
  const f = useForm({ flat: flatId ?? null, tenant: (here ?? null) as Rec | null, name: here?.name ?? '', phone: local(here?.phone), email: '', start: today(), end: null as string | null, rent: '', deposit: '0', ...days(settings), ...meterStart(), invite: true, language: '' as Lang | '',
    house: (phone ? null : 'FAMILY') as House | null, papers: {} as Papers, people: [] as Mate[], relatives: [] as Mate[], payer: null as number | null }), v = f.v;
  const needsLease = () => !leased.current && flats.some((x) => x.id === f.v.flat && x.status !== 'OCCUPIED');
  /** P1-OCC-10: asked for a new lease, not when the tenant already lives there. */
  const asksHouse = !v.tenant && (needsLease() || (!v.flat && !inviteTenant)), shared = asksHouse && v.house === 'BACHELORS', payer = payerOf(v.people, v.payer);
  const familyPart = <Col gap={14}><PeopleList f={f} family /><PaperRow type="FAMILY_PHOTO" f={f} /></Col>;
  const pickFlat = async (id: string | null) => {
    leased.current = false;
    if (!id || !needsLease()) return f.set({ tenant: null });
    let list: Rec[];
    try { list = await people(id); } catch { return; } // saving reads them again
    if (f.v.flat !== id) return;
    const tenant = list.find((o) => o.kind === 'TENANT') ?? null;
    if (tenant || f.v.tenant) f.set({ tenant, name: tenant?.name ?? '', phone: local(tenant?.phone) });
  };
  const save = async () => {
    const x = f.v, one = shared ? payer! : x, name = one.name.trim().replace(/\s+/g, ' '), phone = e164(one.phone);
    const house = !asksHouse ? {} : shared ? await bachelorsBody(x.people, payer!) : { household: 'FAMILY', documents: await documents(x.papers), ...(x.relatives.length ? { people: await persons(x.relatives) } : {}) };
    // someone already in the flat (same mobile or name) is used again, never added twice
    let id: string | undefined = (await people(x.flat!)).find((o) => o.phone === phone || o.name.trim().toLowerCase() === name.toLowerCase())?.id;
    const invite = inviteTenant || x.invite, language = x.language ? { messageLanguage: x.language } : {};
    // ADR-039: a number that belongs to someone else stops the save here
    if (invite) await api.post('/invites/check', { ...(id ? { occupantId: id } : {}), name, phone });
    if (needsLease()) {
      const terms = { flatId: x.flat, startDate: x.start, endDate: x.end, monthlyRent: Number(amountOf(x.rent)), depositAmount: Number(amountOf(x.deposit)), dueDay: +x.dueDay, graceDays: +x.grace, ...meterTerms(x), ...house };
      if (id) await api.post('/leases', { ...terms, occupantId: id }); else id = (await api.post('/occupants/onboard', { ...terms, name, phone, email: x.email.trim() || null, ...language })).occupantId;
      leased.current = true;
    }
    id ??= (await api.post('/occupants', { flatId: x.flat, name, phone, kind: 'TENANT', ...language })).id;
    if (invite) {
      try { onInvited({ name, phone, language: x.language, invite: await api.post(`/occupants/${id}/invite`, { name, phone }) }); } catch (e) {
        if (inviteTenant) throw e; // Add occupant: the tenant is saved even if the invite fails; it can be sent again from Resident app → Invites
      }
    }
    return true;
  };
  const rent = Number(amountOf(v.rent)), day = whole(1, 28)(v.dueDay) ? 0 : +v.dueDay, chosen = flats.find((x) => x.id === v.flat);
  if (phone) {
    const line = (k: string, x: string) => <Row between gap={12} style={{ paddingVertical: 9, borderBottomWidth: 1, borderColor: C.divider }}><T c={C.textMuted}>{k}</T><T w={600} right style={{ flexShrink: 1 }}>{x}</T></Row>;
    const places = [...new Set(flats.map((x) => x.properties?.name as string))], lease = needsLease() || (!v.flat && !inviteTenant), ok = () => f.ok();
    const steps: Step[] = [
      ...(flatId ? [] : [{
        title: t.whichFlat, help: !flats.length ? undefined : inviteTenant ? t.whichFlatInvite : t.whichFlatHelp, off: !v.flat,
        body: (next: () => void) => <Col gap={16}>{!flats.length && <T c={C.danger}>{t.noVacantFlats}</T>}{places.map((p) => (
          <Col key={p} gap={8}>{places.length > 1 && <T w={600}>{p}</T>}<Row wrap gap={8}>{flats.filter((x) => x.properties?.name === p).map((x) => {
            const on = x.id === v.flat;
            return <Pressable key={x.id} testID={'pick-' + x.id} role="button" aria-selected={on} onPress={() => { f.set({ flat: x.id }); void pickFlat(x.id); next(); }} style={({ pressed }) => ({ minWidth: 96, minHeight: 60, paddingHorizontal: 14, alignItems: 'center', justifyContent: 'center', borderRadius: R.md, borderWidth: 1.5, borderColor: on ? C.primary : C.inputBorder, backgroundColor: on || pressed ? C.primarySoft : C.surface })}><T s={17} w={600} c={C.primaryDark}>{flatLabel(x)}</T></Pressable>;
          })}</Row></Col>
        ))}</Col>,
      }]),
      ...(asksHouse ? [{ title: t.whoLives, help: chosen && t.flatNo(flatLabel(chosen)), off: !v.house, body: (next: () => void) => <HouseChoice value={v.house} onPick={(house) => { f.set({ house }); next(); }} /> }] : []),
      ...(shared ? [
        { title: t.whichPeople, help: t.whichPeopleHelp, ok, body: <PeopleList f={f} /> },
        ...(v.people.length > 1 ? [{ title: t.whoPays, help: t.whoPaysHelp, ok, body: <Col gap={16}><PayerChoice f={f} /><MessagesIn f={f} /></Col> }] : []),
      ] : [{ title: t.whoTenant, help: chosen && t.flatNo(flatLabel(chosen)), ok, body: <Col gap={16}>{v.tenant && needsLease() && <T c={C.warning}>{t.tenantNoLease(v.tenant.name)}</T>}<Field f={f} k="name" label={t.fullName} placeholder="Rahul Sharma" autoCapitalize="words" rule={required} /><Mobile f={f} />{asksHouse && <Col gap={4}>{PAPERS.map((x) => <PaperRow key={x} type={x} f={f} />)}</Col>}{!v.tenant && <MessagesIn f={f} />}</Col> },
        ...(asksHouse ? [{ title: t.whoFamily, help: t.whoFamilyHelp, ok, body: familyPart }] : [])]),
      ...(lease ? [{
        title: t.howMuchRent, ok, body: (
          <Col gap={16}>
            <Money f={f} k="rent" label={t.monthlyRent} rule={(x) => !(Number(amountOf(x)) > 0) && t.rentRequired} />
            <Field f={f} k="deposit" label={t.depositShort} prefix="₹" inputMode="decimal" selectTextOnFocus rule={(x) => !(Number(amountOf(x)) >= 0) && t.invalidNumber} />
            <DateField f={f} k="start" label={t.moveInDate} />
            <Field f={f} k="meter" label={t.meterShort} help={t.meterShortHelp} inputMode="decimal" rule={(x) => !!x.trim() && amount(true)(x)} />{!!v.meter.trim() && <DateField f={f} k="meterOn" label={t.meterStartDate} last={today()} />}
            {!more ? <Btn kind="text" icon="add" label={t.moreChoices} style={{ alignSelf: 'flex-start' }} onPress={() => setMore(true)} /> : <><DayFields f={f} /><DateField f={f} k="end" label={t.endDateOptional} first={v.start} clear />{!inviteTenant && !v.tenant && !shared && <Field f={f} k="email" label={t.email} inputMode="email" autoCapitalize="none" rule={optionalEmail} />}</>}
          </Col>
        ),
      }] : []),
      { title: t.allRight, body: (
        <Col gap={16}>
          <View>{line(t.flat, chosen ? flatLabel(chosen) : '—')}{shared && payer ? <>{line(t.paysRent, payer.name)}{line(t.mobile, payer.phone)}{v.people.length > 1 && line(t.alsoLiving, v.people.filter((p) => p !== payer).map((p) => p.name).join(', '))}</> : <>{line(t.fullName, v.name.trim())}{line(t.mobile, digits(v.phone))}{asksHouse && !!v.relatives.length && line(t.familyMembers, v.relatives.map((p) => p.name).join(', '))}</>}{lease && <>{line(t.monthlyRent, inr(rent))}{line(t.depositShort, inr(Number(amountOf(v.deposit))))}{line(t.moveInDate, fmtDate(v.start))}{!!v.meter.trim() && line(t.meterStartReading, amountOf(v.meter))}</>}</View>
          {lease && rent > 0 && day > 0 && <View style={{ padding: 12, borderRadius: R.md, backgroundColor: C.primarySoft }}><T w={500}>{t.rentPreview(inr(rent), ordinal(day), inr(rent), fmtDate(firstBillDue(v.start, day, today())))}</T></View>}
          {!inviteTenant && <Invite f={f} />}
        </Col>
      ) },
    ];
    return <Steps title={inviteTenant ? t.inviteTenant : t.addOccupant} steps={steps} close={() => close()} done={{ label: inviteTenant ? t.inviteTenant : t.addOccupant, onPress: async () => close(await save()) }} />;
  }
  return (
    <FormDialog title={inviteTenant ? t.inviteTenant : t.addOccupant} saveLabel={inviteTenant ? t.inviteTenant : undefined} width={640} close={close} f={f} save={save}>
      <T c={C.textMuted}>{inviteTenant ? t.inviteHelp : t.occupantShortHelp}</T>{!flats.length && <T c={C.danger}>{t.noVacantFlats}</T>}
      <FlatField f={f} flats={flats} onChange={(id) => void pickFlat(id)} />{v.tenant && needsLease() && <T c={C.warning}>{t.tenantNoLease(v.tenant.name)}</T>}
      {asksHouse && <Col gap={8}><T w={600}>{t.whoLives}</T><HouseChoice value={v.house} onPick={(house) => f.set({ house })} /></Col>}
      {shared ? <><T w={600}>{t.whichPeople}</T><PeopleList f={f} />{v.people.length > 1 && <Col gap={4}><T w={600}>{t.whoPays}</T><T s={13} c={C.textMuted}>{t.whoPaysHelp}</T><PayerChoice f={f} /></Col>}</> : <><Field f={f} k="name" label={t.fullName} placeholder="Rahul Sharma" autoCapitalize="words" rule={required} />
      <FieldRow><Mobile f={f} />{!inviteTenant && !v.tenant && <Field f={f} k="email" label={t.email} inputMode="email" autoCapitalize="none" rule={optionalEmail} />}</FieldRow>{asksHouse && <><Col gap={4}>{PAPERS.map((x) => <PaperRow key={x} type={x} f={f} />)}</Col><T w={600}>{t.whoFamily}</T>{familyPart}</>}</>}
      {!v.tenant && <MessagesIn f={f} />}
      {(!inviteTenant || needsLease()) && (
        <Col gap={14}>
          <T w={600}>{t.rentAndPayment}</T><FieldRow><DateField f={f} k="start" label={t.leaseStartDate} /><DateField f={f} k="end" label={t.endDateOptional} first={v.start} clear /></FieldRow>
          <FieldRow><Money f={f} k="rent" label={t.monthlyRent} rule={(x) => !(Number(amountOf(x)) > 0) && t.rentRequired} /><Money f={f} k="deposit" label={t.depositAmount} rule={(x) => (!amountOf(x) || !(Number(amountOf(x)) >= 0)) && t.invalidNumber} /></FieldRow><DayFields f={f} />
          <MeterStart f={f} />
          {rent > 0 && day > 0 && <View style={{ padding: 12, borderRadius: R.md, backgroundColor: C.primarySoft }}><T w={500}>{t.rentPreview(inr(rent), ordinal(day), inr(rent), fmtDate(firstBillDue(v.start, day, today())))}</T></View>}
        </Col>
      )}
      {!inviteTenant && <Invite f={f} />}
    </FormDialog>
  );
}
