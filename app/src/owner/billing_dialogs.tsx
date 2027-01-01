// Port of admin_web/lib/screens/billing_dialogs.dart: charges, invoices, payments. Each resolves with true when something was saved.
import React, { useRef, useState } from 'react';
import { View } from 'react-native';
import { addDays, fmtPeriod, inr, isoMonth, num, today } from '../core/format';
import type { Rec } from '../core/money';
import { api } from '../core/session';
import { Btn, Col, ErrorBanner, IconBtn, Line, Row, T } from '../ui/base';
import { Choices, Check, DateField, Field, FormDialog, Segmented, SelectField, useForm } from '../ui/form';
import { Dialog, openDialog, toast } from '../ui/overlay';
import { C, R, usePhone } from '../ui/theme';
import { AdvanceNote } from './advance';
import { invoicePaid } from './paid';
import { allFlats, amount, amountOf, FieldRow, fetched, FlatField, newKey, options, refreshCounts, required, t } from './ui';

export const chargeTypes = ['MAINTENANCE', 'WATER', 'ELECTRICITY', 'PARKING', 'OTHER'], payModes = ['CASH', 'UPI', 'CHEQUE', 'BANK'];
type Close = (v?: any) => void;
const ask = async (render: (close: Close) => React.ReactNode) => { const ok = !!(await openDialog<unknown>(render)); if (ok) refreshCounts(); return ok; };
const month = (shift: number) => { const d = new Date(); return isoMonth(new Date(d.getFullYear(), d.getMonth() + shift, 1)); };
const positive = (v: string) => !(Number(amountOf(v)) > 0) && t.invalidNumber;

/** P1-BILL-01 flat charge: FIXED ₹/month, PER_SQFT ₹ × area, PER_UNIT (billed ad hoc). */
export const chargeDialog = (flatId: string, c?: Rec) => ask((close) => <ChargeDialog flatId={flatId} c={c} close={close} />);
function ChargeDialog({ flatId, c, close }: { flatId: string; c?: Rec; close: Close }) {
  const f = useForm({ type: c?.charge_type ?? 'MAINTENANCE', calc: c?.calc ?? 'FIXED', rate: String(c?.rate ?? ''), label: c?.label ?? '', from: c?.active_from ?? month(0) + '-01', to: c?.active_to ?? null }), v = f.v;
  const save = () => { const body = { flatId, chargeType: f.v.type, calc: f.v.calc, rate: amountOf(f.v.rate), label: f.v.label.trim(), activeFrom: f.v.from, activeTo: f.v.to }; return c ? api.put('/charges/' + c.id, body) : api.post('/charges', body); };
  return (
    <FormDialog title={c ? t.editCharge : t.addCharge} close={close} f={f} save={save}>
      <SelectField f={f} k="type" label={t.chargeType} options={options(chargeTypes)} /><SelectField f={f} k="calc" label={t.calculation} options={options(['FIXED', 'PER_SQFT', 'PER_UNIT'])} />
      <Field f={f} k="rate" label={v.calc === 'PER_SQFT' ? t.ratePerSqft : v.calc === 'PER_UNIT' ? t.ratePerUnit : t.ratePerMonth} prefix="₹" inputMode="decimal" rule={amount(true)} /><Field f={f} k="label" label={t.labelOptional} />
      <DateField f={f} k="from" label={t.activeFrom} /><DateField f={f} k="to" label={t.activeToOptional} first={v.from} clear />
    </FormDialog>
  );
}

