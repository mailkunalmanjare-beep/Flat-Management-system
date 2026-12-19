// Ports of resident_app/lib/screens/{pay,upi_pay}.dart (P2-RBL-03..06, ADR-037, ADR-038).
import { setStringAsync } from 'expo-clipboard';
import React, { useState } from 'react';
import { ActivityIndicator, Image, View } from 'react-native';
import { ApiFailure } from '../core/api';
import { inr } from '../core/format';
import type { Nav } from '../core/nav';
import { openCheckout, openUrl } from '../device';
import { Btn, Card, Col, H2, Row, T } from '../ui/base';
import { Field, FormDialog, useForm } from '../ui/form';
import { Dialog, openDialog, toast } from '../ui/overlay';
import { C, productName, R } from '../ui/theme';
import { db, razorpayOn, row, type Rec, type TenantSession } from './session';
import { pickAndUpload, useT, useTenant, type Texts } from './ui';

/** The server refuses smaller part payments too (unless they clear the whole balance). */
export const MIN = 500;
export const amountError = (t: Texts, v: string, max: number, part: boolean) => {
  const n = Number(v.trim());
  if (!v.trim() || !(n > 0) || n > max) return t.amountTooHigh(inr(max, true));
  return part && n < max && n < MIN ? t.minPart(inr(MIN)) : null;
};
export type PayArgs = { invoiceId?: string; leaseId?: string; balance: number; exact?: boolean; method?: string; title?: string };

/** "Pay now" for one bill, the deposit of a lease, or everything due (oldest first). The server sets and checks the amount; only
    Razorpay's verified result marks anything paid. Without Razorpay: the owner's UPI ID and a screenshot. True when something was recorded. */
export async function payFlow(s: TenantSession, t: Texts, nav: Nav, a: PayArgs): Promise<boolean> {
  const settings = await row(db.from('org_settings').select('upi_id, upi_qr_key, allow_partial_payments, razorpay_key_id').maybeSingle());
  const byUpi = () => {
    if (!a.invoiceId && !a.leaseId) { toast(t.pickOneBill); nav.go('/bills'); return false; } // a screenshot is for one bill
    return upiPay(s, settings!, { ...a, title: a.title ?? (a.leaseId ? t.securityDeposit : t.payNow) });
  };
  if (!razorpayOn(settings)) { if (settings?.upi_id) return byUpi(); toast(t.onlineNotSetUp); return false; }
  let amount = a.balance;
  if (!a.exact && !a.leaseId && settings!.allow_partial_payments === true && amount > MIN) {
    const v = await openDialog<number>((close) => <PartAmount balance={a.balance} close={close} />);
    if (!v) return false;
    amount = v;
  }
  const path = a.leaseId ? `/resident/leases/${a.leaseId}/deposit` : a.invoiceId ? `/resident/invoices/${a.invoiceId}` : `/resident/flats/${s.flatId}`;
  try {
    const o = await s.api.post(path + '/checkout', a.leaseId ? {} : { amount }), org = s.me?.organization;
    const r = await openCheckout({ keyId: o.keyId, orderId: o.orderId, amountPaise: o.amountPaise, name: org?.brand ?? productName, image: org?.logoUrl, description: o.description, email: s.me?.email, phone: s.me?.phone, method: a.method });
    if (!r) return false;
    // right away, so the bill shows paid within seconds; the webhook covers a closed app
    const receipt = await s.api.post(path + '/verify', { orderId: r.orderId, paymentId: r.paymentId, signature: r.signature });
    s.moneyTick++; s.changed();
    if (receipt.payments?.length) nav.go('/payments/' + receipt.payments[0].id); else toast(t.paymentDone);
    return true;
  } catch (e) {
    if (!(e instanceof ApiFailure) || e.code !== 'PAYMENTS_NOT_CONFIGURED') throw e;
    if (settings?.upi_id) return byUpi();
    toast(t.payOfflineNoUpi);
    return false;
  }
}
function PartAmount({ balance, close }: { balance: number; close: (v?: number) => void }) {
  const t = useT(), f = useForm({ amount: balance.toFixed(2) });
  return (
    <FormDialog title={t.payNow} saveLabel={t.payNow} cancelLabel={t.cancel} f={f} close={close} save={async () => Number(f.v.amount.trim())}>
      <T>{t.partialHint}</T>
      <Field f={f} k="amount" label={t.amountToPay} inputMode="decimal" rule={(v) => amountError(t, v, balance, true)} />
    </FormDialog>
  );
}

