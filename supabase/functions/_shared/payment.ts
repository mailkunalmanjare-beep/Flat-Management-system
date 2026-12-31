// Port of payment/PaymentService + PaymentController (P1-PAY-01..03, 05..08, P1-OCC-06): offline and online payments, deposits,
// reversals, move-out, receipts. Every money change: one transaction, bill/deposit row locked, amount checked, idempotent. Paise inside.
import type { Hono } from "npm:hono@4.13.27";
import { applyPayment, closeAfterMoveOut, invoice, lockAdvance, lockBill, openInvoices, undoUses, unapplyPayment, useAdvance } from "./billing.ts";
import { clock, dmy, istDate, istInstant, today } from "./dates.ts";
import { db, type Sql, tx } from "./db.ts";
import { admin, body, type C, type Env, fail, found, id, invalid, notFound, pdfResponse, type Tenant, trim } from "./http.ts";
import { closeInvites } from "./invite.ts";
import { inr, num, paise, rs, rupees } from "./money.ts";
import { receiptSms } from "./notice.ts";
import {
  activeLease,
  depositOfLease,
  depositReceived,
  depositReceivedReversed,
  depositRefunded,
  endLease,
  lease,
  type LeaseInfo,
  occupantInfo,
  settleDeposit,
  totalDeductions,
} from "./occupant.ts";
import { buildPdf } from "./pdf.ts";
import { brand, logoBytes, nextNumber } from "./platform.ts";
import { flatInfo } from "./property.ts";
import { bool, date, dec, need, obj, oneOf, type Out, str, text, uuid } from "./valid.ts";