/** P1-BILL-11 "Generate now" for a month (already billed flats are skipped). */
export async function generateDialog(properties: Rec[]) {
  let r: Rec | undefined;
  const ok = await ask((close) => <GenerateDialog properties={properties} close={close} done={(x) => { r = x; }} />);
  if (ok && r) {
    const { created, alreadyBilled, errors } = r;
    await openDialog((close) => <Dialog small title={t.generateDone(created)} close={() => close()} actions={[{ label: t.close, onPress: () => close() }]}><Col gap={8}><T>{t.alreadyBilled(alreadyBilled)}</T>{(errors as string[]).map((e, i) => <ErrorBanner key={i} message={e} />)}</Col></Dialog>);
  }
  return ok;
}
function GenerateDialog({ properties, close, done }: { properties: Rec[]; close: Close; done: (r: Rec) => void }) {
  const f = useForm({ property: null as string | null, period: month(0) });
  return (
    <FormDialog title={t.generateInvoices} saveLabel={t.generate} close={close} f={f} save={async () => { done(await api.post('/invoices/generate', { propertyId: f.v.property, period: f.v.period })); return true; }}>
      <T>{t.generateHelp}</T><SelectField f={f} k="property" label={t.property} options={[{ value: null, label: t.allProperties }, ...properties.map((p) => ({ value: p.id, label: p.name }))]} />
      <SelectField f={f} k="period" label={t.month} options={[1, 0, -1, -2].map((i) => ({ value: month(i), label: fmtPeriod(month(i)) }))} />
    </FormDialog>
  );
}

/** P1-BILL-05 ad hoc invoice with free lines (repairs, electricity by units…). */
export async function adhocDialog() {
  const flats = await fetched(allFlats);
  return flats ? ask((close) => <AdhocDialog flats={flats} close={close} />) : false;
}
function AdhocDialog({ flats, close }: { flats: Rec[]; close: Close }) {
  const phone = usePhone(), next = useRef(1), [lines, setLines] = useState([0]), [more, setMore] = useState(false); // the quantity only when asked
  const blank = (i: number) => ({ ['type' + i]: 'OTHER', ['desc' + i]: '', ['qty' + i]: '1', ['rate' + i]: '' });
  const f = useForm<Rec>(() => ({ flat: null, due: addDays(today(), 7), ...blank(0) }));
  const save = () => api.post('/invoices', { flatId: f.v.flat, dueDate: f.v.due, items: lines.map((i) => ({ chargeType: f.v['type' + i], description: f.v['desc' + i].trim(), qty: f.v['qty' + i].trim(), rate: amountOf(f.v['rate' + i]) })) });
  return (
    <FormDialog title={t.adhocInvoice} width={680} close={close} f={f} save={save}>
      <FlatField f={f} flats={flats} /><DateField f={f} k="due" label={t.dueDate} />
      {lines.map((i, n) => {
        const type = <SelectField f={f} k={'type' + i} label={t.chargeType} options={options(['RENT', ...chargeTypes])} />, desc = <Field f={f} k={'desc' + i} label={t.description} rule={required} />;
        const qty = more && <Field f={f} k={'qty' + i} label={t.qty} inputMode="decimal" rule={positive} />, rate = <Field f={f} k={'rate' + i} label={more ? t.rate : t.amount} prefix="₹" inputMode="decimal" rule={amount(true)} />;
        const remove = lines.length > 1 && <IconBtn n="close" label={t.remove} onPress={() => setLines(lines.filter((x) => x !== i))} />;
        return phone ? (
          <Col key={i} gap={14}>{n > 0 && <Line />}<Row gap={4}><View style={{ flex: 1 }}>{type}</View>{remove}</Row>{desc}<Row top gap={12}>{qty && <View style={{ flex: 2 }}>{qty}</View>}<View style={{ flex: 3 }}>{rate}</View></Row></Col>
        ) : <Row key={i} top gap={8}><View style={{ width: 150 }}>{type}</View><View style={{ flex: 1 }}>{desc}</View>{qty && <View style={{ width: 76 }}>{qty}</View>}<View style={{ width: 120 }}>{rate}</View>{remove}</Row>;
      })}
      <Row wrap gap={4}><Btn kind="text" icon="add" label={t.addLine} style={{ alignSelf: 'flex-start' }} onPress={() => { const i = next.current++; f.set(blank(i)); setLines([...lines, i]); }} />{!more && <Btn kind="text" icon="tune" label={t.mtrOptions} onPress={() => setMore(true)} />}</Row>
    </FormDialog>
  );
}

