// Port of payment/PaymentService + PaymentController (P1-PAY-01..03, 05..08, P1-OCC-06): offline and online payments, deposits,
// reversals, move-out, receipts. Every money change: one transaction, bill/deposit row locked, amount checked, idempotent. Paise inside.
import type { Hono } from "npm:hono@4.13.27";
import { applyPayment, closeAfterMoveOut, invoice, openInvoices, unapplyPayment } from "./billing.ts";
import { clock, dmy, istDate, istInstant, today } from "./dates.ts";
import { db, type Sql, tx } from "./db.ts";
import { admin, body, type C, type Env, fail, found, id, invalid, notFound, pdfResponse, type Tenant, trim } from "./http.ts";
import { closeInvites } from "./invite.ts";
import { inr, num, paise, rs, rupees } from "./money.ts";
import { receiptSms } from "./notice.ts";
import {
  depositOfLease,
  depositReceived,
  depositReceivedReversed,
  depositRefunded,
  endLease,
  lease,
  occupantInfo,
  settleDeposit,
  totalDeductions,
} from "./occupant.ts";
import { buildPdf } from "./pdf.ts";
import { brand, logoBytes, nextNumber } from "./platform.ts";
import { flatInfo } from "./property.ts";
import { date, dec, need, obj, oneOf, type Out, str, text, uuid } from "./valid.ts";

const MODE = need(oneOf("CASH|UPI|CHEQUE|BANK"));
const PAYMENT = obj({
  invoiceId: uuid,
  amount: need(dec(0.01, 100_000_000)),
  mode: MODE,
  reference: str({ max: 80 }),
  paidOn: date(),
  note: str({ max: 300 }),
});
export type PaymentRequest = Out<typeof PAYMENT>;
/** As the apps get it (amount in rupees). */
export type PaymentInfo = { id: string; type: string; amount: number; mode: string; receiptNo: string | null; invoiceId: string | null; flatId: string | null };
const info = (p: any): PaymentInfo => ({
  id: p.id,
  type: p.type,
  amount: num(paise(p.amount)),
  mode: p.mode,
  receiptNo: p.receiptNo,
  invoiceId: p.invoiceId,
  flatId: p.flatId,
});

type NewPayment = {
  type: string;
  amount: number;
  mode: string;
  flatId: string;
  occupantId: string | null;
  invoiceId?: string;
  depositId?: string;
  reference?: string | null;
  note?: string | null;
  paidAt?: Date;
  source?: string;
  gatewayPaymentId?: string;
  idempotencyKey?: string | null;
};
/** The row with the next receipt number of the payment date's year. */
async function save(sql: Sql, orgId: string, createdBy: string | null, p: NewPayment): Promise<PaymentInfo> {
  const paidAt = p.paidAt ?? clock.now(), receiptNo = await nextNumber(sql, orgId, "RECEIPT", istDate(paidAt));
  const [r] = await sql`insert into payments ${sql({ orgId, createdBy, ...p, paidAt, receiptNo, amount: rupees(p.amount) })} returning *`;
  return info(r);
}

// --- offline (P1-PAY-01..03, 07) -----------------------------------------------------------------------
function given(r: PaymentRequest, key: string | null) {
  if (r.paidOn && r.paidOn > today()) invalid("Payment date cannot be in the future", "paidOn");
  const paidAt = r.paidOn && r.paidOn !== today() ? istInstant(r.paidOn, "12:00") : clock.now();
  return { amount: paise(r.amount), mode: r.mode, reference: trim(r.reference), note: trim(r.note), paidAt, idempotencyKey: key };
}
/** Offline payment for a bill, in the caller's transaction; the caller sends the receipt SMS after the commit. Part payments allowed. */
export async function payInvoice(sql: Sql, t: Tenant, r: PaymentRequest, key: string | null): Promise<PaymentInfo> {
  const g = given(r, key), i = await applyPayment(sql, t.orgId, r.invoiceId!, g.amount);
  return await save(sql, t.orgId, t.userId, { ...g, type: "INVOICE", invoiceId: i.id, flatId: i.flatId, occupantId: i.occupantId });
}
export async function payDeposit(sql: Sql, t: Tenant, leaseId: string, r: PaymentRequest, key: string | null): Promise<PaymentInfo> {
  const g = given(r, key), l = await lease(t.orgId, leaseId, sql), d = await depositOfLease(t.orgId, leaseId, sql);
  await depositReceived(sql, t.orgId, d.id, g.amount);
  return await save(sql, t.orgId, t.userId, { ...g, type: "DEPOSIT", depositId: d.id, flatId: l.flatId, occupantId: l.occupantId });
}
/** The same Idempotency-Key returns the first payment (`fresh` is false then). The lock makes a double click wait for the first one. */
const idempotent = (t: Tenant, key: string | null, create: (sql: Sql) => Promise<PaymentInfo>) =>
  tx(t.userId, async (sql) => {
    if (key) {
      await sql`select pg_advisory_xact_lock(hashtextextended(${t.orgId + key}, 0))`;
      const [p] = await sql`select * from payments where org_id = ${t.orgId} and idempotency_key = ${key}`;
      if (p) return { paid: info(p), fresh: false };
    }
    return { paid: await create(sql), fresh: true };
  });
