// Port of resident_app/lib/screens/pay_screens.dart: RWPay and RWReceipt.
import React, { useState, type ReactNode } from 'react';
import { Pressable, View } from 'react-native';
import { fmtDate, fmtTime, inr, monthName, num } from '../core/format';
import { livePayments } from '../core/money';
import { Btn, Card, Chip, Col, H2, Row, T } from '../ui/base';
import { Input } from '../ui/form';
import { Ic } from '../ui/icons';
import { useLoad } from '../ui/loaded';
import { usePage } from '../ui/routes';
import { Page, Split, usePanel } from '../ui/shell';
import { C, R, usePhone } from '../ui/theme';
import { graceEnd, openOf, sumOpen } from './dash';
import { amountError, MIN, payFlow, type PayArgs } from './pay';
import { loadProofs, proofWaiting } from './proofs';
import { db, razorpayOn, row, rows, type Rec } from './session';
import { billTitle, Frame, LoadedPage, openPdf, useOwner, useTenant } from './ui';

/** How much (everything, one bill, another amount), pay with, and the summary with one Pay button. */
export function PayScreen() {
  const { s, t, nav } = useTenant(), { query } = usePage(), wide = usePanel() >= 900;
  const [pick, setPick] = useState<string>(), [method, setMethod] = useState('upi'), [other, setOther] = useState(''), [busy, setBusy] = useState(false);
  const q = useLoad(async () => {
    const [bills, settings, proofs] = await Promise.all([
      rows(db.from('invoices').select('id, invoice_no, kind, period, total, amount_paid, due_date, grace_days, status, invoice_items(description)').eq('occupant_id', s.occupantId).in('status', ['UNPAID', 'PARTIAL', 'OVERDUE']).order('due_date')),
      row(db.from('org_settings').select('upi_id, allow_partial_payments, razorpay_key_id').maybeSingle()), loadProofs(s.occupantId),
    ]);
    // with UPI screenshots each bill is paid on its own; one already sent waits for the owner
    return { settings, dues: bills.filter((b) => razorpayOn(settings) || !proofWaiting(proofs[b.id])) };
  }, 'pay:' + s.flatId, { tick: s.moneyTick });
  return (
    <LoadedPage of={q} title={t.payTitle}>
      {({ dues, settings }) => {
        const total = sumOpen(dues), partial = settings?.allow_partial_payments === true, online = razorpayOn(settings), upi = !online && settings?.upi_id != null, has = (id?: string) => dues.some((b) => b.id === id);
        const choice = pick && (pick === 'all' || pick === 'other' || has(pick)) ? pick : has(query.invoice) ? query.invoice! : dues.length === 1 || (upi && dues.length) ? dues[0].id : 'all';
        const bill = dues.find((b) => b.id === choice), typed = Number(other.trim()), amount = choice === 'all' ? total : bill ? openOf(bill) : typed > 0 ? typed : 0;
        const err = choice === 'other' && other.trim() ? amountError(t, other, total, true) : null, canPay = online && amount > 0 && !err && !busy;
        const payingFor = choice === 'all' ? dues.map((b) => (b.period ? monthName(b.period) : billTitle(b))).join(' + ') : bill ? billTitle(bill) : t.otherAmount;
        const methods = [['upi', 'play_arrow_rounded', 'UPI', t.payUpiSub], ['card', 'credit_card', t.payCard, t.payCardSub], ['netbanking', 'account_balance_outlined', t.payNetbanking, t.payNetbankingSub]];
        const pay = async (a: Partial<PayArgs>) => { setBusy(true); try { return await payFlow(s, t, nav, { invoiceId: bill?.id, balance: amount, ...a }); } finally { setBusy(false); } };
        const option = (v: string, title: string, sub: string, n?: number) => (
          <Choice key={v} on={choice === v} onPress={() => setPick(v)}>
            <Row gap={14}><Ic n={choice === v ? 'radio_button_checked' : 'radio_button_off'} size={22} color={choice === v ? C.primary : C.textMuted} /><Col flex><T w={500}>{title}</T><T s={12} c={C.textMuted}>{sub}</T></Col>{n != null && <T s={16} w={600}>{inr(n)}</T>}</Row>
          </Choice>
        );
        const line = (k: string, v: string) => <Row gap={16} style={{ paddingVertical: 18, borderBottomWidth: 1, borderColor: C.border }}><T s={12} c={C.textMuted}>{k}</T><View style={{ flex: 1 }}><T right max={2}>{v}</T></View></Row>;
        return (
          <Frame title={t.payTitle} back={{ label: t.backToBills, onPress: () => nav.go('/bills') }} wide>
            <Page>
              <Split flex={[5, 3]} wide={wide} gap={16} top>
                <Col gap={16}>
                  <Card gap={10}>
                    <H2>{t.howMuch}</H2>
                    {!dues.length && <T c={C.textMuted}>{t.allPaidCheck}</T>}
                    {dues.length > 1 && !upi && option('all', t.everythingDue, dues.map(billTitle).join(' + '), total)}
                    {dues.map((b) => option(b.id, t.billBalanceOption(billTitle(b)), `${t.invoiceStatus(b.status)} · ${b.invoice_no ?? ''}`, openOf(b)))}
                    {partial && total > MIN && !upi && option('other', t.otherAmount, t.otherAmountHint(inr(MIN)))}
                    {choice === 'other' && <Input testID="otherAmount" autoFocus value={other} onChange={setOther} label={t.amountToPay} inputMode="decimal" error={err ?? undefined} />}
                  </Card>
                  {!upi && (
                    <Card gap={14}>
                      <H2>{t.payWith}</H2>
                      <Row gap={12} style={{ alignItems: 'stretch' }}>
                        {methods.map(([k, icon, title, sub]) => (
                          <View key={k} style={{ flex: 1 }}>
                            <Choice on={method === k} onPress={() => setMethod(k)} fill>
                              <View style={{ width: 40, height: 40, borderRadius: 10, alignItems: 'center', justifyContent: 'center', backgroundColor: method === k ? C.primary : C.primarySoft }}><Ic n={icon} color={method === k ? '#fff' : C.primary} /></View>
                              <T w={600} style={{ marginTop: 16 }}>{title}</T><T s={12} c={C.textMuted} max={1}>{sub}</T>
                            </Choice>
                          </View>
                        ))}
                      </Row>
                    </Card>
                  )}
                </Col>
                <Card>
                  <H2>{t.summary}</H2>
                  {line(t.flatLabel, s.flatLabel(s.flat))}{line(t.payingFor, payingFor)}{line(t.methodLabel, upi ? 'UPI' : methods.find((m) => m[0] === method)![2])}{line(t.convenienceFee, inr(0, true))}
                  <Row gap={8} style={{ paddingVertical: 18 }}><View style={{ flex: 1 }}><T s={16} w={600}>{t.youPay}</T></View><T s={28} w={600} lh={1.25}>{inr(amount)}</T></Row>
                  {online ? (
                    <>
                      <Btn label={t.payAmount(inr(amount))} disabled={!canPay} onPress={() => pay({ exact: true, method })} />
                      <Row gap={6} style={{ justifyContent: 'center', marginTop: 14 }}><Ic n="verified_user_outlined" size={14} color={C.textMuted} /><T s={12} c={C.textMuted}>{t.securePayment}</T></Row>
                    </>
                  ) : upi ? <Btn testID="payByUpi" label={t.payByUpiAmount(inr(amount))} disabled={!(amount > 0 && bill)} onPress={async () => { if (await pay({ title: billTitle(bill!) })) nav.go('/bills'); }} />
                    : <T center c={C.textMuted}>{t.onlineNotSetUp}</T>}
                </Card>
              </Split>
            </Page>
          </Frame>
        );
      }}
    </LoadedPage>
  );
}
/** Selectable tile: blue border and tint when chosen. */
const Choice = ({ on, onPress, children, fill }: { on: boolean; onPress: () => void; children: ReactNode; fill?: boolean }) => (
  <Pressable role="radio" aria-checked={on} onPress={onPress} style={{ padding: on ? 15.5 : 16, borderRadius: R.lg, borderWidth: on ? 1.5 : 1, borderColor: on ? C.primary : C.border, backgroundColor: on ? C.primarySoft : C.surface, flex: fill ? 1 : undefined }}>{children}</Pressable>
);

