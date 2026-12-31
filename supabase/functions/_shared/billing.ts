// Port of billing/: charges and invoices (P1-BILL-01, 03..11, ADR-040). Money rules are in calc.ts;
// this module adds numbering, idempotency, locking and transactions. Amounts in its types are whole paise.
import type { Hono } from "npm:hono@4.13.27";
import { chargeLine, dueFor, firstBillPeriods, generationDate, invoiceStatus, type Line, manualLine, monthlyLines, plain, type Rule, total } from "./calc.ts";
import { addMonths, clock, dmy, endOfMonth, istInstant, monthName, monthOf, today } from "./dates.ts";
import { db, refused, type Sql, tx } from "./db.ts";
import { admin, ApiException, body, type Env, fail, found, id, invalid, none, notFound, pdfResponse, type Tenant, trim } from "./http.ts";
import { inr, paise, rs, rupees } from "./money.ts";
import { activeLease, activeLeases, lease, type LeaseInfo, occupantInfo } from "./occupant.ts";
import { buildPdf, type Pdf, qrOf, type Tone } from "./pdf.ts";
import { activeOrgsWithFeature, brand, logoBytes, nextNumber, settings } from "./platform.ts";
import { flatInfo, requireProperty } from "./property.ts";
import { date, dec, list, need, obj, oneOf, type Out, str, text, uuid } from "./valid.ts";

const PERIOD = str({ re: /^\d{4}-(0[1-9]|1[0-2])$/, msg: "Use YYYY-MM" });
const CHARGE = obj({
  flatId: need(uuid),
  chargeType: need(oneOf("MAINTENANCE|WATER|ELECTRICITY|PARKING|OTHER")),
  calc: need(oneOf("FIXED|PER_SQFT|PER_UNIT")),
  rate: need(dec(0, 1_000_000)),
  label: str({ max: 60 }),
  activeFrom: need(date()),
  activeTo: date(),
});
const ITEM = obj({
  chargeType: need(oneOf("RENT|MAINTENANCE|WATER|ELECTRICITY|PARKING|OTHER")),
  description: text({ max: 120 }),
  qty: need(dec(0.001, 100_000)),
  rate: need(dec(0, 10_000_000)),
});
const ADHOC = obj({ flatId: need(uuid), dueDate: need(date()), period: PERIOD, items: need(list(ITEM, 1, 30)) });

export type InvoiceInfo = {
  id: string;
  flatId: string;
  occupantId: string | null;
  leaseId: string | null;
  invoiceNo: string;
  kind: string;
  period: string | null;
  issueDate: string;
  dueDate: string;
  graceDays: number;
  total: number;
  amountPaid: number;
  balance: number;
  status: string;
  cancelReason: string | null;
};
const toInvoice = (i: any): InvoiceInfo => {
  const t = paise(i.total), paid = paise(i.amountPaid);
  return { ...i, total: t, amountPaid: paid, balance: t - paid };
};
export async function invoice(orgId: string, invoiceId: string, sql: Sql = db, lock = false): Promise<InvoiceInfo> {
  const [i] = await sql`select * from invoices where id = ${invoiceId} and org_id = ${orgId} ${lock ? sql`for update` : sql``}`;
  return toInvoice(found(i, "Invoice"));
}
/** Unpaid invoices of a flat, oldest first (settlement, resident home). */
export async function openInvoices(orgId: string, flatId: string, sql: Sql = db): Promise<InvoiceInfo[]> {
  return (await sql`select * from invoices where org_id = ${orgId} and flat_id = ${flatId} and status in ('UNPAID','PARTIAL','OVERDUE')
    order by due_date, invoice_no`).map(toInvoice);
}