const idemKey = (c: C) => str({ max: 100 })(c.req.header("Idempotency-Key") || null, "Idempotency-Key");

/** P1-PAY-08: a wrongly recorded offline payment gets a REVERSAL row; nothing is deleted. */
const reverse = (t: Tenant, paymentId: string, reason: string): Promise<PaymentInfo> =>
  tx(t.userId, async (sql) => {
    const [p] = await sql`select * from payments where id = ${paymentId} and org_id = ${t.orgId} for update`;
    if (found(p, "Payment").source !== "MANUAL" || !["INVOICE", "DEPOSIT"].includes(p.type) || p.mode === "DEPOSIT") {
      fail(409, "NOT_REVERSIBLE", "Only offline rent or deposit payments can be reversed");
    }
    if (await isReversed(paymentId, sql)) fail(409, "ALREADY_REVERSED", "This payment is already reversed");
    if (p.invoiceId) await unapplyPayment(sql, t.orgId, p.invoiceId, paise(p.amount));
    else await depositReceivedReversed(sql, t.orgId, p.depositId, paise(p.amount));
    const { orgId, amount, mode, invoiceId, depositId, flatId, occupantId } = p;
    const row = { orgId, amount, mode, invoiceId, depositId, flatId, occupantId, type: "REVERSAL", createdBy: t.userId, reversesPaymentId: p.id };
    return info((await sql`insert into payments ${sql({ ...row, note: reason.trim(), reference: p.receiptNo, paidAt: clock.now() })} returning *`)[0]);
  });
const isReversed = async (paymentId: string, sql: Sql = db) => (await sql`select 1 from payments where reverses_payment_id = ${paymentId}`).length > 0;

// --- move-out settlement (P1-OCC-06) ---------------------------------------------------------------------
/**
 * End date → unpaid bills of later months cancelled (ADR-040) → the deposit pays this tenant's dues, oldest first → deductions kept →
 * the rest refunded. Deposit held = dues paid + deductions + refund, so the settlement balances to ₹0.00.
 */
const moveOut = (t: Tenant, leaseId: string, endDate: string, refundMode: string) =>
  tx(t.userId, async (sql) => {
    const { lease: l, gone } = await endLease(sql, t.orgId, leaseId, endDate);
    await closeInvites(sql, t.orgId, gone);
    await closeAfterMoveOut(sql, t.orgId, l.flatId, endDate);
    const d = await depositOfLease(t.orgId, leaseId, sql), held = d.received - d.refunded, kept = totalDeductions(d);
    if (kept > held) {
      fail(400, "DEDUCTIONS_EXCEED_DEPOSIT", `Deductions (${inr(kept)}) are more than the deposit held (${inr(held)})`);
    }
    // only this tenant's bills: an earlier tenant's dues of the same flat are never paid from this deposit
    const own = (await openInvoices(t.orgId, l.flatId, sql)).filter((i) => i.occupantId === l.occupantId);
    const who = { flatId: l.flatId, occupantId: l.occupantId, depositId: d.id };
    let paid = 0;
    for (const { invoiceId, take } of allocate(own, held - kept)) {
      await applyPayment(sql, t.orgId, invoiceId, take);
      await save(sql, t.orgId, t.userId, { ...who, type: "INVOICE", invoiceId, amount: take, mode: "DEPOSIT", note: "Paid from deposit at move-out" });
      paid += take;
    }
    const refund = held - kept - paid, duesLeft = own.reduce((s, i) => s + i.balance, 0) - paid;
    if (refund > 0) {
      await depositRefunded(sql, t.orgId, d.id, refund);
      await save(sql, t.orgId, t.userId, { ...who, type: "REFUND", amount: refund, mode: refundMode, note: "Deposit refund at move-out" });
    }
    await settleDeposit(sql, t.orgId, d.id);
    const deductions = d.deductions.map((x) => ({ label: x.label, amount: num(x.amount) }));
    return { leaseId, depositHeld: num(held), deductions, duesPaidFromDeposit: num(paid), refund: num(refund), duesLeft: num(duesLeft) };
  });

