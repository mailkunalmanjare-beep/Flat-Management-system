// Port of admin_web/lib/screens/flat_screen.dart (P1-PROP-08): Overview · Lease · Charges · Invoices · Payments · Complaints of one flat.
import React, { useState } from 'react';
import { Pressable, View } from 'react-native';
import { fmtDate, fmtPeriod, inr, num, ordinal, toDate } from '../core/format';
import { billMonth, monthTracker, type Rec } from '../core/money';
import { api, db, row, rows } from '../core/session';
import { Art } from '../ui/art';
import { Btn, Card, Chip, EmptyState, H2, IconBtn, IconTile, Initials, Row, T, Tile } from '../ui/base';
import { MonthTracker, monthTone, PillTabs, Table } from '../ui/data';
import { Field, FormDialog, Select, Toggle, useForm } from '../ui/form';
import { useLoad } from '../ui/loaded';
import { openDialog } from '../ui/overlay';
import { usePage } from '../ui/routes';
import { C, R, usePhone } from '../ui/theme';
import { addChargeDialog, chargeDialog, recordPaymentDialog, reverseDialog } from './billing_dialogs';
import { FlatChip, typeLabel, type Flat } from './building';
import { familyMemberDialog, houseLabel } from './household';
import { KycChip, showKyc } from './kyc';
import { deductionsDialog, depositPaymentDialog, documentDialog, leaseDialog, moveOutDialog, occupantDialog } from './occupant_dialogs';
import { PropertyPhoto } from './property_photo';
import { advanceDialog } from './advance';
import { ProofList } from './proofs';
import { reminded } from './todo';
import { FlatDialog } from './properties';
import { use } from '../core/store';
import { ask, BigContact, complaintTone, counts, depositLabel, Fact, Facts, flatLabel, Frame, Go, invoiceTone, Load, monthWord, one, openPdf, openStored, Page, Section, Status, t, trackerLabels, useActions, useOwner, write } from './ui';

async function load(id: string) {
  const f = (await row(db.from('flats').select('id,property_id,block_id,number,floor,type,area_sqft,status,reminders_enabled,reminder_offsets,properties(name),blocks(name)').eq('id', id).single()))!;
  const [blocks, people, leases, charges, invoices, payments, complaints, documents, balance, advances, room] = await Promise.all([
    rows(db.from('blocks').select('id,name').eq('property_id', f.property_id).order('name')), rows(db.from('occupants').select().eq('flat_id', id).is('deleted_at', null).order('created_at')),
    rows(db.from('leases').select('*,occupants(name),deposits(*)').eq('flat_id', id).is('deleted_at', null).order('start_date', { ascending: false })), rows(db.from('flat_charges').select().eq('flat_id', id).is('deleted_at', null).order('active_from')),
    rows(db.from('invoices').select().eq('flat_id', id).order('issue_date', { ascending: false }).limit(100)), rows(db.from('payments').select().eq('flat_id', id).order('paid_at', { ascending: false }).limit(100)),
    rows(db.from('complaints').select().eq('flat_id', id).is('deleted_at', null).order('created_at', { ascending: false })), rows(db.from('occupant_documents').select('*,occupants!inner(flat_id,name)').eq('occupants.flat_id', id).order('created_at')),
    rows(db.from('v_flat_balance').select().eq('flat_id', id)), rows(db.from('v_advance').select('flat_id,left_amount').eq('flat_id', id)),
    rows(db.from('room_photos').select('id,stage,lease_id,leases!inner(flat_id)').eq('leases.flat_id', id)),
  ]);
  const living = people.filter((o) => o.status === 'ACTIVE'), tenants = living.filter((o) => o.kind === 'TENANT'), lease = leases.find((l) => l.status === 'ACTIVE') ?? null;
  const familyPhoto = documents.filter((x) => x.doc_type === 'FAMILY_PHOTO' && !x.deleted_at && living.some((o) => o.id === x.occupant_id)).at(-1) ?? null;
  return { f, familyPhoto, blocks, living, tenants, leases, lease, /** P1-OCC-12: photos of the room for this lease */ room: room.filter((x) => x.lease_id === lease?.id).length, charges, invoices, payments, complaints, documents, balance: balance[0] ?? null, /** P1-PAY-11: advance rent still kept */ advance: advances.reduce((n, a) => n + num(a.left_amount), 0), leaseMissing: !lease && tenants.length > 0 };
}
type Data = Awaited<ReturnType<typeof load>>;
type Tab = { d: Data; reload: () => Promise<void> };

