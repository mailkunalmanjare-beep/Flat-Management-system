// Port of ui_kit/lib/src/money_tracker.dart: month-by-month rent record for the tenant's home and the owner's flat page.
import { addDays, isoDate, isoMonth, num, toDate, two } from './format';

export type Rec = Record<string, any>;
export type MonthState = 'paid' | 'partPaid' | 'notPaid' | 'overdue' | 'upcoming' | 'noBill';
export type MonthRow = { month: string; billed: number; paid: number; balance: number; due: string | null; paidOn: string | null; state: MonthState; late: boolean; receipt: Rec | null };

const day = (v: string) => isoDate(toDate(v));
const live = (i: Rec) => i.status !== 'CANCELLED';
const round = (n: number) => Math.round(n * 100) / 100;
const sum = (rows: Rec[], f: (r: Rec) => unknown) => round(rows.reduce((s, r) => s + num(f(r)), 0));
const graceEnd = (i: Rec) => addDays(day(i.due_date), i.grace_days ?? 0);

/** The month a bill belongs to: its period, or (an ad hoc bill without one) its due date. */
export const billMonth = (i: Rec): string => (i.period?.length === 7 ? i.period : day(i.due_date).slice(0, 7));

export const billOverdue = (i: Rec, now: Date | string): boolean =>
  i.status === 'OVERDUE' || (i.status !== 'PAID' && live(i) && (typeof now === 'string' ? now : isoDate(now)) > graceEnd(i));

/** Bill payments that still count: INVOICE rows not reversed later. */
export function livePayments(payments: Rec[]): Rec[] {
  const reversed = new Set(payments.filter((p) => p.type === 'REVERSAL' && p.reverses_payment_id).map((p) => p.reverses_payment_id));
  return payments.filter((p) => p.type === 'INVOICE' && !reversed.has(p.id));
}

export function monthTracker(year: number, invoices: Rec[], payments: Rec[], now: Date): MonthRow[] {
  const t = isoDate(now), paid = livePayments(payments);
  return Array.from({ length: 12 }, (_, m) => {
    const month = `${year}-${two(m + 1)}`, bills = invoices.filter((i) => live(i) && billMonth(i) === month);
    if (!bills.length) return { month, billed: 0, paid: 0, balance: 0, due: null, paidOn: null, state: month > isoMonth(now) ? 'upcoming' : 'noBill', late: false, receipt: null };
    const billed = sum(bills, (i) => i.total), got = sum(bills, (i) => i.amount_paid), ids = new Set(bills.map((i) => i.id));
    const rows = paid.filter((p) => ids.has(p.invoice_id)).sort((a, b) => (a.paid_at < b.paid_at ? -1 : 1));
    const due = bills.map((i) => day(i.due_date)).sort()[0], grace = bills.map(graceEnd).sort().at(-1)!;
    const paidOn = rows.length ? day(rows.at(-1)!.paid_at) : null;
    const state: MonthState = got >= billed ? 'paid' : bills.some((i) => billOverdue(i, t)) ? 'overdue' : got > 0 ? 'partPaid' : t > due ? 'notPaid' : 'upcoming';
    return { month, billed, paid: got, balance: round(billed - got), due, paidOn, state, late: state === 'paid' && !!paidOn && paidOn > grace, receipt: rows.filter((p) => p.receipt_no).at(-1) ?? null };
  });
}

/** Paid this year (reversals off, deposits not counted) and what is open: pending (not yet overdue) and overdue never overlap. */
export function moneyTotals(year: number, invoices: Rec[], payments: Rec[], now: Date) {
  const paidThisYear = sum(livePayments(payments).filter((p) => toDate(p.paid_at).getFullYear() === year), (p) => p.amount);
  let pending = 0, overdue = 0;
  for (const i of invoices) {
    const open = num(i.total) - num(i.amount_paid);
    if (!live(i) || i.status === 'PAID' || open <= 0) continue;
    if (billOverdue(i, now)) overdue += open; else pending += open;
  }
  return { paidThisYear, pending: round(pending), overdue: round(overdue) };
}