/** P1-PAY-01..03, 11 record payment: balance panel, mode, reference, date; more than the balance is kept as advance rent. */
export async function recordPaymentDialog(invoice: Rec) {
  const p = await openDialog<Rec>((close) => <RecordPayment invoice={invoice} close={close} />);
  if (!p) return false;
  refreshCounts();
  void invoicePaid(invoice.id, { id: p.id, receiptNo: p.receiptNo, amount: p.amount, paidOn: p.paidOn, what: invoice.invoice_no, ...(p.type === 'ADVANCE' ? { bills: p.bills ?? [], kept: num(p.kept) } : { left: num(invoice.total) - num(invoice.amount_paid) - num(p.amount) }) }); // not awaited: the page behind reloads meanwhile
  return true;
}
function RecordPayment({ invoice, close }: { invoice: Rec; close: Close }) {
  const balance = num(invoice.total) - num(invoice.amount_paid), [key] = useState(newKey); // one per dialog: a double click records once
  const f = useForm({ amount: balance.toFixed(2), mode: 'UPI', reference: '', paidOn: today(), note: '' }), v = f.v, given = Number(amountOf(v.amount)) || 0, left = Math.min(balance, Math.max(0, balance - given)), extra = invoice.occupant_id && given > balance + 0.001 ? given - balance : 0;
  const save = async () => ({ amount: amountOf(f.v.amount), paidOn: f.v.paidOn, ...(await api.post('/payments', { invoiceId: invoice.id, amount: amountOf(f.v.amount), mode: f.v.mode, reference: f.v.reference, paidOn: f.v.paidOn, note: f.v.note, ...(extra ? { advance: true } : {}) }, key)) });
  return (
    <FormDialog title={t.recordPayment} saveLabel={t.savePayment} close={close} f={f} save={save}>
      <Row gap={8} style={{ padding: 16, backgroundColor: C.primarySoft, borderRadius: R.md }}><View style={{ flex: 1 }}><T>{`${invoice.invoice_no} · ${t.balance}`}</T></View><T w={600} c={C.primary}>{inr(balance, true)}</T></Row>
      <Field f={f} k="amount" label={t.amount} prefix="₹" inputMode="decimal" help={t.newBalance(inr(left, true))} rule={(x) => amount()(x) || (!invoice.occupant_id && Number(amountOf(x)) > balance + 0.001 && t.amountExceedsDue(inr(balance, true)))} />
      {extra > 0 && <AdvanceNote extra={extra} />}
      <Choices label={t.mode} value={f.v.mode} options={options(payModes)} onChange={(mode) => f.set({ mode })} />
      <Field f={f} k="reference" label={v.mode === 'CHEQUE' ? t.chequeNo : t.reference} /><DateField f={f} k="paidOn" label={t.paidOn} last={today()} /><Field f={f} k="note" label={t.noteOptional} />
    </FormDialog>
  );
}

function ReasonDialog({ title, help, action, close, send }: { title: string; help?: string; action: string; close: Close; send: (reason: string) => Promise<unknown> }) {
  const f = useForm({ reason: '' });
  return <FormDialog title={title} saveLabel={action} danger close={close} f={f} save={() => send(f.v.reason.trim())}>{help && <T>{help}</T>}<Field f={f} k="reason" label={t.reason} rule={(v) => v.trim().length < 3 && t.reasonRule} /></FormDialog>;
}
/** P1-BILL-10 cancel with a reason (only when nothing is paid). */
export const cancelInvoiceDialog = (i: Rec) => ask((close) => <ReasonDialog title={t.cancelInvoiceTitle(i.invoice_no)} action={t.cancelInvoice} close={close} send={(reason) => api.post(`/invoices/${i.id}/cancel`, { reason })} />);
/** P1-PAY-08 reverse a wrong offline payment (a REVERSAL row; nothing is deleted). */
export const reverseDialog = (p: Rec) => ask((close) => <ReasonDialog title={t.reverseTitle(inr(p.amount, true))} help={t.reverseHelp} action={t.reverse} close={close} send={(reason) => api.post(`/payments/${p.id}/reverse`, { reason })} />);

