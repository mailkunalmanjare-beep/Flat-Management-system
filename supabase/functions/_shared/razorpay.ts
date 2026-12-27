// Port of payment/OnlinePayment*, Razorpay, RazorpayAccounts (P1-PAY-04/05, P2-RBL-01/03, ADR-030): payment links, Checkout orders,
// webhook, nightly check. Every call uses the owner's own keys, so the money lands in the owner's account. Every path ends in
// payment.ts once(), which records a Razorpay payment id one time only.
import { createHmac } from "node:crypto";
import type { Hono } from "npm:hono@4.13.27";
import { invoice, openInvoices } from "./billing.ts";
import { clock } from "./dates.ts";
import { db, tx } from "./db.ts";
import { admin, ApiException, body, type Env, fail, id, isUuid, owner, same } from "./http.ts";
import { speaks } from "./messages.ts";
import { inr, paise, rupees } from "./money.ts";
import { sendAll, smsRs } from "./notify.ts";
import { depositOfLease, occupantInfo } from "./occupant.ts";
import { type PaymentInfo, recordOnline, recordOnlineDeposit, recordOnlineDues } from "./payment.ts";
import { brand, requireFeature, settings } from "./platform.ts";
import { flatInfo } from "./property.ts";
import { list, maybe, need, obj, oneOf, text } from "./valid.ts";

const MIN_PART = 50_000; // ₹500: a smaller part payment is refused unless it clears the balance
const OPEN = ["UNPAID", "PARTIAL", "OVERDUE"];
type Keys = { keyId: string; keySecret: string; webhookSecret: string };
type Notes = Record<string, string>;

// --- the owner's account: key id in org_settings, both secrets in Vault (ADR-011) -------------------------
async function findKeys(orgId: string): Promise<Keys | null> {
  const [r] = await db`select razorpay_key_id as key_id, public.fn_get_razorpay_secret(org_id) as secret from org_settings where org_id = ${orgId}`;
  if (!r?.keyId || !r.secret) return null;
  const s = JSON.parse(r.secret);
  return { keyId: r.keyId, keySecret: s.key_secret, webhookSecret: s.webhook_secret };
}
/** The resident app then offers UPI to the owner instead. */
const requireKeys = async (orgId: string) =>
  await findKeys(orgId) ?? fail(503, "PAYMENTS_NOT_CONFIGURED", "Online payment is not set up by the owner yet. Pay by UPI instead.");
const status = async (orgId: string) => {
  const k = await findKeys(orgId);
  return { keyId: k?.keyId ?? null, connected: k !== null, webhookPath: "/functions/v1/hooks/razorpay/" + orgId };
};

async function call(k: Keys, path: string, data?: unknown): Promise<any> {
  let r: Response;
  try {
    r = await fetch("https://api.razorpay.com/v1" + path, {
      method: data ? "POST" : "GET",
      headers: { Authorization: "Basic " + btoa(k.keyId + ":" + k.keySecret), "Content-Type": "application/json" },
      body: data ? JSON.stringify(data) : undefined,
      signal: AbortSignal.timeout(20_000),
    });
  } catch {
    return fail(502, "PAYMENT_GATEWAY_ERROR", "Could not reach Razorpay. Try again.");
  }
  if (!r.ok) fail(502, "PAYMENT_GATEWAY_ERROR", "Razorpay did not accept the request. Try again.");
  return await r.json();
}
/** HMAC-SHA256 in hex. */
const signed = (secret: string, data: string, signature: string | null | undefined) =>
  secret !== "" && same(createHmac("sha256", secret).update(data).digest("hex"), signature);

// --- payment links (P1-PAY-04) ------------------------------------------------------------------------------
async function createLink(t: { orgId: string; userId: string }, invoiceId: string, sendBy: string[]) {
  await requireFeature(t.orgId, "RAZORPAY_LINKS", "Online payment links");
  const i = await invoice(t.orgId, invoiceId);
  if (!OPEN.includes(i.status)) fail(409, "INVOICE_NOT_PAYABLE", "This invoice has nothing to pay");
  const flat = await flatInfo(t.orgId, i.flatId), phone = i.occupantId ? (await occupantInfo(t.orgId, i.occupantId)).phone : null;
  const link = await call(await requireKeys(t.orgId), "/payment_links", {
    amount: i.balance,
    currency: "INR",
    accept_partial: false,
    description: `Invoice ${i.invoiceNo} · Flat ${flat.number}`,
    reference_id: i.invoiceNo,
    ...(phone ? { customer: { contact: phone } } : {}),
    notify: { sms: false, email: false }, // we send the link ourselves (message log + quota)
    notes: { org_id: t.orgId, invoice_id: i.id },
  });
  const org = (await brand(t.orgId)).orgName;
  await tx(t.userId, async (sql) => {
    const row = { orgId: t.orgId, invoiceId: i.id, gatewayLinkId: link.id, shortUrl: link.short_url, amount: rupees(i.balance) };
    await sql`insert into payment_links ${sql(row)}`;
    const text = (await speaks(t.orgId, i.occupantId, sql)).payLink({ org, amount: smsRs(i.balance), flat: flat.number, no: i.invoiceNo }, link.short_url);
    const m = { recipient: phone!, template: "PAYMENT_LINK", body: text, relatedType: "INVOICE", relatedId: i.id };
    if (phone) await sendAll(sql, t.orgId, sendBy.map((channel) => ({ channel, ...m })));
  });
  return { url: link.short_url, status: "CREATED" };
}
const setLink = (orgId: string, linkId: string, s: string) =>
  db`update payment_links set status = ${s} where gateway_link_id = ${linkId} and org_id = ${orgId}`;