/** One invoice with its lines and the next number, in the caller's transaction. */
export async function save(sql: Sql, orgId: string, flatId: string, l: LeaseInfo | null, kind: string, period: string | null, due: string, lines: Line[],
  createdBy: string | null): Promise<string> {
  const issueDate = today(), sum = rupees(total(lines));
  const row = {
    orgId,
    flatId,
    kind,
    period,
    issueDate,
    dueDate: due,
    createdBy,
    invoiceNo: await nextNumber(sql, orgId, "INVOICE", issueDate),
    leaseId: l?.id ?? null,
    occupantId: l?.occupantId ?? null,
    graceDays: l?.graceDays ?? Math.min((await settings(orgId, sql)).graceDays, 30),
    subtotal: sum,
    total: sum,
  };
  const [i] = await sql`insert into invoices ${sql(row)} returning id`;
  const items = lines.map((x) => ({ orgId, invoiceId: i.id, ...x, rate: rupees(x.rate), amount: rupees(x.amount) }));
  await sql`insert into invoice_items ${sql(items)}`;
  await useAdvance(sql, orgId, l?.occupantId ?? null, createdBy);
  return i.id;
}

// --- monthly generation (P1-BILL-03, 04, 06, 11) ---------------------------------------------------
export type GenerateResult = { created: number; alreadyBilled: number; errors: string[] };
/** Organizations for the nightly job; each is one queue message, so a big run never meets a function's time limit. */
export const orgsToBill = () => activeOrgsWithFeature("AUTO_INVOICE");
/** Nightly job for one organization: this and next month, each lease from its own payment day minus the lead days. */
export async function generateFor(orgId: string): Promise<GenerateResult> {
  const { leadDays } = await settings(orgId), month = monthOf(today());
  const a = await generate(orgId, null, month, null, leadDays), b = await generate(orgId, null, addMonths(month, 1), null, leadDays);
  return { created: a.created + b.created, alreadyBilled: a.alreadyBilled + b.alreadyBilled, errors: [...a.errors, ...b.errors] };
}
/** One transaction per flat: a failing flat is reported and the others are billed. Running twice creates nothing new. */
async function generate(orgId: string, propertyId: string | null, period: string, createdBy: string | null, autoLeadDays: number | null) {
  const r: GenerateResult = { created: 0, alreadyBilled: 0, errors: [] };
  const leases = await activeLeases(orgId, period + "-01", endOfMonth(period), propertyId);
  const billed = new Set((await db`select flat_id from invoices where org_id = ${orgId} and period = ${period} and kind = 'MONTHLY'`).map((i) => i.flatId));
  for (const l of leases) {
    if (autoLeadDays !== null && today() < generationDate(period, l.dueDay, l.startDate, autoLeadDays)) continue;
    try {
      const made = !billed.has(l.flatId) && await billLease(orgId, l, period, createdBy);
      if (made) r.created++;
      else if (made === false) r.alreadyBilled++;
    } catch (e) {
      console.error(`Invoice generation failed org=${orgId} lease=${l.id} period=${period}`, e);
      r.errors.push(`Flat ${l.flatId}: ${e instanceof ApiException ? e.message : "could not be billed"}`);
    }
  }
  return r;
}
/**
 * One lease, one month: true = billed now, false = already billed, null = nothing to bill. The nightly job, "Generate now" and the
 * first bill of a new lease all come here, so a month is never billed twice (exists check + unique index invoices_monthly_uq).
 */
const billLease = (orgId: string, l: LeaseInfo, period: string, createdBy: string | null): Promise<boolean | null> =>
  tx(createdBy, async (sql) => {
    const flat = await flatInfo(orgId, l.flatId, sql);
    if ((await sql`select 1 from invoices where flat_id = ${l.flatId} and period = ${period} and kind = 'MONTHLY'`).length) return false;
    const rules = await sql`select charge_type, calc, rate, label, active_from, active_to from flat_charges
      where org_id = ${orgId} and flat_id = ${l.flatId} and deleted_at is null order by charge_type, created_at`;
    const lines = monthlyLines(period, l.dueDay, l.startDate, l.endDate, l.monthlyRent, flat.areaSqft, rules as unknown as Rule[]);
    if (!lines.length) return null;
    const due = dueFor(period, l.dueDay, l.startDate);
    await save(sql, orgId, l.flatId, l, "MONTHLY", period, due < today() ? today() : due, lines, createdBy);
    return true;
  }).catch((e) => refused(e, "invoices_monthly_uq") ? false : Promise.reject(e)); // a parallel run was first; our number was given back
/**
 * P1-BILL-03 first bill, after a new lease is saved: the months whose generation date has already passed (the nightly job's rule).
 * A failure is logged; the nightly job tries again.
 */
