// P1-PAY-11 advance rent: money for the coming months. The server pays the open bills, then each new bill, from it.
import React, { useState } from 'react';
import { View } from 'react-native';
import { inr, num, today } from '../core/format';
import type { Rec } from '../core/money';
import { api } from '../core/session';
import { ChoiceChip, Col, Row, T } from '../ui/base';
import { Choices, DateField, Field, FormDialog, useForm } from '../ui/form';
import { Ic } from '../ui/icons';
import { openDialog } from '../ui/overlay';
import { C, R } from '../ui/theme';
import { depositPaid } from './paid';
import { amount, amountOf, newKey, options, refreshCounts, t } from './ui';

const MODES = ['CASH', 'UPI', 'CHEQUE', 'BANK'];
/** What happens to the money, before it is saved. */
export const AdvanceNote = ({ extra, months }: { extra: number; months?: number }) => (
  <Row top gap={10} testID="advanceNote" style={{ padding: 14, backgroundColor: C.successSoft, borderRadius: R.md }}>
    <Ic n="savings_outlined" size={22} color={C.success} />
    <Col flex gap={2}><T w={600} c={C.success}>{t.advanceKept(inr(extra, true))}</T><T s={13}>{t.advancePays}</T>{!!months && months >= 1 && <T s={13} c={C.textMuted}>{t.advanceMonths(Math.floor(months))}</T>}</Col>
  </Row>
);
/** Any time, also when nothing is unpaid. `due` = what is unpaid now: it is paid first. */
export async function advanceDialog(lease: Rec, due: number): Promise<boolean> {
  const p = await openDialog<Rec>((close) => <Advance lease={lease} due={due} close={close} />);
  if (!p) return false;
  refreshCounts();
  void depositPaid(lease.occupant_id, { id: p.id, receiptNo: p.receiptNo, amount: p.amount, paidOn: p.paidOn, what: '', bills: p.bills ?? [], kept: num(p.kept) }); // not awaited: the page behind reloads meanwhile
  return true;
}
function Advance({ lease, due, close }: { lease: Rec; due: number; close: (v?: any) => void }) {
  const f = useForm({ amount: '', mode: 'CASH', reference: '', paidOn: today() }), [key] = useState(newKey), rent = num(lease.monthly_rent);
  const given = Number(amountOf(f.v.amount)) || 0, extra = Math.max(0, given - due), of = (n: number) => String(Math.round((due + n * rent) * 100) / 100);
  const save = async () => ({ amount: amountOf(f.v.amount), paidOn: f.v.paidOn, ...(await api.post(`/leases/${lease.id}/advance-payments`, { amount: amountOf(f.v.amount), mode: f.v.mode, reference: f.v.reference, paidOn: f.v.paidOn }, key)) });
  return (
    <FormDialog title={t.takeAdvance} saveLabel={t.savePayment} close={close} f={f} save={save}>
      <T c={C.textSecondary}>{t.advanceHelp}</T>
      {due > 0 && <View style={{ padding: 14, backgroundColor: C.warningSoft, borderRadius: R.md }}><T>{t.advanceDueFirst(inr(due, true))}</T></View>}
      {rent > 0 && <Row wrap gap={8}>{[1, 2, 3, 6].map((n) => <ChoiceChip key={n} testID={'months' + n} label={t.monthsCount(n)} on={f.v.amount === of(n)} onPress={() => f.set({ amount: of(n) })} />)}</Row>}
      <Field f={f} k="amount" label={t.amount} prefix="₹" inputMode="decimal" rule={amount()} />
      {extra > 0 && <AdvanceNote extra={extra} months={rent ? extra / rent : 0} />}
      <Choices label={t.mode} value={f.v.mode} options={options(MODES)} onChange={(mode) => f.set({ mode })} /><Field f={f} k="reference" label={f.v.mode === 'CHEQUE' ? t.chequeNo : t.reference} /><DateField f={f} k="paidOn" label={t.paidOn} last={today()} />
    </FormDialog>
  );
}
