// Port of billing/: charges and invoices (P1-BILL-01, 03..11, ADR-040). Money rules are in calc.ts;
// this module adds numbering, idempotency, locking and transactions. Amounts in its types are whole paise.
import type { Hono } from "npm:hono@4.13.27";
import { chargeLine, dueFor, firstBillPeriods, generationDate, invoiceStatus, type Line, manualLine, monthlyLines, plain, type Rule, total } from "./calc.ts";
import { addMonths, dmy, endOfMonth, monthName, monthOf, today } from "./dates.ts";
import { db, refused, type Sql, tx } from "./db.ts";
import { admin, ApiException, body, type Env, fail, found, id, invalid, none, notFound, pdfResponse, type Tenant, trim } from "./http.ts";
import { inr, paise, rs, rupees } from "./money.ts";
import { activeLease, activeLeases, lease, type LeaseInfo, occupantInfo } from "./occupant.ts";
import { buildPdf } from "./pdf.ts";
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
  for (const i of await monthlyFrom(sql, orgId, flatId, addMonths(monthOf(endedOn), 1))) {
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

// --- PDF (P1-BILL-09) --------------------------------------------------------------------------------------
export async function invoicePdf(orgId: string, invoiceId: string): Promise<Response> {
  const i = await invoice(orgId, invoiceId);
  const [s, b, flat, who, items, links] = await Promise.all([
    settings(orgId),
    brand(orgId),
    flatInfo(orgId, i.flatId),
    i.occupantId ? occupantInfo(orgId, i.occupantId).then((o) => o.name) : "—",
    db`select description, qty, rate, amount from invoice_items where invoice_id = ${i.id} order by charge_type, description`,
    db`select short_url from payment_links where invoice_id = ${i.id} and status = 'CREATED' order by created_at desc limit 1`,
  ]);
  const cancelled = i.status === "CANCELLED";
  const pdf = await buildPdf((p) => {
    p.title(b.name).small("Invoice " + i.invoiceNo + (cancelled ? "  ·  CANCELLED" : ""));
    p.facts([["Flat", flat.label], ["Billed to", who], ["Issue date", dmy(i.issueDate)], ["Due date", dmy(i.dueDate)], ["Status", i.status]]);
    p.table(["Item", "Qty", "Rate", "Amount"], [
      ...items.map((x) => [x.description, plain(x.qty), rs(paise(x.rate)), rs(paise(x.amount))]),
      ["=Total", "", "", rs(i.total)],
      ["Paid", "", "", rs(i.amountPaid)],
      ["=Balance due", "", "", rs(i.balance)],
    ], [6, 1, 2, 2], [2, 3]);
    p.heading("How to pay");
    if (links[0]) p.text("Pay online: " + links[0].shortUrl);
    if (s.upiId) p.text("UPI: " + s.upiId);
    if (s.bankDetails) p.text("Bank: " + Object.values(s.bankDetails).join(" · "));
    if (cancelled) p.small("Cancelled: " + i.cancelReason);
  }, await logoBytes(b, orgId));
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
      const i = await invoice(t.orgId, id(c), sql, true);
      if (i.status === "CANCELLED") fail(409, "ALREADY_CANCELLED", "This invoice is already cancelled");
      if (i.amountPaid > 0) fail(409, "INVOICE_HAS_PAYMENTS", "This invoice has payments. Reverse them first, then cancel.");
      await cancelRow(sql, i.id, r.reason);
    });
    return none(c);
  });
  app.get("/invoices/:id/pdf", (c) => invoicePdf(admin(c).orgId, id(c)));
}
