// Port of admin_web/lib/screens/money_screens.dart: occupants, invoices, payments, expenses.
import React, { useState } from 'react';
import { Pressable, ScrollView, useWindowDimensions, View } from 'react-native';
import { addDays, fmtDate, fmtPeriod, inr, isoDate, isoMonth, num, ordinal, toDate, today } from '../core/format';
import { livePayments, monthTracker, type Rec } from '../core/money';
import { api, db, row, rows } from '../core/session';
import { use } from '../core/store';
import { call } from '../ui/call';
import { Btn, Card, Chip, ChoiceChip, Col, EmptyState, IconBtn, Initials, Line, Row, T } from '../ui/base';
import { monthTone, Table } from '../ui/data';
import { DateField, Field, FormDialog, Select, SelectField, useForm } from '../ui/form';
import { Ic } from '../ui/icons';
import { useLoad } from '../ui/loaded';
import { openDialog } from '../ui/overlay';
import { usePage } from '../ui/routes';
import { addText, SpeakButton } from '../ui/voice';
import { C, usePhone } from '../ui/theme';
import { adhocDialog, cancelInvoiceDialog, generateDialog, paymentLinkDialog, recordPaymentDialog } from './billing_dialogs';
import { InvoiceTable, PaymentTable } from './flat';
import { lastMonths } from './home';
import { KycChip } from './kyc';
import { occupantDialog } from './occupant_dialogs';
import { ProofList } from './proofs';
import { useAddNow, speak, amount, amountOf, ask, counts, Fact, Facts, fetched, Filter, Filters, flatLabel, flatWhere, Frame, invoiceTone, liveProperties, Load, monthWord, one, openPdf, openStored, options, Page, PhoneActions, pickAndUpload, refreshCounts, required, Section, Status, t, useActions, useOwner, write } from './ui';

const FLAT = 'flats(number,property_id,blocks(name),properties(name))';
/** Status chips above a list: one line to swipe on phones instead of three. */
export function StatusChips({ values, selected, onSelect, children }: { values: (string | null)[]; selected?: string | null; onSelect: (v: string | null) => void; children?: React.ReactNode }) {
  const chips = <>{values.map((v) => <ChoiceChip key={v ?? ''} label={v ? t.enumLabel(v) : t.all} on={selected === v} onPress={() => onSelect(v)} />)}{children}</>;
  return usePhone() ? <ScrollView horizontal showsHorizontalScrollIndicator={false} style={{ flexGrow: 0 }} contentContainerStyle={{ gap: 8 }}>{chips}</ScrollView> : <Row wrap gap={8}>{chips}</Row>;
}