/** P1-OCC-11: who can be added: a family member (not to bachelors), another tenant (not to a family). */
const member = (d: Data, o?: Rec) => familyMemberDialog({ flatId: d.f.id, o, taken: d.living.filter((x) => x.id !== o?.id).map((x) => x.phone) });
const takesFamily = (d: Data) => !!d.lease && d.lease.household !== 'BACHELORS';
const about = (o: Rec) => (o.kind === 'FAMILY' && o.relation ? t.relation(o.relation) : t.enumLabel(o.kind));
export function FlatScreen() {
  const { id } = usePage(), q = useLoad(() => load(id), 'flat:' + id, { keep: true });
  return <Load of={q} title={t.flat}>{(d, reload) => <FlatPage d={d} reload={reload} />}</Load>;
}
function FlatPage({ d, reload }: Tab) {
  // on a phone every part is its own page (?tab=1); without one: who lives here and what is unpaid
  const { nav } = useOwner(), { query, path, first } = usePage(), phone = usePhone(), [picked, setTab] = useState(0), tab = phone ? +(query.tab ?? -1) : picked, { f } = d;
  // the oldest open bill is paid first
  const open = d.invoices.filter((i) => ['UNPAID', 'PARTIAL', 'OVERDUE'].includes(i.status)), after = async (p: Promise<unknown>) => { if (await p) await reload(); };
  const edit = async () => {
    const r = await openDialog((close) => <FlatDialog propertyId={f.property_id} blocks={d.blocks} flat={f as unknown as Flat} close={close} />);
    if (r === 'archived') nav.go('/properties/' + f.property_id); else if (r) await reload();
  };
  const takeAdvance = d.lease ? () => after(advanceDialog(d.lease!, num(d.balance?.due))) : undefined;
  const actions = (
    <>
      {d.leaseMissing && <Btn icon="description_outlined" label={t.addLease} onPress={() => void after(leaseDialog({ flatId: f.id, occupants: d.tenants }))} />}
      {open.length > 0 && <Btn icon="payments_outlined" label={t.recordPayment} onPress={() => void after(recordPaymentDialog(open[open.length - 1]))} />}
      {takeAdvance && <Btn kind="outlined" icon="savings_outlined" label={t.takeAdvance} onPress={() => void takeAdvance()} />}
      <Btn kind="outlined" icon="edit_outlined" label={t.editFlat} onPress={() => void edit()} />
    </>
  );
  const property = <T c={C.link} w={500} onPress={() => nav.push('/properties/' + f.property_id)} style={{ paddingVertical: 4 }}>{[f.properties?.name, f.blocks && `${t.block} ${f.blocks.name}`].filter(Boolean).join(' · ')}</T>;
  const people = <T s={13} c={C.textMuted}>{d.living.map((o) => o.name).join(', ') || t.noOccupant}</T>, chip = <FlatChip status={f.status} leaseMissing={d.leaseMissing} />;
  const balance = <View><T s={13} c={C.textMuted}>{t.balance}</T><T s={18} w={600} c={num(d.balance?.overdue) > 0 ? C.danger : undefined}>{inr(d.balance?.due, true)}</T>{d.advance > 0 && <T s={13} c={C.success}>{`${t.advanceRent}: ${inr(d.advance, true)}`}</T>}</View>;
  return (
    <Frame title={f.number} actions={useActions(actions)}>
      <Page>
        {phone ? (tab < 0 ? <PhoneFlat d={d} after={after} property={property} chip={chip} pay={open.length ? () => after(recordPaymentDialog(open[open.length - 1])) : undefined} takeAdvance={takeAdvance} edit={edit} go={(n) => nav.push(`${path}?tab=${n}`)} />
          : <Btn kind="text" icon="arrow_back" label={t.backToFlat(f.number)} style={{ alignSelf: 'flex-start' }} onPress={() => (first ? nav.go(path) : void nav.back())} />) : <Card><Row gap={18}><IconTile n="door_front_door_outlined" size={44} /><View style={{ flex: 1 }}>{property}{people}</View>{balance}{chip}</Row></Card>}
        {!phone && <PillTabs labels={[t.tabOverview, t.tabLease, t.tabCharges, t.navInvoices, t.navPayments, t.navComplaints]} selected={tab} onSelect={setTab} />}
        {tab === 0 && <Overview d={d} reload={reload} />}
        {tab === 1 && <Lease d={d} reload={reload} />}
        {tab === 2 && <Charges d={d} reload={reload} />}
        {tab === 3 && <InvoiceTable list={d.invoices} />}
        {tab === 4 && <><ProofList flatId={f.id} hideEmpty onDone={reload} /><PaymentTable list={d.payments.filter((p) => p.mode !== 'ADVANCE')} reload={reload} /></>}
        {tab === 5 && <Complaints list={d.complaints} />}
      </Page>
    </Frame>
  );
}
/** The first page of a flat on a phone. */
function PhoneFlat({ d, after, property, chip, pay, takeAdvance, edit, go }: { d: Data; after: (p: Promise<unknown>) => Promise<void>; property: React.ReactNode; chip: React.ReactNode; pay?: () => unknown; takeAdvance?: () => unknown; edit: () => unknown; go: (tab: number) => void }) {
  const { f } = d, house = houseLabel(d.lease, d.tenants.length), who = d.living.find((o) => o.id === d.lease?.occupant_id) ?? d.tenants[0] ?? d.living[0], due = num(d.balance?.due), late = num(d.balance?.overdue) > 0, add = () => after(occupantDialog({ flatId: f.id, easy: true })), line = <View style={{ height: 1, backgroundColor: C.divider }} />;
  const rows: [string, string, string][] = [['description_outlined', t.tabLease, t.leaseRowHelp], ['receipt_long_outlined', t.navBills, t.billsRowHelp], ['payments_outlined', t.navPayments, t.paymentsRowHelp], ['bolt', t.tabCharges, t.chargesRowHelp], ['build_outlined', t.navComplaints, t.complaintsRowHelp], ['door_front_door_outlined', t.flatDetails, t.flatDetailsHelp]];
  const tabs = [1, 3, 4, 2, 5, 0];
  return (
    <>
      <Card gap={14}>
        <Row gap={8} between wrap>{property}{who && f.status !== 'OCCUPIED' ? chip : house && <Chip label={house} t="primary" />}</Row>
        {who ? (
          <>
            <FamilyPhoto d={d} height={200} />
            <Row gap={12}><Initials name={who.name} size={46} /><View style={{ flex: 1 }}><T s={17} w={600}>{who.name}</T>{d.living.some((o) => o !== who && o.kind !== 'FAMILY') && <T s={13} c={C.textMuted}>{d.living.filter((o) => o !== who && o.kind !== 'FAMILY').map((o) => o.name).join(', ')}</T>}</View></Row>
            {who.phone ? <BigContact phone={who.phone} name={who.name} onContact={late ? () => reminded.add(f.id) : undefined} message={late ? (x) => x.overdueMessage(who.name, inr(due), f.number) : (x) => x.helloMessage(who.name)} /> : <T s={13} c={C.textMuted}>{t.noMobile}</T>}
          </>
        ) : f.status === 'VACANT' ? (
          <View style={{ alignItems: 'center', gap: 12, paddingVertical: 8 }}><Art pic="home" size={140} /><T s={18} w={600}>{t.flatIsEmpty}</T><Btn icon="person_add_alt" label={t.addTenant} style={{ alignSelf: 'stretch' }} onPress={add} /></View>
        ) : chip}
      </Card>
      {d.leaseMissing && <Card gap={12} color={C.warningSoft}><T c={C.warning}>{t.tenantNoLease(who!.name)}</T><Btn icon="add" label={t.addRent} onPress={add} /></Card>}
      {(due > 0 || d.lease) && (
        <Card gap={12}>
          {due > 0 ? <View><T c={C.textSecondary}>{t.toPay}</T><T s={28} w={600} lh={1.3} c={late ? C.danger : C.warning}>{inr(due)}</T></View> : <Row gap={10}><IconTile n="check" t="success" /><T w={600} c={C.success}>{t.allPaid}</T></Row>}
          {pay && <Btn icon="payments_outlined" label={t.recordPayment} onPress={pay} />}
          {d.advance > 0 && <Row gap={10} testID="advance"><IconTile n="savings_outlined" t="success" /><View style={{ flex: 1 }}><T s={13} c={C.textMuted}>{t.advanceRent}</T><T s={18} w={600}>{inr(d.advance)}</T><T s={13} c={C.textMuted}>{t.advancePays}</T></View></Row>}
          {takeAdvance && <Btn kind="outlined" icon="savings_outlined" label={t.takeAdvance} testID="takeAdvance" onPress={takeAdvance} />}
        </Card>
      )}
      {d.lease && (d.room ? null : <RoomCard d={d} />)}
      {takesFamily(d) && (
        <Card pad={0}>
          <View style={{ padding: 14, paddingBottom: 6 }}><T w={600}>{t.familyMembers}</T></View>
          {d.living.filter((o) => o.kind === 'FAMILY').map((o) => <View key={o.id}><Tile pad={14} lead={<Initials name={o.name} size={40} />} title={o.name} sub={[about(o), o.phone].filter(Boolean).join(' · ')} onPress={() => after(member(d, o))} />{line}</View>)}
          <View style={{ padding: 14, paddingTop: 8 }}><Btn kind="outlined" icon="person_add_alt" testID="addMember" label={t.addMember} onPress={() => after(member(d))} /></View>
        </Card>
      )}
      <Card pad={0}>{rows.map(([icon, label, sub], i) => <View key={label}>{i > 0 && line}<Go icon={icon} label={label} sub={sub} onPress={() => go(tabs[i])} /></View>)}{d.lease && <>{line}<RoomRow d={d} /></>}{line}<Go icon="edit_outlined" label={t.editFlat} onPress={edit} /></Card>
    </>
  );
}
/** P1-OCC-10: tap to see all of it. */
const FamilyPhoto = ({ d, height }: { d: Data; height: number }) => d.familyPhoto && <Pressable role="button" aria-label={t.enumLabel('FAMILY_PHOTO')} onPress={() => void write(() => openStored(d.familyPhoto!.file_key))}><PropertyPhoto photo={d.familyPhoto.file_key} name={d.familyPhoto.occupants?.name ?? ''} icon="family_restroom" testID="familyPhoto" height={height} style={{ borderRadius: R.md }} /></Pressable>;
/** P1-OCC-12: asked once per tenant, until the first photo is there. */
function RoomCard({ d }: { d: Data }) {
  const { nav } = useOwner();
  return <Card testID="roomCard" gap={12}><Row gap={12}><Art pic="roomphotos" size={92} /><View style={{ flex: 1 }}><T s={16} w={600}>{t.roomAsk}</T><T s={13} c={C.textMuted}>{t.roomAskHelp}</T></View></Row><Btn testID="roomStart" icon="photo_camera" label={t.roomStart} onPress={() => nav.push('/room-photos/' + d.lease!.id)} /></Card>;
}
function RoomRow({ d }: { d: Data }) { const { nav } = useOwner(); return <Go icon="photo_camera" label={t.roomPhotos} sub={d.room ? t.roomCount(d.room) : t.roomNone} onPress={() => nav.push('/room-photos/' + d.lease!.id)} />; }
const dayLabel = (o: number) => (o === 0 ? t.onDueDay : o < 0 ? t.daysBefore(-o) : t.daysAfter(o));
function Overview({ d, reload }: Tab) {
  const { f, lease } = d, now = new Date(), [picked, setYear] = useState(now.getFullYear());
  // the current tenant's bills only (earlier tenants of this flat have their own record)
  const mine = lease ? d.invoices.filter((i) => i.occupant_id === lease.occupant_id) : d.invoices, years = [...new Set([now.getFullYear(), ...mine.map((i) => +billMonth(i).slice(0, 4))])].sort((a, b) => b - a), year = years.includes(picked) ? picked : now.getFullYear();
  const state = monthTracker(now.getFullYear(), mine, d.payments, now)[now.getMonth()].state, put = async (body: Rec) => { if (await write(() => api.put(`/flats/${f.id}/reminders`, body))) await reload(); };
  return (
    <>
      <Card><Facts>
        <View style={{ minWidth: 130, flexGrow: 1, flexBasis: 130, maxWidth: 240, gap: 4 }}><T s={13} c={C.textMuted}>{t.thisMonth}</T><Chip label={monthWord(state)} t={monthTone(state)} /></View>
        <Fact label={t.depositStatus} value={depositLabel(one(lease?.deposits))} /><Fact label={t.flatType} value={typeLabel(f.type)} /><Fact label={t.floor} value={f.floor?.toString() ?? '—'} /><Fact label={t.area} value={f.area_sqft == null ? '—' : num(f.area_sqft).toFixed(0)} />
        <Fact label={t.monthlyRent} value={lease ? t.rentDueOn(inr(lease.monthly_rent), ordinal(lease.due_day)) : '—'} /><Fact label={t.leaseEnds} value={fmtDate(lease?.end_date)} /><Fact label={t.nextDue} value={fmtDate(d.balance?.next_due_date)} />
      </Facts></Card>
      <Card gap={12}>
        <Row gap={12}><View style={{ flex: 1 }}><H2>{t.trkTitle}</H2></View><View style={{ width: 110 }}><Select value={year} onChange={setYear} hint={t.trkMonth} options={years.map((y) => ({ value: y, label: String(y) }))} /></View></Row>
        <MonthTracker rows={monthTracker(year, mine, d.payments, now)} labels={trackerLabels()} onReceipt={(p) => openPdf(`/payments/${p.id}/receipt`, p.receipt_no)} />
      </Card>
      <Card gap={6}>
        <Toggle on={f.reminders_enabled} label={t.remindersForFlat} sub={t.remindersForFlatHelp} onChange={(v) => void put({ enabled: v, offsets: f.reminder_offsets })} />
        {/* P1-NOT-04: this flat's own reminder days (empty = the ones in Settings → Billing rules) */}
        {f.reminders_enabled && <Tile title={t.reminderDays} sub={f.reminder_offsets?.length ? f.reminder_offsets.map(dayLabel).join(' · ') : t.sameAsSettings} trail={<Btn kind="outlined" small label={t.change} onPress={async () => { if (await openDialog((close) => <ReminderDays id={f.id} now={f.reminder_offsets} close={close} />)) await reload(); }} />} />}
      </Card>
    </>
  );
}
/** "-3, 0, 3" → numbers; null when one is no whole number from -30 to 30 or there are more than 8. */
export function parseOffsets(v: string): number[] | null {
  const p = v.split(',').map((x) => x.trim());
  return p.length <= 8 && p.every((x) => /^[+-]?\d{1,2}$/.test(x) && Math.abs(+x) <= 30) ? p.map(Number) : null;
}
function ReminderDays({ id, now, close }: { id: string; now: number[] | null; close: (v?: unknown) => void }) {
  const f = useForm({ days: (now ?? []).join(', ') });
  return (
    <FormDialog title={t.reminderDays} close={close} f={f} save={() => api.put(`/flats/${id}/reminders`, { enabled: true, offsets: f.v.days.trim() ? parseOffsets(f.v.days) : null })}>
      <T c={C.textMuted}>{t.reminderDaysHelp}</T><Field f={f} k="days" label={t.reminderOffsets} placeholder="-3, 0, 3, 7" rule={(v) => !!v.trim() && !parseOffsets(v) && t.offsetsRule} />
    </FormDialog>
  );
}