// --- Checkout in the resident app (P2-RBL-01, 03, 04) ---------------------------------------------------------
export type Checkout = { keyId: string; orderId: string; amountPaise: number; invoiceNo: string | null; description: string };
/** The whole balance when no amount is given; a part needs the owner's permission and at least ₹500. */
async function amountToPay(orgId: string, balance: number, amount: string | null): Promise<number> {
  const pay = amount === null ? balance : paise(amount);
  if (pay > balance || pay <= 0) fail(400, "AMOUNT_EXCEEDS_DUE", "Enter an amount up to " + inr(balance), "amount");
  if (pay < balance) {
    if (!(await settings(orgId)).allowPartialPayments) fail(400, "PARTIAL_NOT_ALLOWED", "Pay the full amount of " + inr(balance), "amount");
    if (pay < MIN_PART) fail(400, "AMOUNT_TOO_SMALL", `Pay at least ${inr(MIN_PART)}, or the full ${inr(balance)}`, "amount");
  }
  return pay;
}
async function order(orgId: string, amount: number, receipt: string, notes: Notes, invoiceNo: string | null, description: string): Promise<Checkout> {
  const k = await requireKeys(orgId);
  const o = await call(k, "/orders", { amount, currency: "INR", receipt, notes: { org_id: orgId, ...notes } });
  return { keyId: k.keyId, orderId: o.id, amountPaise: amount, invoiceNo, description };
}
export async function invoiceOrder(orgId: string, invoiceId: string, amount: string | null) {
  const i = await invoice(orgId, invoiceId);
  if (!OPEN.includes(i.status)) fail(409, "INVOICE_NOT_PAYABLE", "This bill has nothing to pay");
  return await order(orgId, await amountToPay(orgId, i.balance, amount), i.invoiceNo, { invoice_id: i.id }, i.invoiceNo, "Bill " + i.invoiceNo);
}
export async function duesOrder(orgId: string, flatId: string, occupantId: string, amount: string | null) {
  const due = (await openInvoices(orgId, flatId)).filter((i) => i.occupantId === occupantId).reduce((s, i) => s + i.balance, 0);
  if (due <= 0) fail(409, "INVOICE_NOT_PAYABLE", "Nothing is due");
  const notes = { flat_id: flatId, occupant_id: occupantId };
  return await order(orgId, await amountToPay(orgId, due, amount), "DUES-" + flatId.slice(0, 8), notes, null, "Rent and bills");
}
/** The unpaid part of the deposit, in full. */
export async function depositOrder(orgId: string, leaseId: string) {
  const d = await depositOfLease(orgId, leaseId), due = d.amount - d.received;
  if (d.status === "SETTLED" || due <= 0) fail(409, "DEPOSIT_PAID", "The deposit is already paid");
  return await order(orgId, due, "DEP-" + leaseId.slice(0, 8), { deposit_id: d.id, lease_id: leaseId }, null, "Security deposit");
}
/**
 * The app sends Checkout's result; the signature proves it came from Razorpay, and `must` ties it to what the caller may pay.
 * The webhook may come first or later: both end in the same payments.
 */
export async function verifyCheckout(orgId: string, r: { orderId: string; paymentId: string; signature: string }, must: Notes): Promise<PaymentInfo[]> {
  const k = await requireKeys(orgId);
  if (!signed(k.keySecret, r.orderId + "|" + r.paymentId, r.signature)) fail(400, "BAD_SIGNATURE", "Payment could not be verified");
  const p = await call(k, "/payments/" + encodeURIComponent(r.paymentId)), want: Notes = { org_id: orgId, ...must };
  if (p.order_id !== r.orderId || Object.entries(want).some(([key, v]) => p.notes?.[key] !== v)) {
    fail(400, "BAD_SIGNATURE", "Payment does not match this bill");
  }
  if (p.status !== "captured") fail(409, "PAYMENT_PENDING", "Payment is still processing. It will show here shortly.");
  return await apply(orgId, p.notes, p);
}
/** One bill, a deposit, or the tenant's dues oldest first, by what the order's notes say. */
function apply(orgId: string, notes: Notes, p: { id: string; amount: number }): Promise<PaymentInfo[]> {
  if (notes.deposit_id) return recordOnlineDeposit(orgId, notes.deposit_id, notes.lease_id, p.amount, p.id);
  if (notes.invoice_id) return recordOnline(orgId, notes.invoice_id, p.amount, p.id);
  return recordOnlineDues(orgId, notes.flat_id, notes.occupant_id, p.amount, p.id);
}

