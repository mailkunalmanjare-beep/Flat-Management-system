// Port of resident_app/lib/screens/dash_data.dart: what Home shows, from the tenant's own rows.
import { addDays, isoDate, num, toDate, two } from '../core/format';
import { livePayments, moneyTotals, type Rec } from '../core/money';

/** A lease's deposit row (the Data API gives a list or one row). */
export const depositOf = (lease?: Rec | null): Rec | null => (Array.isArray(lease?.deposits) ? lease!.deposits[0] : lease?.deposits) ?? null;
export const openOf = (b: Rec) => num(b.total) - num(b.amount_paid);
export const sumOpen = (bills: Rec[]) => Math.round(bills.reduce((s, b) => s + openOf(b), 0) * 100) / 100;
/** Last day before a bill turns overdue: due date + its grace days. */
export const graceEnd = (b: Rec) => addDays(b.due_date, b.grace_days ?? 0);

export type Dash = { dues: Rec[]; invoices: Rec[]; payments: Rec[]; lease: Rec | null; notices: Rec[]; complaints: Rec[]; kycStatus: string; kycReason?: string | null; online: boolean; proofs: Record<string, Rec>; /** P1-PAY-11: advance rent the owner still keeps. */ advance: number };
export function figures(d: Pick<Dash, 'dues' | 'invoices' | 'payments' | 'lease'>, now = new Date()) {
  const deposit = depositOf(d.lease), live = livePayments(d.payments), monthly = d.invoices.filter((i) => i.kind !== 'ADHOC').at(-1);
  const left = deposit && deposit.status !== 'SETTLED' ? num(deposit.amount) - num(deposit.received) : 0;
  return {
    deposit, depositDue: Math.max(0, left), totalDue: sumOpen(d.dues), totals: moneyTotals(now.getFullYear(), d.invoices, d.payments, now),
    /** Maintenance on the latest monthly bill. */
    maintenance: (monthly?.invoice_items ?? []).filter((x: Rec) => x.charge_type === 'MAINTENANCE').reduce((a: number, x: Rec) => a + num(x.amount), 0),
    lastReceipt: live.filter((p) => p.receipt_no).reduce<Rec | null>((a, p) => (!a || p.paid_at > a.paid_at ? p : a), null),
    nextRentDate: nextRent(d.lease?.due_day, d.invoices, now),
  };
}
/** The payment day of the month after the latest bill, or the next one from today. */
function nextRent(day: number | null | undefined, invoices: Rec[], now: Date): string | null {
  if (!day) return null;
  const at = (y: number, m: number) => isoDate(new Date(y, m, day)), t = isoDate(now);
  let next = at(now.getFullYear(), now.getMonth());
  if (next <= t) next = at(now.getFullYear(), now.getMonth() + 1);
  for (const i of invoices) { const d = toDate(i.due_date), after = at(d.getFullYear(), d.getMonth() + 1); if (after > next) next = after; }
  return next;
}
export const monthsBack = (n: number, now = new Date()) => Array.from({ length: n }, (_, k) => { const m = new Date(now.getFullYear(), now.getMonth() - (n - 1 - k), 1); return `${m.getFullYear()}-${two(m.getMonth() + 1)}`; });