export async function billNewLease(orgId: string, leaseId: string, createdBy: string | null) {
  try {
    const l = await lease(orgId, leaseId), { leadDays } = await settings(orgId);
    for (const p of firstBillPeriods(today(), l.startDate, l.dueDay, leadDays)) await billLease(orgId, l, p, createdBy);
  } catch (e) {
    console.error(`First bill failed org=${orgId} lease=${leaseId}`, e);
  }
}

// --- charges (P1-BILL-01) ----------------------------------------------------------------------------
async function saveCharge(sql: Sql, t: Tenant, chargeId: string | null, r: Out<typeof CHARGE>): Promise<{ id: string; billedNow: string[] }> {
  const flat = await flatInfo(t.orgId, r.flatId, sql);
  if (chargeId) {
    const [c] = await sql`select flat_id from flat_charges where id = ${chargeId} and org_id = ${t.orgId} and deleted_at is null for update`;
    if (found(c, "Charge").flatId !== r.flatId) notFound("Charge");
  }
  if (r.activeTo && r.activeTo < r.activeFrom) invalid("End date must be after the start date", "activeTo");
  const c: Rule = { chargeType: r.chargeType, calc: r.calc, rate: rupees(paise(r.rate)), label: trim(r.label), activeFrom: r.activeFrom, activeTo: r.activeTo };
  if (chargeId) {
    await sql`update flat_charges set ${sql(c)} where id = ${chargeId}`;
    return { id: chargeId, billedNow: [] };
  }
  const [n] = await sql`insert into flat_charges ${sql({ orgId: t.orgId, flatId: r.flatId, ...c })} returning id`;
  return { id: n.id, billedNow: await billMonthsAlreadyBilled(sql, t, flat, c) };
}
/**
 * ADR-040: a new monthly charge whose months already have their rent bill (issued bills are never edited) gets its own bill for each of
 * those months now, full amount. Later months carry it as a line of the rent bill.
 */
async function billMonthsAlreadyBilled(sql: Sql, t: Tenant, flat: { id: string; areaSqft: string | null }, c: Rule): Promise<string[]> {
  const l = await activeLease(t.orgId, flat.id, sql);
  if (!l) return [];
  const billed: string[] = [];
  for (const rent of await monthlyFrom(sql, t.orgId, flat.id, monthOf(c.activeFrom))) {
    const p = rent.period!;
    if (rent.status === "CANCELLED" || rent.leaseId !== l.id || (c.activeTo !== null && c.activeTo < p + "-01")) continue;
    const line = chargeLine(c, flat.areaSqft, monthName(p));
    if (!line || line.amount <= 0) continue;
    await save(sql, t.orgId, flat.id, l, "ADHOC", p, rent.dueDate < today() ? today() : rent.dueDate, [line], t.userId);
    billed.push(p);
  }
  return billed;
}
const monthlyFrom = async (sql: Sql, orgId: string, flatId: string, period: string): Promise<InvoiceInfo[]> =>
  (await sql`select * from invoices where org_id = ${orgId} and flat_id = ${flatId} and kind = 'MONTHLY' and period >= ${period}
    order by period for update`).map(toInvoice);

// --- cancel (P1-BILL-10), move-out (P1-OCC-06) ---------------------------------------------------------
export const cancelRow = (sql: Sql, invoiceId: string, reason: string) =>
  sql`update invoices set status = 'CANCELLED', cancel_reason = ${reason.trim()}, cancelled_at = now() where id = ${invoiceId}`;
/** ADR-040: issued bills stay as they are; unpaid monthly bills for months after the move-out month are cancelled. */
export async function closeAfterMoveOut(sql: Sql, orgId: string, flatId: string, endedOn: string) {
  for (const paid of await monthlyFrom(sql, orgId, flatId, addMonths(monthOf(endedOn), 1))) {
    const i = await giveBackAdvance(sql, orgId, paid, null);
    if (i.amountPaid === 0 && i.status !== "CANCELLED") await cancelRow(sql, i.id, "Moved out on " + dmy(endedOn));
  }
}