async function upiPay(s: TenantSession, settings: Rec, a: PayArgs & { title: string }): Promise<boolean> {
  let qr: string | null = null;
  if (settings.upi_qr_key) qr = await s.api.get('/resident/files', { key: settings.upi_qr_key }).then((r) => r.url, () => null); // the UPI ID still works
  return (await openDialog<boolean>((close) => <UpiPay s={s} close={close} invoiceId={a.invoiceId} leaseId={a.leaseId} title={a.title} balance={a.balance} upiId={settings.upi_id} qrUrl={qr} partial={settings.allow_partial_payments === true && !a.leaseId} />)) === true;
}
type UpiProps = { s: TenantSession; close: (sent?: boolean) => void; invoiceId?: string; leaseId?: string; title: string; balance: number; upiId: string; qrUrl?: string | null; partial?: boolean };
/** ADR-037: the owner's UPI ID or QR, then screenshot + UTR + amount for one bill or the deposit; the owner approves it. */
export function UpiPay({ s, close, invoiceId, leaseId, title, balance, upiId, qrUrl, partial }: UpiProps) {
  const t = useT(), f = useForm({ utr: '', amountPaid: balance.toFixed(2) });
  const [file, setFile] = useState<{ key: string; name: string }>(), [read, setRead] = useState<Rec | null>(null), [reading, setReading] = useState(false);
  const link = `upi://pay?pa=${encodeURIComponent(upiId)}&pn=Owner&am=${balance.toFixed(2)}&cu=INR&tn=${encodeURIComponent(title)}`;
  const upload = async () => {
    const r = await pickAndUpload(s.api, 'proofs', true);
    if (!r) return;
    setFile(r); setRead(null); setReading(true);
    // ADR-038: the server reads it; the fields stay editable (the owner sees any change)
    const x = await s.api.post('/resident/payment-proofs/read', { fileKey: r.key }).catch(() => ({ ok: false }) as Rec);
    setReading(false); setRead(x);
    if (x.ok && typeof x.utr === 'string') f.set({ utr: x.utr });
    if (x.ok && partial && typeof x.amount === 'number') f.set({ amountPaid: x.amount.toFixed(2) });
  };
  const send = async () => {
    if (!f.ok()) return;
    if (!file) return toast(t.uploadScreenshotFirst);
    await s.api.post('/resident/payment-proofs', { ...(invoiceId ? { invoiceId } : {}), ...(leaseId ? { leaseId } : {}), amount: Number(f.v.amountPaid.trim()), utr: f.v.utr.trim(), fileKey: file.key });
    s.moneyTick++; s.changed();
    toast(t.proofSent); close(true);
  };
  return (
    <Dialog title={t.payByUpi} width={520} close={() => close()}>
      <Col gap={16}>
        <Card gap={12} pad={16}>
          <View><T c={C.textMuted}>{title}</T><T s={24} w={600}>{inr(balance, true)}</T></View>
          <H2>{`1. ${t.scanToPay}`}</H2>
          {qrUrl && <Image testID="upiQr" source={{ uri: qrUrl }} resizeMode="contain" style={{ width: 240, height: 240, alignSelf: 'center', borderRadius: R.md }} />}
          <Row gap={4}><View style={{ flex: 1 }}><T s={16} w={600} sel>{upiId}</T></View><Btn testID="copyUpi" kind="text" icon="copy" label={t.copyUpi} onPress={async () => { await setStringAsync(upiId); toast(t.upiCopied); }} /></Row>
          <Btn kind="outlined" icon="open_in_new" label={t.openUpiApp} onPress={() => openUrl(link, true)} />
        </Card>
        <Card gap={12} pad={16}>
          <H2>{`2. ${t.iHavePaid}`}</H2>
          <Btn testID="uploadScreenshot" kind="outlined" icon={file ? 'check_circle' : 'upload_outlined'} label={file?.name ?? t.uploadScreenshot} disabled={reading} onPress={upload} />
          <ReadLine reading={reading} r={read} t={t} />
          <Field f={f} k="utr" label={t.utrLabel} help={t.utrHint} inputMode="numeric" maxLength={12} rule={(v) => !/^\d{12}$/.test(v.trim()) && t.utrInvalid} />
          <Field f={f} k="amountPaid" label={t.amountPaid} prefix="₹" inputMode="decimal" readOnly={!partial} rule={(v) => amountError(t, v, balance, false)} />
          <Btn testID="sendProof" label={t.sendForApproval} disabled={reading} onPress={send} />
          <T s={12} c={C.textMuted}>{t.upiPendingNote}</T>
        </Card>
      </Col>
    </Dialog>
  );
}
/** Under the upload button: reading…, what was read, or why it could not be. */
function ReadLine({ reading, r, t }: { reading: boolean; r: Rec | null; t: Texts }) {
  if (reading) return <Row gap={8}><ActivityIndicator size="small" color={C.primary} /><T>{t.readingScreenshot}</T></Row>;
  if (!r) return null;
  const facts = [typeof r.amount === 'number' && inr(r.amount, true), r.utr && `UTR ${r.utr}`, r.paidAt && String(r.paidAt).replace('T', ' '), (r.payeeUpi || r.payeeName) && `→ ${r.payeeUpi ?? r.payeeName}`];
  const [fg, bg, text] = !r.ok ? [C.warning, C.warningSoft, t.readFailed] : r.status !== 'SUCCESS' ? [C.danger, C.dangerSoft, t.readNotSuccess] : [C.success, C.successSoft, t.readOk(facts.filter(Boolean).join(' · '))];
  return <View testID="readLine" style={{ padding: 10, borderRadius: R.md, backgroundColor: bg }}><T s={13} c={fg}>{text}</T></View>;
}
