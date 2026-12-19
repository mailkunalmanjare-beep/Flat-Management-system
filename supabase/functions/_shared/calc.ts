// Port of billing/InvoiceCalculator.java and Invoice.refreshStatus: pure money rules (PRD §6.4, ADR-040), no database.
import { addDays, addMonths, endOfMonth, monthName, monthOf } from "./dates.ts";
import { mulPaise, paise } from "./money.ts";

export type Rule = { chargeType: string; calc: string; rate: string; label: string | null; activeFrom: string; activeTo: string | null };
export type Line = { chargeType: string; description: string; qty: string; rate: number; amount: number };

/** The payment day, or the move-in day when the tenant moves in after it. */
export function dueFor(period: string, dueDay: number, leaseStart: string): string {
  const due = `${period}-${String(dueDay).padStart(2, "0")}`;
  return leaseStart > due ? leaseStart : due;
}
/** Due date − lead days; it can fall in the previous month. */
export const generationDate = (period: string, dueDay: number, leaseStart: string, leadDays: number) =>
  addDays(dueFor(period, dueDay, leaseStart), -leadDays);

/** Months to bill at once for a new lease: this and next month whose generation date has come; none before the start. */
export function firstBillPeriods(today: string, leaseStart: string, dueDay: number, leadDays: number): string[] {
  if (leaseStart > today) return [];
  return [monthOf(today), addMonths(monthOf(today), 1)].filter((p) => today >= generationDate(p, dueDay, leaseStart, leadDays));
}
/** Full rent and charges, or nothing when the tenant does not live there on the month's due date. */
export function monthlyLines(period: string, dueDay: number, leaseStart: string, leaseEnd: string | null, rent: number,
  areaSqft: string | null, charges: Rule[]): Line[] {
  if (monthOf(leaseStart) > period || (leaseEnd !== null && dueFor(period, dueDay, leaseStart) > leaseEnd)) return [];
  const when = monthName(period);
  const lines: (Line | null)[] = [line("RENT", "Rent " + when, rent)];
  for (const c of charges) {
    if (c.activeFrom <= endOfMonth(period) && (c.activeTo === null || c.activeTo >= period + "-01")) lines.push(chargeLine(c, areaSqft, when));
  }
  return lines.filter((l): l is Line => l !== null && l.amount > 0);
}
/** One month of a charge; null for PER_UNIT (billed by hand) or PER_SQFT without an area. */
export function chargeLine(c: Rule, areaSqft: string | null, when: string): Line | null {
  if (c.calc === "PER_UNIT") return null;
  const name = c.label?.trim() ? c.label : label(c.chargeType);
  if (c.calc !== "PER_SQFT") return line(c.chargeType, `${name} ${when}`, paise(c.rate));
  if (areaSqft === null) return null;
  return line(c.chargeType, `${name} (${plain(areaSqft)} sq ft × ${c.rate}) ${when}`, mulPaise(c.rate, areaSqft));
}
/** A line the admin typed: amount = qty × rate, half up. */
export const manualLine = (chargeType: string, description: string, qty: string, rate: string): Line =>
  ({ chargeType, description: description.trim(), qty, rate: paise(rate), amount: mulPaise(qty, rate) });
export const total = (lines: Line[]) => lines.reduce((s, l) => s + l.amount, 0);

/** PAID (balance 0) · OVERDUE (after due date + grace) · PARTIAL · UNPAID. */
export function invoiceStatus(totalP: number, paid: number, dueDate: string, graceDays: number, today: string) {
  if (paid >= totalP) return "PAID";
  if (today >= addDays(dueDate, graceDays + 1)) return "OVERDUE";
  return paid > 0 ? "PARTIAL" : "UNPAID";
}
/** "955.00" → "955" */
export const plain = (v: string) => v.includes(".") ? v.replace(/\.?0+$/, "") : v;

const line = (chargeType: string, description: string, amount: number): Line => ({ chargeType, description, qty: "1", rate: amount, amount });
export const label = (t: string) =>
  ({ MAINTENANCE: "Maintenance", WATER: "Water", ELECTRICITY: "Electricity", PARKING: "Parking", RENT: "Rent", LATE_FEE: "Late fee" })[t] ?? "Other";