function Lease({ d, reload }: Tab) {
  const { nav } = useOwner(), { f, lease } = d, house = houseLabel(lease, d.tenants.length), phone = usePhone(), deposit = one(lease?.deposits), after = async (p: Promise<unknown>) => { if (await p) await reload(); };
  return (
    <>
      <Section title={t.occupants}>{takesFamily(d) && <Btn kind="outlined" icon="person_add_alt" testID="addMember" label={t.addMember} onPress={() => void after(member(d))} />}{lease?.household !== 'FAMILY' && <Btn kind="outlined" icon="person_add_alt" label={t.addOccupant} onPress={() => void after(occupantDialog({ flatId: f.id }))} />}</Section>
      {house && <Row><Chip label={house} t="primary" /></Row>}{!phone && <FamilyPhoto d={d} height={260} />}
      {!d.living.length && <Card><T>{t.noOccupant}</T></Card>}
      {d.living.map((o) => {
        const person = <Row gap={12} style={{ flexGrow: 1, flexShrink: 1 }}><Initials name={o.name} size={40} /><View style={{ flex: 1 }}><Row wrap gap={8}><T w={600}>{o.name}</T>{d.tenants.length > 1 && o.id === lease?.occupant_id && <Chip label={t.paysRent} t="success" />}</Row><T s={13} c={C.textMuted}>{[about(o), o.phone, o.email].filter(Boolean).join(' · ')}</T></View></Row>;
        const tools = <Row wrap>{o.kind !== 'FAMILY' && <View style={{ marginRight: 4 }}><KycChip o={o} /></View>}<IconBtn n="verified_user_outlined" label={t.viewKyc} onPress={() => void showKyc(o.id).then(reload)} /><IconBtn n="attach_file" label={t.addDocument} onPress={() => void after(documentDialog(o.id))} /><IconBtn n="edit_outlined" label={t.edit} onPress={() => void after(o.kind === 'FAMILY' ? member(d, o) : occupantDialog({ occupant: o }))} /></Row>;
        return <Card key={o.id} pad={14}>{phone ? <View style={{ gap: 8 }}>{person}{tools}</View> : <Row>{person}{tools}</Row>}</Card>;
      })}
      <Section title={t.tabLease}>
        {!lease ? <Btn icon="description_outlined" label={t.newLease} onPress={() => void after(leaseDialog({ flatId: f.id, occupants: d.living.filter((o) => o.kind !== 'FAMILY') }))} /> : (
          <><Btn kind="outlined" icon="edit_outlined" label={t.edit} onPress={() => void after(leaseDialog({ flatId: f.id, lease }))} /><Btn danger icon="logout" label={t.moveOut} onPress={() => void after(moveOutDialog(lease, () => nav.push('/room-photos/' + lease.id)))} /></>
        )}
      </Section>
      {!lease ? <Card><T>{d.leaseMissing ? t.tenantNoLease(d.tenants[0].name) : t.noLease}</T></Card> : (
        <Card><Facts>
          <Fact label={t.occupant} value={lease.occupants?.name ?? '—'} /><Fact label={t.startDate} value={fmtDate(lease.start_date)} /><Fact label={t.endDate} value={fmtDate(lease.end_date)} /><Fact label={t.monthlyRent} value={inr(lease.monthly_rent, true)} />
          <Fact label={t.paymentDay} value={ordinal(lease.due_day)} /><Fact label={t.graceDays} value={String(lease.grace_days)} /><Fact label={t.rentIncrease} value={`${num(lease.rent_increase_pct)}%`} />
        </Facts></Card>
      )}
      {lease && !phone && (d.room ? <Card pad={0}><RoomRow d={d} /></Card> : <RoomCard d={d} />)}
      {lease && deposit && (
        <>
          <Section title={t.deposit}>
            {num(deposit.received) < num(deposit.amount) && <Btn kind="outlined" icon="savings_outlined" label={t.recordDeposit} onPress={() => void after(depositPaymentDialog(lease, num(deposit.amount) - num(deposit.received)))} />}
            <Btn kind="outlined" icon="remove_circle_outline" label={t.deductions} onPress={() => void after(deductionsDialog(deposit))} />
          </Section>
          <Card><Facts>
            <Fact label={t.depositDue} value={inr(deposit.amount, true)} /><Fact label={t.depositReceived} value={inr(deposit.received, true)} /><Fact label={t.depositRefunded} value={inr(deposit.refunded, true)} />
            <Fact label={t.deductions} value={inr((deposit.deductions ?? []).reduce((a: number, x: Rec) => a + num(x.amount), 0), true)} /><Fact label={t.status} value={t.enumLabel(deposit.status)} />
          </Facts></Card>
        </>
      )}
      {d.documents.length > 0 && (
        <>
          <Section title={t.documents} />
          <Table columns={[t.documentType, t.fileName, t.occupant, '']} rows={d.documents.map((x) => [t.enumLabel(x.doc_type), x.file_name ?? '—', x.occupants.name, (
            <Row><IconBtn n="open_in_new" label={t.open} onPress={() => openStored(x.file_key)} /><IconBtn n="delete_outline" label={t.remove} onPress={async () => { if ((await ask(t.removeDocumentConfirm, t.remove)) && (await write(() => api.delete('/documents/' + x.id)))) await reload(); }} /></Row>
          )])} />
        </>
      )}
      <Section title={t.history} />
      <Table phoneTrailing={4} columns={[t.occupant, t.startDate, t.endDate, t.monthlyRent, t.status, '']} numeric={[3]}
        rows={d.leases.map((l) => [l.occupants?.name ?? '—', fmtDate(l.start_date), fmtDate(l.ended_on ?? l.end_date), inr(l.monthly_rent), t.enumLabel(l.status), l.status === 'ENDED' ? <Row><IconBtn n="photo_camera" label={t.roomPhotos} onPress={() => nav.push('/room-photos/' + l.id)} /><Btn kind="text" small label={t.settlement} onPress={() => openPdf(`/leases/${l.id}/settlement`, 'settlement')} /></Row> : null])} />
    </>
  );
}
function Charges({ d, reload }: Tab) {
  return (
    <>
      <View style={{ gap: 10 }}><T c={C.textMuted}>{t.chargesHelp}</T><Btn kind="outlined" icon="add" label={t.addCharge} style={{ alignSelf: 'flex-start' }} onPress={() => void addChargeDialog(d.f.id).then((ok) => (ok ? reload() : undefined))} /></View>
      {!d.charges.length ? <EmptyState icon="request_quote_outlined" message={t.noCharges} /> : (
        <Table phoneTrailing={2} columns={[t.chargeType, t.calculation, t.rate, t.activeFrom, t.activeTo, '']} numeric={[2]} rows={d.charges.map((c) => [t.enumLabel(c.charge_type) + (c.label ? ` (${c.label})` : ''), t.enumLabel(c.calc), inr(c.rate, true), fmtDate(c.active_from), fmtDate(c.active_to), (
          <Row><IconBtn n="edit_outlined" label={t.edit} onPress={() => void chargeDialog(d.f.id, c).then((ok) => (ok ? reload() : undefined))} /><IconBtn n="delete_outline" label={t.remove} onPress={async () => { if ((await ask(t.removeChargeConfirm, t.remove)) && (await write(() => api.delete('/charges/' + c.id)))) await reload(); }} /></Row>
        )])} />
      )}
    </>
  );
}
function Complaints({ list }: { list: Rec[] }) {
  const { nav } = useOwner();
  if (!list.length) return <EmptyState icon="build_outlined" message={t.noComplaints} />;
  return <Table phoneTrailing={3} columns={[t.title, t.category, t.priority, t.status, t.raisedOn]} flex={[3, 2, 1, 2, 2]} onRow={(i) => nav.push('/complaints/' + list[i].id)} rows={list.map((c) => [c.title, t.enumLabel(c.category), t.enumLabel(c.priority), <Status s={c.status} tone={complaintTone} />, fmtDate(c.created_at)])} />;
}
/** Shared by the flat page and the invoices page (`flats` = with the flat's column). */
export function InvoiceTable({ list, flats }: { list: Rec[]; flats?: boolean }) {
  const { nav } = useOwner(), n = flats ? 1 : 0;
  if (!list.length) return <EmptyState icon="receipt_long_outlined" message={t.noInvoices} />;
  return (
    <Table phoneTitle={n} phoneTrailing={5 + n} columns={[t.invoiceNo, ...(flats ? [t.flat] : []), t.period, t.dueDate, t.total, t.balance, t.status]} numeric={[3 + n, 4 + n]} onRow={(i) => nav.push('/invoices/' + list[i].id)}
      rows={list.map((i) => [i.invoice_no, ...(flats ? [flatLabel(i.flats)] : []), i.period ? fmtPeriod(i.period) : t.enumLabel(i.kind), fmtDate(i.due_date), inr(i.total), <T c={i.status === 'OVERDUE' ? C.danger : undefined}>{inr(num(i.total) - num(i.amount_paid))}</T>, <Status s={i.status} tone={invoiceTone} />])} />
  );
}
/** Receipt PDF, and reverse for what was typed in by hand. */
export function PaymentTable({ list, reload, flats }: { list: Rec[]; reload: () => Promise<void>; flats?: boolean }) {
  const takers = use(counts).takers;
  if (!list.length) return <EmptyState icon="payments_outlined" message={t.noPayments} />;
  const reversed = new Set(list.map((p) => p.reverses_payment_id).filter(Boolean)), n = flats ? 1 : 0;
  return (
    <Table phoneTitle={flats ? 2 : 0} phoneTrailing={4 + n} columns={[t.date, t.receiptNo, ...(flats ? [t.flat] : []), t.type, t.mode, t.amount, '']} numeric={[4 + n]}
      rows={list.map((p) => [fmtDate(toDate(p.paid_at)), p.receipt_no ?? '—', ...(flats ? [flatLabel(p.flats)] : []), t.enumLabel(p.type) + (reversed.has(p.id) ? ` · ${t.enumLabel('REVERSED')}` : ''), takers[p.created_by] ? <View><T>{t.enumLabel(p.mode)}</T><T s={12} w={500} c={C.primaryDark}>{t.takenBy(takers[p.created_by])}</T></View> : t.enumLabel(p.mode), (['REVERSAL', 'REFUND'].includes(p.type) ? '− ' : '') + inr(p.amount, true), (
        <Row>
          {p.receipt_no && <IconBtn n="picture_as_pdf_outlined" label={t.receipt} onPress={() => openPdf(`/payments/${p.id}/receipt`, p.receipt_no)} />}
          {p.source === 'MANUAL' && ['INVOICE', 'DEPOSIT', 'ADVANCE'].includes(p.type) && !['DEPOSIT', 'ADVANCE'].includes(p.mode) && !reversed.has(p.id) && <IconBtn n="undo" label={t.reverse} onPress={() => void reverseDialog(p).then((ok) => (ok ? reload() : undefined))} />}
        </Row>
      )])} />
  );
}
