// P1-PAY-10: after money is received, the owner sends the receipt to the tenant on WhatsApp with one tap.
import React from 'react';
import { inr, num, today, fmtDate } from '../core/format';
import type { Rec } from '../core/money';
import { db, row } from '../core/session';
import { Btn, Col, T } from '../ui/base';
import { Ic } from '../ui/icons';
import { Dialog, openDialog } from '../ui/overlay';
import { C } from '../ui/theme';
import { flatLabel, openPdf, t, whatsapp } from './ui';

type Paid = { id?: string; receiptNo?: string | null; amount: unknown; paidOn?: string; what: string; name?: string | null; phone?: string | null; flat?: Rec | null; left?: number };
const WHO = 'name,phone,flats(number,blocks(name))';
/** Who paid is read after saving. If that fails the payment is still saved, so the popup only loses its WhatsApp button. */
const quiet = (q: Promise<Rec | null>) => q.catch(() => null);
export async function invoicePaid(invoiceId: string, p: Paid) {
  const i = await quiet(row(db.from('invoices').select('total,amount_paid,occupants(name,phone),flats(number,blocks(name))').eq('id', invoiceId).single()));
  return paidDialog({ left: i ? num(i.total) - num(i.amount_paid) : undefined, name: i?.occupants?.name, phone: i?.occupants?.phone, flat: i?.flats, ...p });
}
export async function depositPaid(occupantId: string, p: Paid) {
  const o = await quiet(row(db.from('occupants').select(WHO).eq('id', occupantId).single()));
  return paidDialog({ name: o?.name, phone: o?.phone, flat: o?.flats, ...p });
}
export const paidDialog = (p: Paid) => openDialog((close) => <PaidDialog p={p} close={() => close()} />);
function PaidDialog({ p, close }: { p: Paid; close: () => void }) {
  const flat = p.flat ? flatLabel(p.flat) : '', left = p.left == null ? null : Math.max(0, p.left);
  return (
    <Dialog small title={t.paymentReceived} icon={<Ic n="check_circle" size={48} color={C.success} />} close={close} actions={[{ label: t.close, kind: 'text', onPress: close }]}>
      <Col gap={12}>
        <Col gap={2}><T center s={30} w={600} num>{inr(p.amount, true)}</T><T center c={C.textSecondary}>{[p.name, flat].filter(Boolean).join(' · ')}</T>{left != null && <T center s={13} c={left ? C.warning : C.success}>{left ? `${t.balance}: ${inr(left, true)}` : t.nothingLeft}</T>}</Col>
        {!!p.phone && <Btn testID="paidWhatsapp" icon="chat_outlined" label={t.sendOnWhatsapp} style={{ minHeight: 52, backgroundColor: C.success }} onPress={() => whatsapp(p.phone!, (m) => m.paidMessage(p.name ?? '', inr(p.amount, true), flat, p.what, p.receiptNo ?? '', fmtDate(p.paidOn ?? today()), left == null ? '' : left ? inr(left, true) : '0'))} />}
        {!!p.id && <Btn kind="outlined" icon="picture_as_pdf_outlined" label={t.receiptPdf} onPress={() => openPdf(`/payments/${p.id}/receipt`, p.receiptNo ?? 'receipt')} />}
        {!p.phone && <T center s={13} c={C.textMuted}>{t.noPhoneSaved}</T>}
      </Col>
    </Dialog>
  );
}