const MODE = need(oneOf("CASH|UPI|CHEQUE|BANK"));
const PAYMENT = obj({
  invoiceId: uuid,
  amount: need(dec(0.01, 100_000_000)),
  mode: MODE,
  reference: str({ max: 80 }),
  paidOn: date(),
  note: str({ max: 300 }),
  advance: bool, // P1-PAY-11: more than the bill is meant: the extra is advance rent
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
  advanceId?: string;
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
  const g = given(r, key), b = await lockBill(sql, t.orgId, r.invoiceId!);
  if (r.advance && b.balance > 0 && g.amount > b.balance && b.status !== "CANCELLED" && b.occupantId) {
    const l = await activeLease(t.orgId, b.flatId, sql);
    if (l?.occupantId === b.occupantId) return await saveAdvance(sql, t, l, g, b.id);
  }
  const i = await applyPayment(sql, t.orgId, b.id, g.amount);
  return await save(sql, t.orgId, t.userId, { ...g, type: "INVOICE", invoiceId: i.id, flatId: i.flatId, occupantId: i.occupantId });
}
/** P1-PAY-11: one receipt for all the money; it pays the open bills and the rest waits for the next ones. */
async function saveAdvance(sql: Sql, t: Tenant, l: LeaseInfo, g: ReturnType<typeof given>, first: string | null): Promise<PaymentInfo> {
  const p = await save(sql, t.orgId, t.userId, { ...g, type: "ADVANCE", flatId: l.flatId, occupantId: l.occupantId });
  await useAdvance(sql, t.orgId, l.occupantId, t.userId, first);
  return p;
}
export async function payAdvance(sql: Sql, t: Tenant, leaseId: string, r: PaymentRequest, key: string | null): Promise<PaymentInfo> {
  const g = given(r, key), l = await lease(t.orgId, leaseId, sql, true); // locked: a move-out at the same moment waits, or came first
  if (l.status !== "ACTIVE") fail(409, "LEASE_NOT_ACTIVE", "This tenant has already moved out");
  await lockAdvance(sql, l.occupantId);
  return await saveAdvance(sql, t, l, g, null);
}
/** What an advance has paid so far and what is still kept, in paise. */
export async function advanceUse(paymentId: string, sql: Sql = db) {
  const bills = await sql`select i.invoice_no as no, u.amount from payments u join invoices i on i.id = u.invoice_id
    where u.advance_id = ${paymentId} and u.type = 'INVOICE' and not exists (select 1 from payments r where r.reverses_payment_id = u.id) order by u.paid_at, i.due_date, i.invoice_no`;
  const [a] = await sql`select left_amount from v_advance where id = ${paymentId}`;
  return { kept: a ? paise(a.leftAmount) : 0, bills: bills.map((b) => ({ no: b.no as string, amount: paise(b.amount) })) };
}
/** The app shows what the money did. */
export async function told(p: PaymentInfo) {
  if (p.type !== "ADVANCE") return p;
  const u = await advanceUse(p.id);
  return { ...p, kept: num(u.kept), bills: u.bills.map((b) => ({ ...b, amount: num(b.amount) })) };
}
export async function payDeposit(sql: Sql, t: Tenant, leaseId: string, r: PaymentRequest, key: string | null): Promise<PaymentInfo> {
  const g = given(r, key), l = await lease(t.orgId, leaseId, sql), d = await depositOfLease(t.orgId, leaseId, sql);
  await depositReceived(sql, t.orgId, d.id, g.amount);
  return await save(sql, t.orgId, t.userId, { ...g, type: "DEPOSIT", depositId: d.id, flatId: l.flatId, occupantId: l.occupantId });
}
/** The same Idempotency-Key returns the first payment (`fresh` is false then). The lock makes a double click wait for the first one. */
export const idempotent = (t: Tenant, key: string | null, create: (sql: Sql) => Promise<PaymentInfo>) =>
  tx(t.userId, async (sql) => {
    if (key) {
      await sql`select pg_advisory_xact_lock(hashtextextended(${t.orgId + key}, 0))`;
      const [p] = await sql`select * from payments where org_id = ${t.orgId} and idempotency_key = ${key}`;
      if (p) return { paid: info(p), fresh: false };
    }
    return { paid: await create(sql), fresh: true };
  });
export const idemKey = (c: C) => str({ max: 100 })(c.req.header("Idempotency-Key") || null, "Idempotency-Key");

/** P1-PAY-08: a wrongly recorded offline payment gets a REVERSAL row; nothing is deleted. */
const reverse = (t: Tenant, paymentId: string, reason: string): Promise<PaymentInfo> =>
  tx(t.userId, async (sql) => {
    const [p] = await sql`select * from payments where id = ${paymentId} and org_id = ${t.orgId} for update`;
    if (found(p, "Payment").source !== "MANUAL" || !["INVOICE", "DEPOSIT", "ADVANCE"].includes(p.type) || ["DEPOSIT", "ADVANCE"].includes(p.mode)) {
      fail(409, "NOT_REVERSIBLE", "Only offline rent or deposit payments can be reversed");
    }
    if (await isReversed(paymentId, sql)) fail(409, "ALREADY_REVERSED", "This payment is already reversed");
    await lockAdvance(sql, p.occupantId);
    if (p.type === "ADVANCE") {
      if ((await sql`select 1 from payments where advance_id = ${p.id} and type = 'REFUND'`).length) fail(409, "ADVANCE_RETURNED", "This advance was already returned at move-out");
      await undoUses(sql, t.orgId, { advanceId: p.id }, t.userId);
    } else if (p.invoiceId) await unapplyPayment(sql, t.orgId, p.invoiceId, paise(p.amount));
    else await depositReceivedReversed(sql, t.orgId, p.depositId, paise(p.amount));
    const { orgId, amount, mode, invoiceId, depositId, flatId, occupantId } = p;
    const row = { orgId, amount, mode, invoiceId, depositId, flatId, occupantId, type: "REVERSAL", createdBy: t.userId, reversesPaymentId: p.id };
    const [saved] = await sql`insert into payments ${sql({ ...row, note: reason.trim(), reference: p.receiptNo, paidAt: clock.now() })} returning *`;
    await useAdvance(sql, t.orgId, p.occupantId, t.userId); // the bill is open again: another advance may pay it
    return info(saved);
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
    await lockAdvance(sql, l.occupantId);
    await closeAfterMoveOut(sql, t.orgId, l.flatId, endDate);
    await useAdvance(sql, t.orgId, l.occupantId, t.userId); // the advance pays what is open before the deposit does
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
    let advanceReturned = 0;
    for (const a of await sql`select id, left_amount from v_advance where org_id = ${t.orgId} and occupant_id = ${l.occupantId} and left_amount > 0 order by paid_at, id`) {
      const amount = paise(a.leftAmount);
      await save(sql, t.orgId, t.userId, { type: "REFUND", flatId: l.flatId, occupantId: l.occupantId, advanceId: a.id, amount, mode: refundMode, note: "Advance rent returned at move-out" });
      advanceReturned += amount;
    }
    const deductions = d.deductions.map((x) => ({ label: x.label, amount: num(x.amount) }));
    return { leaseId, depositHeld: num(held), deductions, duesPaidFromDeposit: num(paid), refund: num(refund), advanceReturned: num(advanceReturned), duesLeft: num(duesLeft) };
  });

async function settlementPdf(orgId: string, leaseId: string): Promise<Response> {
  const l = await lease(orgId, leaseId);
  if (l.status !== "ENDED") fail(409, "LEASE_NOT_ENDED", "Move the occupant out first");
  const d = await depositOfLease(orgId, leaseId);
  const [flat, who, b, [sums], [adv]] = await Promise.all([
    flatInfo(orgId, l.flatId),
    occupantInfo(orgId, l.occupantId),
    brand(orgId),
    db`select coalesce(sum(amount) filter (where type = 'INVOICE' and mode = 'DEPOSIT'), 0) as dues, coalesce(sum(amount) filter (where type = 'REFUND'), 0) as refund
      from payments where deposit_id = ${d.id}`,
    db`select coalesce(sum(p.amount), 0) as back from payments p join payments a on a.id = p.advance_id where p.type = 'REFUND' and a.occupant_id = ${l.occupantId}`,
  ]);
  const dues = paise(sums.dues), refund = paise(sums.refund), back = paise(adv.back);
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
    if (back > 0) p.table(["Advance rent", "Amount"], [["Left after all bills", rs(back)], ["Returned to occupant", "- " + rs(back)], ["=Balance", rs(0)]], [4, 2], [1]);
  }, await logoBytes(b, orgId)), "settlement");
}