/** P1-OCC-01/07/08: search and status filter; a row opens the tenant's own page. */
export function OccupantsScreen() {
  const { nav } = useOwner(), [status, setStatus] = useState<string | null>('ACTIVE'), [review, setReview] = useState(false), f = useForm({ find: '' });
  const q = useLoad(() => {
    const now = new Date();
    let x = db.from('occupants').select(`*,${FLAT},leases(end_date,status,monthly_rent,due_day,deposits(status,amount,received)),invoices(id,kind,period,total,amount_paid,status,due_date,grace_days)`).is('deleted_at', null)
      .gte('invoices.due_date', isoDate(new Date(now.getFullYear(), now.getMonth() - 1, 1))); // only bills that can belong to this month
    if (review) x = x.eq('status', 'ACTIVE').eq('kyc_status', 'SUBMITTED'); else if (status) x = x.eq('status', status); // ADR-036: only active tenants whose KYC waits
    return rows(x.order('name'));
  }, `occupants:${status}:${review}`, { keep: true });
  return (
    <Frame title={t.navOccupants} actions={<Btn icon="person_add_alt" label={t.addOccupant} onPress={() => void occupantDialog({}).then((ok) => (ok ? q.reload() : undefined))} />}>
      <Page>
        <Filters>
          <Filter w={420}><Field f={f} k="find" placeholder={t.searchOccupantsHint} /></Filter>
          <StatusChips values={['ACTIVE', 'MOVED_OUT', null]} selected={review ? undefined : status} onSelect={(v) => { setStatus(v); setReview(false); }}><ChoiceChip testID="kycReviewFilter" icon="verified_user_outlined" label={t.kycToReviewFilter} on={review} onPress={() => setReview(!review)} /></StatusChips>
        </Filters>
        <Load of={q}>
          {(all) => {
            const find = f.v.find.trim().toLowerCase(), list = find ? all.filter((o) => [o.name, o.phone, o.email, flatWhere(o.flats)].some((x) => (x ?? '').toLowerCase().includes(find))) : all;
            if (!list.length) return <EmptyState icon="people_outline" message={t.noOccupants} />;
            return <Card pad={0} style={{ paddingVertical: 6 }}>{list.map((o, i) => <View key={o.id}>{i > 0 && <Line />}<OccupantRow o={o} onPress={() => nav.push('/occupants/' + o.id)} /></View>)}</Card>;
          }}
        </Load>
      </Page>
    </Frame>
  );
}
/** Avatar · name + mobile · flat · rent and payment day · chips · call. */
export function OccupantRow({ o, onPress }: { o: Rec; onPress: () => void }) {
  const phone = usePhone(), narrow = useWindowDimensions().width < 900, now = new Date(), lease = (o.leases as Rec[] | undefined)?.find((l) => l.status === 'ACTIVE'), deposit = one(lease?.deposits), flat = flatWhere(o.flats);
  const month = lease && monthTracker(now.getFullYear(), o.invoices ?? [], [], now)[now.getMonth()].state, pay = lease && `${t.paymentDayShort} ${ordinal(lease.due_day)}`;
  const chips = (
    <Row wrap gap={4}>
      {o.status === 'MOVED_OUT' ? <Chip label={t.enumLabel('MOVED_OUT')} t="neutral" /> : month && <Chip label={monthWord(month)} t={monthTone(month)} />}
      {deposit && num(deposit.amount) > 0 && num(deposit.received) < num(deposit.amount) && <Chip label={t.depositDueChip} t="warning" />}{o.kind !== 'FAMILY' && <KycChip o={o} />}
    </Row>
  );
  return (
    <Row top={phone} style={{ paddingHorizontal: phone ? 14 : 16, paddingRight: phone ? 2 : 8 }}>
      <Pressable role="button" onPress={onPress} style={({ pressed }) => ({ flex: 1, flexDirection: 'row', alignItems: phone ? 'flex-start' : 'center', gap: 12, paddingVertical: 11, opacity: pressed ? 0.7 : 1 })}>
        <Initials name={o.name} size={36} />
        <View style={{ flex: 4, minWidth: 0 }}>
          <T w={600} max={1}>{o.name}</T>
          {phone ? <><T s={12} c={C.textMuted}>{flat}</T>{lease && <T s={13}>{`${inr(lease.monthly_rent)} · ${pay}`}</T>}<View style={{ marginTop: 6 }}>{chips}</View></> : <T s={12} c={C.textMuted} max={1}>{narrow ? `${o.phone ?? '—'} · ${flat}` : (o.phone ?? '—')}</T>}
        </View>
        {!narrow && <View style={{ flex: 3, minWidth: 0 }}><T s={13} max={2}>{flat}</T></View>}
        {!phone && <View style={{ flex: 3, minWidth: 0 }}><T w={500}>{lease ? inr(lease.monthly_rent) : '—'}</T>{pay && <T s={12} c={C.textMuted}>{pay}</T>}</View>}
        {!phone && <View style={{ flex: 4, minWidth: 0 }}>{chips}</View>}
      </Pressable>
      <View style={{ width: 48, paddingTop: phone ? 4 : 0 }}>{!!o.phone && <IconBtn testID={'call' + o.id} n="call_outlined" color={C.success} label={t.callTip} onPress={() => call(o.phone, o.name, t)} />}</View>
      {!phone && <Ic n="chevron_right" size={20} color={C.textMuted} />}
    </Row>
  );
}