// --- for payments ----------------------------------------------------------------------------------------
async function setPaid(sql: Sql, i: InvoiceInfo, paid: number): Promise<InvoiceInfo> {
  const status = i.status === "CANCELLED" ? i.status : invoiceStatus(i.total, paid, i.dueDate, i.graceDays, today());
  await sql`update invoices set amount_paid = ${rupees(paid)}, status = ${status} where id = ${i.id}`;
  return { ...i, amountPaid: paid, balance: i.total - paid, status };
}
/** Adds a payment: row lock, amount ≤ balance (P1-PAY AC), new status. Joins the caller's transaction. */
export async function applyPayment(sql: Sql, orgId: string, invoiceId: string, amount: number): Promise<InvoiceInfo> {
  const i = await invoice(orgId, invoiceId, sql, true);
  if (i.status === "CANCELLED") fail(409, "INVOICE_NOT_PAYABLE", "This invoice is cancelled");
  if (i.status === "PAID") fail(409, "INVOICE_NOT_PAYABLE", "This invoice is already paid");
  const b = inr(i.balance);
  if (amount > i.balance) fail(400, "AMOUNT_EXCEEDS_DUE", `Payment is more than the balance (${b}). Enter ${b} or less.`, "amount");
  return await setPaid(sql, i, i.amountPaid + amount);
}
/** Takes a reversed payment off the invoice (P1-PAY-08). */
export async function unapplyPayment(sql: Sql, orgId: string, invoiceId: string, amount: number): Promise<InvoiceInfo> {
  const i = await invoice(orgId, invoiceId, sql, true);
  return await setPaid(sql, i, Math.max(i.amountPaid - amount, 0));
}

// --- advance rent (P1-PAY-11) ------------------------------------------------------------------------------
/** One at a time for each tenant, taken before any bill is locked: a bill and an advance saved at the same moment always see each other. */
export const lockAdvance = async (sql: Sql, occupantId: string | null) =>
  void (occupantId && await sql`select pg_advisory_xact_lock(hashtextextended(${"advance:" + occupantId}, 0))`);
/** The bill, locked in the order that `useAdvance` needs. */
export async function lockBill(sql: Sql, orgId: string, invoiceId: string): Promise<InvoiceInfo> {
  await lockAdvance(sql, (await invoice(orgId, invoiceId, sql)).occupantId);
  return await invoice(orgId, invoiceId, sql, true);
}
/**
 * Pays this tenant's open bills from the advance that is left: `first`, then the oldest. Called whenever a bill is made or opens again,
 * or an advance comes in. Each use is an INVOICE row with mode ADVANCE, without a receipt: the money was received (and counted) earlier.
 */
export async function useAdvance(sql: Sql, orgId: string, occupantId: string | null, createdBy: string | null, first: string | null = null) {
  if (!occupantId) return;
  await lockAdvance(sql, occupantId);
  const have = (await sql`select id, paid_at, left_amount from v_advance where org_id = ${orgId} and occupant_id = ${occupantId} and left_amount > 0 order by paid_at, id`)
    .map((a) => ({ id: a.id as string, paidAt: a.paidAt as Date, left: paise(a.leftAmount) }));
  if (!have.length) return;
  const open = await sql`select id, issue_date, flat_id from invoices where org_id = ${orgId} and occupant_id = ${occupantId} and status in ('UNPAID','PARTIAL','OVERDUE')
    order by (id = ${first}::uuid) desc nulls last, due_date, invoice_no`;
  for (const i of open) {
    let balance = (await invoice(orgId, i.id, sql, true)).balance;
    for (const a of have) {
      const take = Math.min(a.left, balance);
      if (take <= 0) continue;
      await applyPayment(sql, orgId, i.id, take);
      // paid on the day the money was there: the day it was given, or the day of a later bill
      const made = istInstant(i.issueDate), paidAt = new Date(Math.max(+a.paidAt, Math.min(+made, +clock.now())));
      await sql`insert into payments ${sql({ orgId, createdBy, type: "INVOICE", mode: "ADVANCE", amount: rupees(take), invoiceId: i.id, flatId: i.flatId, occupantId, advanceId: a.id, paidAt })}`;
      a.left -= take;
      balance -= take;
    }
  }
}
/** Takes uses of an advance off their bills (a REVERSAL row each), so the money is free again. */
export async function undoUses(sql: Sql, orgId: string, by: { invoiceId: string } | { advanceId: string }, createdBy: string | null) {
  const which = "invoiceId" in by ? sql`u.invoice_id = ${by.invoiceId}` : sql`u.advance_id = ${by.advanceId}`;
  const uses = await sql`select u.* from payments u where u.org_id = ${orgId} and ${which} and u.type = 'INVOICE' and u.mode = 'ADVANCE'
    and not exists (select 1 from payments r where r.reverses_payment_id = u.id)`;
  for (const { id, amount, invoiceId, flatId, occupantId, advanceId } of uses) {
    await unapplyPayment(sql, orgId, invoiceId, paise(amount));
    await sql`insert into payments ${sql({ orgId, createdBy, type: "REVERSAL", mode: "ADVANCE", amount, invoiceId, flatId, occupantId, advanceId, reversesPaymentId: id, paidAt: clock.now() })}`;
  }
}
/** Before a bill is cancelled: what the advance paid of it goes back to the advance. */
export async function giveBackAdvance(sql: Sql, orgId: string, i: InvoiceInfo, createdBy: string | null): Promise<InvoiceInfo> {
  await undoUses(sql, orgId, { invoiceId: i.id }, createdBy);
  return await invoice(orgId, i.id, sql, true);
}