async function settlementPdf(orgId: string, leaseId: string): Promise<Response> {
  const l = await lease(orgId, leaseId);
  if (l.status !== "ENDED") fail(409, "LEASE_NOT_ENDED", "Move the occupant out first");
  const d = await depositOfLease(orgId, leaseId);
  const [flat, who, b, [sums]] = await Promise.all([
    flatInfo(orgId, l.flatId),
    occupantInfo(orgId, l.occupantId),
    brand(orgId),
    db`select coalesce(sum(amount) filter (where type = 'INVOICE' and mode = 'DEPOSIT'), 0) as dues, coalesce(sum(amount) filter (where type = 'REFUND'), 0) as refund
      from payments where deposit_id = ${d.id}`,
  ]);
  const dues = paise(sums.dues), refund = paise(sums.refund);
  return pdfResponse(await buildPdf((p) => {
    p.title(b.name).small("Deposit settlement");
    p.facts([["Flat", flat.label], ["Occupant", who.name], ["Lease", dmy(l.startDate) + " – " + dmy(l.endedOn)]]);
    p.table(["", "Amount"], [
      ["Deposit received", rs(d.received)],
      ...d.deductions.map((x) => ["Deduction: " + x.label, "- " + rs(x.amount)]),
      ["Dues paid from deposit", "- " + rs(dues)],
      ["Refund to occupant", "- " + rs(refund)],
      ["=Balance", rs(d.received - totalDeductions(d) - dues - refund)],
    ], [4, 2], [1]);
  }, await logoBytes(b, orgId)), "settlement");
}

// --- receipts ------------------------------------------------------------------------------------------------
/** The organization's name and logo, loaded once when many receipts are made. */
export async function letterhead(orgId: string) {
  const b = await brand(orgId);
  return { name: b.name, logo: await logoBytes(b, orgId) };
}
const MODES: Record<string, string> = { CASH: "Cash", UPI: "UPI", CHEQUE: "Cheque", BANK: "Bank transfer", DEPOSIT: "Security deposit", ONLINE: "Online" };
/** Built on request, so it is ready as soon as the payment is saved. */
export async function receiptPdf(orgId: string, paymentId: string, head?: Awaited<ReturnType<typeof letterhead>>) {
  const p = found((await db`select * from payments where id = ${paymentId} and org_id = ${orgId}`)[0], "Payment");
  if (!p.receiptNo) notFound("Receipt");
  const [h, flat, payer, reversed, what] = await Promise.all([
    head ?? letterhead(orgId),
    p.flatId ? flatInfo(orgId, p.flatId).then((f) => f.label) : "—",
    p.occupantId ? occupantInfo(orgId, p.occupantId).then((o) => o.name) : "—",
    isReversed(p.id),
    p.type === "DEPOSIT" ? "Security deposit" : p.type === "REFUND" ? "Deposit refund (paid to the occupant)"
      : invoice(orgId, p.invoiceId).then((i) => "Invoice " + i.invoiceNo),
  ]);
  const bytes = await buildPdf((pdf) => {
    const refund = p.type === "REFUND", day = dmy(istDate(p.paidAt));
    pdf.letterhead(h.name, "RECEIPT", p.receiptNo)
      .facts3([[refund ? "Paid to" : "Received from", [payer, "Flat " + flat]], ["For", [what]], ["Date", [day]]])
      .hero(reversed ? "This payment was reversed" : refund ? "Amount paid back" : "Amount received", rs(paise(p.amount)), "on " + day, reversed ? "off" : "paid", reversed ? "REVERSED" : refund ? "REFUNDED" : "PAID")
      .table(["Details", ""], [["Paid by", MODES[p.mode] ?? p.mode], ...(p.reference ? [["Reference", p.reference]] : []), ["Receipt number", p.receiptNo], ["For", what]], [1, 2])
      .footer("Thank you for your payment!");
  }, h.logo);
  return { name: p.receiptNo as string, bytes };
}

// --- online payments (Razorpay) --------------------------------------------------------------------------------
/** The oldest bill first: each takes its balance or what is left. Bills come ordered by due date. */
export function allocate(open: { id: string; balance: number }[], amount: number) {
  const out: { invoiceId: string; take: number }[] = [];
  for (const i of open) {
    const take = Math.min(i.balance, amount);
    if (take <= 0) break;
    out.push({ invoiceId: i.id, take });
    amount -= take;
  }
  return out;
}
/**
 * Once per Razorpay payment id: a webhook retry, the app's verify call and the nightly check all get the rows made the first time.
 * The lock makes a call that comes at the same moment wait, instead of failing with "already paid".
 */