// --- webhook (P1-PAY-05) and nightly check -----------------------------------------------------------------------
async function record(orgId: string, notes: Notes, p: any) {
  if (!notes.invoice_id && !notes.occupant_id && !notes.deposit_id) return; // another product's payment on the same account
  try {
    await apply(orgId, notes, p);
  } catch (e) {
    if (!(e instanceof ApiException)) throw e;
    // e.g. the bill was already paid in cash: the money came twice; kept in the log for the owner to refund
    console.error(`Online payment ${p.id} not applied: ${e.message}`);
  }
}
/** One URL per organization, set by the owner in their Razorpay dashboard; proven by the HMAC of the raw body instead of a login. */
export async function razorpayWebhook(orgId: string, raw: string, signature: string | null) {
  const k = isUuid(orgId) ? await findKeys(orgId) : null;
  if (!k || !signed(k.webhookSecret, raw, signature)) fail(401, "BAD_SIGNATURE", "Invalid signature");
  const e = JSON.parse(raw), p = e.payload?.payment?.entity, link = e.payload?.payment_link?.entity;
  const notes = e.event === "payment_link.paid" ? link?.notes : ["payment.captured", "order.paid"].includes(e.event) ? p?.notes : null;
  if (notes?.org_id !== orgId || p?.status !== "captured") return;
  await record(orgId, notes, p);
  if (e.event === "payment_link.paid") await setLink(orgId, link.id, "PAID");
}
/**
 * 03:00 IST: links still open from the last 30 days are checked again, so a lost webhook is caught by morning.
 * ponytail: one by one in one run; make it one queue message per link when there are hundreds of open links.
 */
export async function reconcile(): Promise<number> {
  let fixed = 0;
  const since = new Date(clock.now().getTime() - 30 * 86_400_000);
  for (const l of await db`select org_id, invoice_id, gateway_link_id as id from payment_links where status = 'CREATED' and created_at >= ${since}`) {
    try {
      const k = await findKeys(l.orgId);
      if (!k) continue;
      const link = await call(k, "/payment_links/" + l.id);
      if (link.status === "paid") {
        for (const p of (link.payments ?? []).filter((x: any) => x.status === "captured")) {
          await record(l.orgId, { org_id: l.orgId, invoice_id: l.invoiceId }, await call(k, "/payments/" + p.payment_id));
          fixed++;
        }
        await setLink(l.orgId, l.id, "PAID");
      } else if (link.status === "expired" || link.status === "cancelled") {
        await setLink(l.orgId, l.id, link.status.toUpperCase());
      }
    } catch (e) {
      console.warn(`Check of link ${l.id} failed: ${e instanceof Error ? e.message : e}`);
    }
  }
  return fixed;
}

const LINK = maybe(obj({ sendBy: list(need(oneOf("SMS|WHATSAPP")), 0, 2) }));
const SECRET = text({ max: 200 });
const KEYS = obj({ keyId: text({ re: /^rzp_(test|live)_[A-Za-z0-9]+$/, msg: "Starts with rzp_live_ or rzp_test_" }), keySecret: SECRET, webhookSecret: SECRET });

export function razorpayRoutes(app: Hono<Env>) {
  app.post("/invoices/:id/payment-link", async (c) => {
    const t = admin(c), r = c.req.header("content-type") ? await body(c, LINK) : null; // the body may be left out
    return c.json(await createLink(t, id(c), [...new Set(r?.sendBy ?? [])]), 201);
  });
  /** Settings → Payments: is the owner's Razorpay connected. Never returns the secrets. */
  app.get("/settings/razorpay", async (c) => c.json(await status(admin(c).orgId)));
  app.put("/settings/razorpay", async (c) => {
    const t = owner(c), r = await body(c, KEYS);
    const k = { keyId: r.keyId, keySecret: r.keySecret.trim(), webhookSecret: r.webhookSecret.trim() };
    await call(k, "/orders?count=1").catch(() => fail(400, "INVALID_RAZORPAY_KEYS", "Razorpay did not accept this key id and secret", "keySecret"));
    await tx(t.userId, async (sql) => {
      await sql`update org_settings set razorpay_key_id = ${k.keyId} where org_id = ${t.orgId}`;
      await sql`select public.fn_set_razorpay_secret(${t.orgId}, ${JSON.stringify({ key_secret: k.keySecret, webhook_secret: k.webhookSecret })})`;
    });
    return c.json(await status(t.orgId));
  });
}