// --- PDF (P1-BILL-09) --------------------------------------------------------------------------------------
export type Bill = {
  from: string; no: string; who: string; flat: string; forWhat: string; issued: string; due: string; status: string;
  total: number; paid: number; balance: number; lines: string[][]; link: string | null; upi: string | null; bank: string | null; cancelReason: string | null;
};
const monthWord = (period: string) => dmy(period + "-01").slice(3);
/** The page itself, apart from the database, so it can be looked at with made-up data. */
export function billPage(p: Pdf, b: Bill) {
  const off = b.status === "CANCELLED", owes = !off && b.balance > 0;
  const [tone, state]: [Tone, string] = off ? ["off", "CANCELLED"] : !owes ? ["paid", "PAID"] : b.status === "OVERDUE" ? ["late", "OVERDUE"] : ["due", b.paid > 0 ? "PARTLY PAID" : "TO PAY"];
  p.letterhead(b.from, "INVOICE", b.no)
    .facts3([["Billed to", [b.who, "Flat " + b.flat]], ["Bill for", [b.forWhat, "Made on " + b.issued]], ["Pay by", [b.due]]])
    .hero(owes ? "Amount to pay" : off ? "This bill is cancelled" : "Fully paid", rs(owes ? b.balance : b.total), off ? b.cancelReason ?? "" : owes ? (tone === "late" ? `Was due on ${b.due}. Please pay now.` : "Please pay by " + b.due) : "Nothing left to pay. Thank you!", tone, state)
    .table(["Item", "Qty", "Rate", "Amount"], b.lines, [6, 1, 2, 2], [1, 2, 3])
    .totals([["Total", rs(b.total)], ["Paid", rs(b.paid)], ["Balance due", rs(off ? 0 : b.balance)]]);
  // the QR code opens any UPI app with the owner's UPI ID, the amount and the bill number filled in
  const upi = b.upi && `upi://pay?pa=${encodeURIComponent(b.upi)}&pn=${encodeURIComponent(b.from)}&am=${rupees(b.balance)}&cu=INR&tn=${encodeURIComponent(b.no)}`;
  const ways = [b.upi && "UPI ID: " + b.upi, b.link && "Pay online: " + b.link, b.bank && "Bank: " + b.bank].filter(Boolean) as string[];
  if (owes && ways.length) p.pay(upi ? qrOf(upi) : null, upi ? "Scan with any UPI app to pay" : "How to pay", upi ? ["GPay, PhonePe, Paytm or BHIM. The amount is already filled in.", ...ways] : ways);
  p.footer("Thank you for staying with us!");
}
export async function invoicePdf(orgId: string, invoiceId: string): Promise<Response> {
  const i = await invoice(orgId, invoiceId);
  const [s, b, flat, who, items, links] = await Promise.all([
    settings(orgId),
    brand(orgId),
    flatInfo(orgId, i.flatId),
    i.occupantId ? occupantInfo(orgId, i.occupantId).then((o) => o.name) : "—",
    db`select charge_type, description, qty, rate, amount from invoice_items where invoice_id = ${i.id} order by charge_type, description`,
    db`select short_url from payment_links where invoice_id = ${i.id} and status = 'CREATED' order by created_at desc limit 1`,
  ]);
  const pdf = await buildPdf((p) => billPage(p, {
    from: b.name, no: i.invoiceNo, who, flat: flat.label, forWhat: i.period ? monthWord(i.period) : i.kind === "FINAL" ? "Final bill" : items.length && items.every((x) => x.chargeType === "ELECTRICITY") ? "Light bill" : "Other charges", issued: dmy(i.issueDate), due: dmy(i.dueDate), status: i.status,
    total: i.total, paid: i.amountPaid, balance: i.balance, lines: items.map((x) => [x.description, plain(x.qty), rs(paise(x.rate)), rs(paise(x.amount))]),
    link: links[0]?.shortUrl ?? null, upi: s.upiId, bank: s.bankDetails ? Object.values(s.bankDetails).filter(Boolean).join(" · ") : null, cancelReason: i.cancelReason,
  }), await logoBytes(b, orgId));
  return pdfResponse(pdf, i.invoiceNo);
}