/** The bill's balance just before this payment (later payments not counted); null for a deposit. */
export const balanceBefore = (p: Rec): number | null => (p.invoices ? num(p.invoices.total) - livePayments(p.invoices.payments ?? []).filter((x) => x.id !== p.id && x.paid_at < p.paid_at).reduce((s, x) => s + num(x.amount), 0) : null);
/** RWReceipt: amount, date, method; who, flat, bill, reference, balance before and now; what is still due; PDF. */
export function ReceiptScreen() {
  const { s, t, nav } = useTenant(), { id } = usePage(), phone = usePhone(), wide = usePanel() >= 900, owner = useOwner();
  const q = useLoad(async () => {
    const [p, dues] = await Promise.all([
      row(db.from('payments').select('id, type, amount, mode, source, reference, gateway_payment_id, paid_at, receipt_no, reverses_payment_id, occupants(name), flats(number, blocks(name), properties(name)), invoices(invoice_no, kind, period, total, due_date, invoice_items(description), payments(id, type, amount, paid_at, reverses_payment_id))').eq('id', id).single()),
      rows(db.from('invoices').select('total, amount_paid, period, due_date, grace_days, status').eq('occupant_id', s.occupantId).in('status', ['UNPAID', 'PARTIAL', 'OVERDUE']).order('due_date')),
    ]);
    return { p: p!, dues };
  }, 'receipt:' + id, { keep: true });
  return (
    <LoadedPage of={q} title={t.paymentReceipt}>
      {({ p, dues }) => {
        const inv = p.invoices, amount = num(p.amount), before = balanceBefore(p), still = sumOpen(dues), mode = p.mode === 'ONLINE' ? 'Online' : p.mode === 'ADVANCE' ? t.advanceRent : p.mode;
        const facts: [string, string][] = [
          [t.paidBy, p.occupants?.name ?? s.me?.name ?? '—'], [t.flatLabel, p.flats ? s.flatLabel({ flats: p.flats }) : s.flatLabel(s.flat)],
          [t.forBill, inv?.invoice_no ?? (p.type === 'DEPOSIT' ? t.deposit : p.type === 'ADVANCE' ? t.advanceRent : '—')], [t.billMonth, inv ? billTitle(inv) : '—'],
          [t.methodLabel, !mode ? '—' : p.source === 'RAZORPAY' ? `${mode} · Razorpay` : mode], [t.referenceLabel, p.reference ?? p.gateway_payment_id ?? '—'],
        ];
        if (before != null) facts.push([t.balanceBefore, inr(before, true)], [t.balanceNow, inr(Math.max(0, before - amount), true)]);
        return (
          <Frame title={t.paymentReceipt} back={{ label: t.allPayments, onPress: () => nav.go('/payments') }} wide
            actions={<>{p.receipt_no && <Btn kind="outlined" icon="download_outlined" label={t.downloadPdf} onPress={() => openPdf(s, `/resident/payments/${p.id}/receipt`, p.receipt_no)} />}{!phone && <Btn label={t.backToDashboard} onPress={() => nav.go('/')} />}</>}>
            <Page>
              <Split flex={[2, 3]} wide={wide} gap={16} top>
                <Card style={{ alignItems: 'center', paddingVertical: 30 }} gap={8}>
                  <View style={{ width: 72, height: 72, borderRadius: 36, alignItems: 'center', justifyContent: 'center', backgroundColor: C.successSoft, marginBottom: 10 }}><Ic n="check" size={36} color={C.success} /></View>
                  <T s={18} w={600}>{t.paymentSuccessful}</T>
                  <T s={phone ? 30 : 34} w={600} lh={1.25} max={1}>{inr(amount, true)}</T>
                  <T s={12} c={C.textMuted}>{`${fmtDate(p.paid_at)} · ${fmtTime(p.paid_at)} · ${p.mode ?? ''}`}</T>
                  {still > 0 && <View style={{ marginTop: 10, paddingHorizontal: 14, paddingVertical: 10, borderRadius: R.md, backgroundColor: C.primarySoft }}><T s={13} c={C.primaryDark} center>{t.stillDueLine(inr(still), fmtDate(graceEnd(dues[0])).slice(0, 6))}</T></View>}
                </Card>
                <Card gap={8}>
                  <Row gap={8}><Col flex><H2>{p.receipt_no ?? t.pendingReceipt}</H2><T s={12} c={C.textMuted}>{owner?.organization ?? ''}</T></Col><Chip label={t.paid} t="success" /></Row>
                  <View style={{ flexDirection: 'row', flexWrap: 'wrap', justifyContent: 'space-between' }}>
                    {facts.map(([k, v]) => <Row key={k} gap={12} style={{ width: phone ? '100%' : '48%', paddingVertical: 16, borderBottomWidth: 1, borderColor: C.border }}><T s={12} c={C.textMuted}>{k}</T><View style={{ flex: 1 }}><T w={500} right>{v}</T></View></Row>)}
                  </View>
                </Card>
              </Split>
            </Page>
          </Frame>
        );
      }}
    </LoadedPage>
  );
}
