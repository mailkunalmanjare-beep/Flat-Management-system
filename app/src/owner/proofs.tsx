// Port of admin_web/lib/screens/payment_proofs.dart (ADR-037, ADR-038): UPI screenshots waiting for the owner, and the UPI QR tenants scan.
import React from 'react';
import { Image, View } from 'react-native';
import { fmtDate, fmtPeriod, inr } from '../core/format';
import type { Rec } from '../core/money';
import { api, db, rows } from '../core/session';
import { Btn, Card, Chip, Col, EmptyState, H2, Row, T } from '../ui/base';
import { Ic } from '../ui/icons';
import { useLoad } from '../ui/loaded';
import { confirm, openDialog } from '../ui/overlay';
import { C, R } from '../ui/theme';
import { RejectDialog } from './kyc';
import { invoicePaid, paidDialog } from './paid';
import { Filter, Load, openStored, pickAndUpload, refreshCounts, t, write } from './ui';

const SELECT = 'id, amount, utr, file_key, created_at, invoice_id, deposit_id, ai_read, ai_flags, occupants(name, phone), flats(number, blocks(name), properties(name)), invoices(invoice_no, period, kind)';
/** All waiting screenshots, or one flat's. `onDone`: the page around shows payments and bills too. */
export function ProofList({ flatId, hideEmpty, onDone }: { flatId?: string; hideEmpty?: boolean; onDone?: () => unknown }) {
  const q = useLoad(() => { const x = db.from('payment_proofs').select(SELECT).eq('status', 'PENDING'); return rows((flatId ? x.eq('flat_id', flatId) : x).order('created_at')); }, 'proofs:' + (flatId ?? 'all'), { keep: true });
  return <Load of={q}>{(list, reload) => (!list.length && hideEmpty ? null : <ProofCards rows={list} onDone={async () => { refreshCounts(); await Promise.all([reload(), onDone?.()]); }} />)}</Load>;
}
export function ProofCards({ rows: list, onDone }: { rows: Rec[]; onDone: () => unknown }) {
  if (!list.length) return <EmptyState icon="task_alt" message={t.noProofs} />;
  return (
    <Col gap={12}>
      {list.map((p) => {
        const who = p.occupants?.name ?? '', inv = p.invoices, flags: string[] = p.ai_flags ?? [], what = inv ? inv.invoice_no + (inv.period ? ` · ${fmtPeriod(inv.period)}` : '') : t.deposit;
        const approve = async () => {
          const text = t.approvePaymentConfirm(inr(p.amount, true), who, p.utr) + (flags.length ? `\n\n${t.aiWarnings(flags.length)}` : '');
          if (await confirm({ title: t.approvePayment, body: text, ok: t.approvePayment, cancel: t.cancel })) {
            let paid: Rec = {};
            if (!(await write(async () => { paid = await api.post(`/payment-proofs/${p.id}/approve`, {}); }))) return;
            const done = { id: paid.id, receiptNo: paid.receiptNo, amount: paid.amount ?? p.amount, what: inv?.invoice_no ?? t.deposit, name: who, phone: p.occupants?.phone, flat: p.flats };
            void (p.invoice_id ? invoicePaid(p.invoice_id, done) : paidDialog(done));
            await onDone();
          }
        };
        const reject = async () => { if (await openDialog((close) => <RejectDialog title={t.rejectPayment} hint={t.rejectPaymentHint} k="rejectPaymentReason" close={close} send={(reason) => api.post(`/payment-proofs/${p.id}/reject`, { reason })} />)) await onDone(); };
        return (
          <Row key={p.id} wrap style={{ columnGap: 16, rowGap: 10, padding: 14, borderRadius: R.md, backgroundColor: C.primarySoft }}>
            <Filter w={320}><T w={600}>{[who, p.flats?.properties?.name, p.flats?.blocks?.name, p.flats?.number].filter(Boolean).join(' · ')}</T><T s={12} c={C.textMuted}>{`${what} · UTR ${p.utr} · ${fmtDate(p.created_at)}`}</T></Filter>
            <T s={18} w={600}>{inr(p.amount, true)}</T><AiCheck read={p.ai_read} flags={flags} />
            <Btn kind="outlined" small icon="image_outlined" label={t.viewScreenshot} onPress={() => openStored(p.file_key)} /><Btn small icon="check" testID={'approveProof-' + p.id} label={t.approvePayment} onPress={() => void approve()} /><Btn kind="outlined" small danger icon="close" testID={'rejectProof-' + p.id} label={t.rejectPayment} onPress={() => void reject()} />
          </Row>
        );
      })}
    </Col>
  );
}
const RED = ['READ_FAILED', 'NOT_SUCCESS', 'PAYEE_MISMATCH'];
/** What was read from the screenshot, checked against what the resident sent. Advisory: the owner decides. */
export function AiCheck({ read, flags }: { read?: Rec | null; flags: string[] }) {
  const r = read ?? {};
  const label = (f: string) => (({
    READ_FAILED: t.aiReadFailed, NOT_SUCCESS: t.aiNotSuccess, UTR_CHANGED: t.aiUtrChanged(r.utr), AMOUNT_CHANGED: t.aiAmountChanged(typeof r.amount === 'number' ? inr(r.amount, true) : '?'), PAYEE_MISMATCH: t.aiPayeeMismatch(r.payeeUpi), AMOUNT_NOT_BILL: t.aiAmountNotBill, DATE_OLD: t.aiDateOld,
  }) as Record<string, string>)[f] ?? f;
  return <Row wrap gap={6}>{flags.length ? flags.map((f) => <Chip key={f} label={label(f)} t={RED.includes(f) ? 'danger' : 'warning'} />) : <Chip label={t.aiVerified} t="success" />}</Row>;
}
/** Settings → Billing: the UPI QR picture tenants scan (saved at once, separate from the form's Save). */
export function UpiQrCard({ qrKey }: { qrKey: string | null }) {
  const [key, setKey] = React.useState(qrKey), url = useLoad(async () => (key ? ((await api.get('/files/download-url', { key })).url as string) : null), 'qr:' + key);
  const set = async (k: string | null) => { await api.put('/settings/upi-qr', { key: k }); setKey(k); };
  return (
    <Card gap={12}>
      <View><H2>{t.upiQr}</H2><T s={12} c={C.textMuted}>{t.upiQrHint}</T></View>
      <Row wrap top gap={16}>
        <View style={{ width: 140, height: 140, borderRadius: R.md, overflow: 'hidden', alignItems: 'center', justifyContent: 'center', backgroundColor: C.surfaceAlt }}>{url.data ? <Image source={{ uri: url.data }} accessibilityLabel={t.upiQr} resizeMode="contain" style={{ width: 140, height: 140 }} /> : <Ic n="qr_code_2" size={48} color={C.textMuted} />}</View>
        <Col gap={8}><Btn testID="uploadQr" icon="upload_outlined" label={key ? t.replaceQr : t.uploadQr} onPress={async () => { const f = await pickAndUpload('qr', { images: true }); if (f) await set(f.key); }} />{key && <Btn kind="text" icon="delete_outline" label={t.removeQr} onPress={() => set(null)} />}</Col>
      </Row>
    </Card>
  );
}