/** P1-BILL: status filter, Generate now, ad hoc. */
export function InvoicesScreen() {
  const [status, setStatus] = useState<string | null>(null);
  // ponytail: newest 300; add paging when an org passes that per filter
  const q = useLoad(() => { const x = db.from('invoices').select(`*,${FLAT}`); return rows((status ? x.eq('status', status) : x).order('issue_date', { ascending: false }).order('invoice_no', { ascending: false }).limit(300)); }, 'invoices:' + status, { keep: true });
  const generate = async () => { const list = await fetched(liveProperties); if (list && (await generateDialog(list))) await q.reload(); };
  return (
    <Frame title={t.navInvoices} actions={<><Btn kind="outlined" icon="receipt_outlined" label={t.adhocInvoice} onPress={() => void adhocDialog().then((ok) => (ok ? q.reload() : undefined))} /><Btn icon="auto_awesome_outlined" label={t.generateInvoices} onPress={() => void generate()} /></>}>
      <Page><StatusChips values={[null, 'UNPAID', 'PARTIAL', 'OVERDUE', 'PAID', 'CANCELLED']} selected={status} onSelect={setStatus} /><Load of={q}>{(list) => <InvoiceTable list={list} flats />}</Load></Page>
    </Frame>
  );
}
/** Totals, lines, payments; record payment · link · PDF · cancel. */
export function InvoiceScreen() {
  const { id } = usePage(), q = useLoad(async () => {
    const [i, items, payments] = await Promise.all([row(db.from('invoices').select(`*,${FLAT},occupants(name,phone)`).eq('id', id).single()), rows(db.from('invoice_items').select().eq('invoice_id', id).order('charge_type')), rows(db.from('payments').select().eq('invoice_id', id).order('paid_at'))]);
    return { i: i!, items, payments };
  }, 'invoice:' + id, { keep: true });
  return <Load of={q} title={t.navInvoices}>{(d, reload) => <InvoicePage {...d} reload={reload} />}</Load>;
}
function InvoicePage({ i, items, payments, reload }: { i: Rec; items: Rec[]; payments: Rec[]; reload: () => Promise<void> }) {
  // money of an advance goes back to it when the bill is cancelled
  const live = livePayments(payments), fromAdvance = i.status !== 'CANCELLED' && live.length > 0 && live.every((p) => p.mode === 'ADVANCE');
  const { nav } = useOwner(), open = ['UNPAID', 'PARTIAL', 'OVERDUE'].includes(i.status), after = async (p: Promise<boolean>) => { if (await p) await reload(); };
  const actions = (
    <>
      {open && <><Btn icon="payments_outlined" label={t.recordPayment} onPress={() => void after(recordPaymentDialog(i))} /><Btn kind="outlined" icon="link" label={t.sendPaymentLink} onPress={() => void paymentLinkDialog(i)} /></>}
      <Btn kind="outlined" icon="picture_as_pdf_outlined" label={t.downloadPdf} onPress={() => openPdf(`/invoices/${i.id}/pdf`, i.invoice_no)} />
      {(i.status === 'UNPAID' || (i.status === 'OVERDUE' && num(i.amount_paid) === 0) || fromAdvance) && <IconBtn n="block" color={C.danger} label={t.cancelInvoice} onPress={() => void after(cancelInvoiceDialog(i))} />}
    </>
  );
  return (
    <Frame title={i.invoice_no} actions={useActions(actions)}>
      <Page>
        <Card gap={16}>
          <Row gap={8}><View style={{ flex: 1 }}><T c={C.link} w={500} onPress={() => nav.push('/flats/' + i.flat_id)} style={{ paddingVertical: 6 }}>{[i.flats?.properties?.name, flatLabel(i.flats), i.occupants?.name].filter(Boolean).join(' · ')}</T></View><Status s={i.status} tone={invoiceTone} /></Row>
          <Facts>
            <Fact label={t.period} value={i.period ? fmtPeriod(i.period) : t.enumLabel(i.kind)} /><Fact label={t.issueDate} value={fmtDate(i.issue_date)} /><Fact label={t.dueDate} value={fmtDate(i.due_date)} /><Fact label={t.total} value={inr(i.total, true)} /><Fact label={t.paid} value={inr(i.amount_paid, true)} />
            <Fact label={t.balance} value={inr(num(i.total) - num(i.amount_paid), true)} c={i.status === 'OVERDUE' ? C.danger : undefined} />
          </Facts>
          {i.cancel_reason && <T>{`${t.reason}: ${i.cancel_reason}`}</T>}
        </Card>
        <PhoneActions>{actions}</PhoneActions>
        <Section title={t.lines} /><Table phoneTrailing={3} flex={[4, 1, 2, 2]} columns={[t.description, t.qty, t.rate, t.amount]} numeric={[1, 2, 3]} rows={items.map((x) => [x.description, String(num(x.qty)), inr(x.rate, true), inr(x.amount, true)])} />
        <Section title={t.navPayments} /><PaymentTable list={payments} reload={reload} />
      </Page>
    </Frame>
  );
}

/** P1-PAY-06: all payments, or (ADR-037) the tenants' UPI screenshots waiting for approval. */
export function PaymentsScreen() {
  const [waiting, setWaiting] = useState(usePage().query.approve === '1'), c = use(counts), q = useLoad(() => rows(db.from('payments').select(`*,${FLAT}`).neq('mode', 'ADVANCE').order('paid_at', { ascending: false }).limit(300)), 'payments', { keep: true });
  return (
    <Frame title={t.navPayments}>
      <Page>
        <Row wrap gap={8}><ChoiceChip label={t.allPayments} on={!waiting} onPress={() => setWaiting(false)} /><ChoiceChip testID="toApprove" label={t.toApprove(c.proofs)} on={waiting} onPress={() => setWaiting(true)} /></Row>
        {waiting ? <ProofList onDone={q.reload} /> : <Load of={q}>{(list, reload) => <PaymentTable list={list} reload={reload} flats />}</Load>}
      </Page>
    </Frame>
  );
}