// --- receipts ------------------------------------------------------------------------------------------------
/** The organization's name and logo, loaded once when many receipts are made. */
export async function letterhead(orgId: string) {
  const b = await brand(orgId);
  return { name: b.name, logo: await logoBytes(b, orgId) };
}
const MODES: Record<string, string> = { CASH: "Cash", UPI: "UPI", CHEQUE: "Cheque", BANK: "Bank transfer", DEPOSIT: "Security deposit", ONLINE: "Online", ADVANCE: "Advance rent" };
/** Built on request, so it is ready as soon as the payment is saved. */
export async function receiptPdf(orgId: string, paymentId: string, head?: Awaited<ReturnType<typeof letterhead>>) {
  const p = found((await db`select * from payments where id = ${paymentId} and org_id = ${orgId}`)[0], "Payment");
  if (!p.receiptNo) notFound("Receipt");
  const [h, flat, payer, reversed, what, use] = await Promise.all([
    head ?? letterhead(orgId),
    p.flatId ? flatInfo(orgId, p.flatId).then((f) => f.label) : "—",
    p.occupantId ? occupantInfo(orgId, p.occupantId).then((o) => o.name) : "—",
    isReversed(p.id),
    p.type === "DEPOSIT" ? "Security deposit" : p.type === "ADVANCE" ? "Rent and advance rent" : p.type === "REFUND" ? (p.advanceId ? "Advance rent" : "Deposit refund") + " (paid to the occupant)"
      : invoice(orgId, p.invoiceId).then((i) => "Invoice " + i.invoiceNo),
    p.type === "ADVANCE" ? advanceUse(p.id) : null,
  ]);
  const bytes = await buildPdf((pdf) => {
    const refund = p.type === "REFUND", day = dmy(istDate(p.paidAt));
    pdf.letterhead(h.name, "RECEIPT", p.receiptNo)
      .facts3([[refund ? "Paid to" : "Received from", [payer, "Flat " + flat]], ["For", [what]], ["Date", [day]]])
      .hero(reversed ? "This payment was reversed" : refund ? "Amount paid back" : "Amount received", rs(paise(p.amount)), "on " + day, reversed ? "off" : "paid", reversed ? "REVERSED" : refund ? "REFUNDED" : "PAID")
      .table(["Details", ""], [["Paid by", MODES[p.mode] ?? p.mode], ...(p.reference ? [["Reference", p.reference]] : []), ["Receipt number", p.receiptNo], ["For", what],
        ...(use?.bills ?? []).map((b) => ["Paid bill " + b.no, rs(b.amount)]), ...(use && !reversed ? [["Kept for the next bills", rs(use.kept)]] : [])], [1, 2])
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
    return c.json(await told(paid), 201);
  });
  app.post("/leases/:id/advance-payments", async (c) => {
    const t = admin(c), r = await body(c, PAYMENT), key = idemKey(c), leaseId = id(c);
    const { paid, fresh } = await idempotent(t, key, (sql) => payAdvance(sql, t, leaseId, r, key));
    if (fresh) await receiptSms(t.orgId, paid);
    return c.json(await told(paid), 201);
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