export function billingRoutes(app: Hono<Env>) {
  app.post("/charges", async (c) => {
    const t = admin(c), r = await body(c, CHARGE);
    return c.json(await tx(t.userId, (sql) => saveCharge(sql, t, null, r)), 201); // billedNow = months billed at once
  });
  app.put("/charges/:id", async (c) => {
    const t = admin(c), r = await body(c, CHARGE);
    await tx(t.userId, (sql) => saveCharge(sql, t, id(c), r));
    return none(c);
  });
  app.delete("/charges/:id", async (c) => {
    const t = admin(c);
    const r = await tx(t.userId, (sql) => sql`update flat_charges set deleted_at = now() where id = ${id(c)} and org_id = ${t.orgId} and deleted_at is null`);
    if (!r.count) notFound("Charge");
    return none(c);
  });
  app.post("/invoices/generate", async (c) => {
    const t = admin(c), r = await body(c, obj({ propertyId: uuid, period: need(PERIOD) }));
    if (r.propertyId) await requireProperty(t.orgId, r.propertyId);
    return c.json(await generate(t.orgId, r.propertyId, r.period, t.userId, null));
  });
  app.post("/invoices", async (c) => {
    const t = admin(c), r = await body(c, ADHOC);
    const invoiceId = await tx(t.userId, async (sql) => {
      await flatInfo(t.orgId, r.flatId, sql);
      if (r.dueDate < today()) invalid("Due date cannot be in the past", "dueDate");
      const lines = r.items.map((i) => manualLine(i.chargeType, i.description, i.qty, i.rate));
      return await save(sql, t.orgId, r.flatId, await activeLease(t.orgId, r.flatId, sql), "ADHOC", r.period, r.dueDate, lines, t.userId);
    });
    return c.json({ id: invoiceId }, 201);
  });
  app.post("/invoices/:id/cancel", async (c) => {
    const t = admin(c), r = await body(c, obj({ reason: text({ min: 3, max: 300 }) }));
    await tx(t.userId, async (sql) => {
      const bill = await lockBill(sql, t.orgId, id(c));
      if (bill.status === "CANCELLED") fail(409, "ALREADY_CANCELLED", "This invoice is already cancelled");
      const i = await giveBackAdvance(sql, t.orgId, bill, t.userId);
      if (i.amountPaid > 0) fail(409, "INVOICE_HAS_PAYMENTS", "This invoice has payments. Reverse them first, then cancel.");
      await cancelRow(sql, i.id, r.reason);
      await useAdvance(sql, t.orgId, i.occupantId, t.userId);
    });
    return none(c);
  });
  app.get("/invoices/:id/pdf", (c) => invoicePdf(admin(c).orgId, id(c)));
}