const CATEGORIES = ['REPAIR', 'ELECTRICITY', 'WATER', 'SALARY', 'TAX', 'CLEANING', 'SECURITY', 'OTHER'];
/** P1-EXP-01..03: one month's expenses with bills, category filter and total. */
export function ExpensesScreen() {
  const [month, setMonth] = useState(isoMonth(new Date())), [category, setCategory] = useState<string | null>(null);
  const q = useLoad(async () => {
    const from = month + '-01', d = toDate(from);
    let x = db.from('expenses').select('*,properties(name)').is('deleted_at', null).gte('expense_date', from).lt('expense_date', isoDate(new Date(d.getFullYear(), d.getMonth() + 1, 1)));
    if (category) x = x.eq('category', category);
    const [list, properties] = await Promise.all([rows(x.order('expense_date', { ascending: false })), liveProperties()]);
    return { list, properties };
  }, `expenses:${category}:${month}`, { keep: true });
  const edit = async (properties: Rec[], e?: Rec) => { if (await openDialog((close) => <ExpenseDialog e={e} properties={properties} close={close} />)) { refreshCounts(); await q.reload(); } };
  useAddNow(!!q.data?.properties.length, () => edit(q.data!.properties));
  const remove = async (e: Rec) => { if ((await ask(t.removeExpenseConfirm, t.remove)) && (await write(() => api.delete('/expenses/' + e.id)))) await q.reload(); };
  return (
    <Frame title={t.navExpenses}>
      <Page>
        <Filters>
          <Filter w={180} half><Select label={t.month} value={month} onChange={setMonth} options={lastMonths(24).map((m) => ({ value: m, label: fmtPeriod(m) }))} /></Filter><Filter w={200} half><Select label={t.category} value={category} onChange={setCategory} options={[{ value: null, label: t.all }, ...options(CATEGORIES)]} /></Filter>
        </Filters>
        <Load of={q}>
          {({ list, properties }) => (
            <Col gap={16}>
              <Row wrap gap={16}><Fact label={t.total} value={inr(list.reduce((a, e) => a + num(e.amount), 0), true)} /><Btn icon="add" label={t.addExpense} disabled={!properties.length} onPress={() => void edit(properties)} /></Row>
              {!list.length ? <EmptyState icon="account_balance_wallet_outlined" message={t.noExpenses} /> : (
                <Table phoneTitle={2} phoneTrailing={4} flex={[3, 4, 3, 4, 3, 4]} columns={[t.date, t.property, t.category, t.vendorOptional, t.amount, '']} numeric={[4]} rows={list.map((e) => [fmtDate(e.expense_date), e.properties?.name ?? '—', t.enumLabel(e.category), e.vendor_name ?? '—', inr(e.amount, true), (
                  <Row>{e.bill_key && <IconBtn n="attach_file" label={t.bill} onPress={() => openStored(e.bill_key)} />}<IconBtn n="edit_outlined" label={t.edit} onPress={() => void edit(properties, e)} /><IconBtn n="delete_outline" label={t.remove} onPress={() => void remove(e)} /></Row>
                )])} />
              )}
            </Col>
          )}
        </Load>
      </Page>
    </Frame>
  );
}
function ExpenseDialog({ e, properties, close }: { e?: Rec; properties: Rec[]; close: (v?: any) => void }) {
  const f = useForm({ property: e?.property_id ?? (properties.length === 1 ? properties[0].id : null), category: e?.category ?? null, amount: String(e?.amount ?? ''), date: e?.expense_date ?? today(), vendor: e?.vendor_name ?? '', note: e?.note ?? '', bill: e?.bill_key ?? null, billName: t.billAttached });
  const save = () => { const v = f.v, body = { propertyId: v.property, category: v.category, amount: amountOf(v.amount), expenseDate: v.date, vendorName: v.vendor, note: v.note, billKey: v.bill }; return e ? api.put('/expenses/' + e.id, body) : api.post('/expenses', body); };
  return (
    <FormDialog title={e ? t.editExpense : t.addExpense} close={close} f={f} save={save}>
      <SelectField f={f} k="property" label={t.property} options={properties.map((p) => ({ value: p.id, label: p.name }))} rule={required} /><SelectField f={f} k="category" label={t.category} options={options(CATEGORIES)} rule={required} />
      <Field f={f} k="amount" label={t.amount} prefix="₹" inputMode="decimal" rule={amount()} /><DateField f={f} k="date" label={t.date} first={addDays(today(), -3660)} last={today()} /><Field f={f} k="vendor" label={t.vendorOptional} /><Field f={f} k="note" label={t.noteOptional} /><SpeakButton words={t.voice} toText={speak} onText={(s) => f.set({ note: addText(f.v.note, s) })} />
      <Btn kind="outlined" icon="upload_file" label={f.v.bill ? f.v.billName : t.attachBill} style={{ alignSelf: 'flex-start' }} onPress={async () => { const x = await pickAndUpload('expenses'); if (x) f.set({ bill: x.key, billName: x.name }); }} />
    </FormDialog>
  );
}