async function once(orgId: string, gatewayId: string, create: (sql: Sql) => Promise<PaymentInfo[]>): Promise<PaymentInfo[]> {
  const r = await tx(null, async (sql) => {
    await sql`select pg_advisory_xact_lock(hashtextextended(${gatewayId}, 0))`;
    const rows = await sql`select * from payments where org_id = ${orgId} and gateway_payment_id = ${gatewayId} order by receipt_no`;
    return rows.length ? { paid: rows.map(info), fresh: false } : { paid: await create(sql), fresh: true };
  });
  if (r.fresh) for (const p of r.paid) await receiptSms(orgId, p);
  return r.paid;
}
const online = (gatewayId: string) => ({ mode: "ONLINE", source: "RAZORPAY", gatewayPaymentId: gatewayId, reference: gatewayId });
async function saveOnline(sql: Sql, orgId: string, invoiceId: string, amount: number, gatewayId: string) {
  const i = await applyPayment(sql, orgId, invoiceId, amount);
  return await save(sql, orgId, null, { ...online(gatewayId), type: "INVOICE", invoiceId, amount, flatId: i.flatId, occupantId: i.occupantId });
}
export const recordOnline = (orgId: string, invoiceId: string, amount: number, gatewayId: string) =>
  once(orgId, gatewayId, async (sql) => [await saveOnline(sql, orgId, invoiceId, amount, gatewayId)]);
/** P2-RBL-01 pay all dues: spread over the tenant's open bills, one receipt per bill. Money left over is logged for the owner to refund. */
export const recordOnlineDues = (orgId: string, flatId: string, occupantId: string, amount: number, gatewayId: string) =>
  once(orgId, gatewayId, async (sql) => {
    const own = (await openInvoices(orgId, flatId, sql)).filter((i) => i.occupantId === occupantId), out: PaymentInfo[] = [];
    let left = amount;
    for (const a of allocate(own, amount)) {
      out.push(await saveOnline(sql, orgId, a.invoiceId, a.take, gatewayId));
      left -= a.take;
    }
    if (left > 0) console.error(`Online payment ${gatewayId}: ${inr(left)} more than the open bills of flat ${flatId}; refund it`);
    return out;
  });
export const recordOnlineDeposit = (orgId: string, depositId: string, leaseId: string, amount: number, gatewayId: string) =>
  once(orgId, gatewayId, async (sql) => {
    const l = await lease(orgId, leaseId, sql), d = await depositOfLease(orgId, leaseId, sql);
    if (d.id !== depositId) notFound("Deposit");
    await depositReceived(sql, orgId, depositId, amount);
    return [await save(sql, orgId, null, { ...online(gatewayId), type: "DEPOSIT", depositId, amount, flatId: l.flatId, occupantId: l.occupantId })];
  });

export function paymentRoutes(app: Hono<Env>) {
  app.post("/payments", async (c) => {
    const t = admin(c), r = await body(c, PAYMENT), key = idemKey(c);
    if (!r.invoiceId) invalid("Choose an invoice", "invoiceId");
    const { paid, fresh } = await idempotent(t, key, (sql) => payInvoice(sql, t, r, key));
    if (fresh) await receiptSms(t.orgId, paid);
    return c.json(paid, 201);
  });
  app.post("/leases/:id/deposit-payments", async (c) => {
    const t = admin(c), r = await body(c, PAYMENT), key = idemKey(c), leaseId = id(c);
    return c.json((await idempotent(t, key, (sql) => payDeposit(sql, t, leaseId, r, key))).paid, 201);
  });
  app.post("/payments/:id/reverse", async (c) => {
    const t = admin(c), r = await body(c, obj({ reason: text({ min: 3, max: 300 }) }));
    return c.json(await reverse(t, id(c), r.reason), 201);
  });
  app.get("/payments/:id/receipt", async (c) => {
    const r = await receiptPdf(admin(c).orgId, id(c));
    return pdfResponse(r.bytes, r.name);
  });
  app.post("/leases/:id/move-out", async (c) => {
    const t = admin(c), r = await body(c, obj({ endDate: need(date()), refundMode: MODE }));
    return c.json(await moveOut(t, id(c), r.endDate, r.refundMode));
  });
  app.get("/leases/:id/settlement", (c) => settlementPdf(admin(c).orgId, id(c)));
}