/** P1-PAY-04 Razorpay link for the balance; optionally sent by SMS / WhatsApp. Shows the link to copy. */
export async function paymentLinkDialog(invoice: Rec) {
  const link = await openDialog<Rec>((close) => <LinkDialog invoice={invoice} close={close} />);
  if (link) await openDialog((close) => <Dialog small title={t.linkCreated} close={() => close()} actions={[{ label: t.close, onPress: () => close() }]}><T sel>{link.url}</T></Dialog>);
}
function LinkDialog({ invoice, close }: { invoice: Rec; close: Close }) {
  const [by, setBy] = useState(['SMS']);
  return (
    <FormDialog title={t.sendPaymentLink} saveLabel={t.createLink} close={close} save={() => api.post(`/invoices/${invoice.id}/payment-link`, { sendBy: by })}>
      <T>{t.paymentLinkHelp(inr(num(invoice.total) - num(invoice.amount_paid), true))}</T>
      <View>{['SMS', 'WHATSAPP'].map((ch) => <Check key={ch} on={by.includes(ch)} label={t.enumLabel(ch)} onChange={(v) => setBy(v ? [...by, ch] : by.filter((x) => x !== ch))} />)}</View>
    </FormDialog>
  );
}

/** P1-BILL-01/05 "Add charge" of a flat, two kinds. One-time: an ad hoc bill now. Monthly: a flat charge on every bill from the chosen month;
    months whose rent bill is already made get a separate bill at once (server, ADR-040). */
export async function addChargeDialog(flatId: string) {
  const r = await openDialog<Rec>((close) => <AddCharge flatId={flatId} close={close} />);
  if (!r) return false;
  refreshCounts();
  if (r.billedNow?.length) toast(t.chargeBilledNow(r.billedNow.map(fmtPeriod).join(', ')));
  return true;
}
function AddCharge({ flatId, close }: { flatId: string; close: Close }) {
  const f = useForm({ monthly: false, type: 'OTHER', description: '', amount: '', due: addDays(today(), 7), from: month(0) }), { monthly } = f.v;
  const save = async () => {
    const v = f.v, rate = Number(amountOf(v.amount)), label = v.description.trim();
    if (monthly) return api.post('/charges', { flatId, chargeType: v.type, calc: 'FIXED', rate, label: label || null, activeFrom: v.from + '-01' });
    await api.post('/invoices', { flatId, dueDate: v.due, items: [{ chargeType: v.type, description: label, qty: 1, rate }] });
    return {};
  };
  return (
    <FormDialog title={t.addCharge} width={560} close={close} f={f} save={save}>
      <Segmented value={monthly} options={[{ value: false, label: t.oneTimeCharge }, { value: true, label: t.monthlyCharge }]} onChange={(m) => f.set({ monthly: m, ...(m && f.v.type === 'OTHER' ? { type: 'MAINTENANCE' } : {}) })} />
      <SelectField f={f} k="type" label={t.chargeType} options={options(chargeTypes)} /><Field f={f} k="description" label={monthly ? t.labelOptional : t.description} rule={(v) => !monthly && required(v)} />
      <FieldRow>
        <Field f={f} k="amount" label={monthly ? t.amountPerMonth : t.amount} prefix="₹" inputMode="decimal" rule={positive} />
        {monthly ? <SelectField f={f} k="from" label={t.fromMonth} options={Array.from({ length: 8 }, (_, i) => month(i - 1)).map((m) => ({ value: m, label: fmtPeriod(m) }))} /> : <DateField f={f} k="due" label={t.dueDate} first={today()} />}
      </FieldRow>
    </FormDialog>
  );
}
