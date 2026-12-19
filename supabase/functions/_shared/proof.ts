// Port of payment/PaymentProof*, ScreenshotReader (ADR-037, ADR-038): a resident pays the owner's UPI ID, then sends the screenshot, UTR and
// amount for one bill or the deposit. The owner approves (a normal UPI payment, reference = UTR) or rejects with a reason.
import { Buffer } from "node:buffer";
import type { Hono } from "npm:hono@4.13.27";
import { addDays, isDate, today } from "./dates.ts";
import { db, refused, type Sql, tx } from "./db.ts";
import { isKey, readFile } from "./files.ts";
import { admin, body, type Env, env, fail, found, id, invalid, none, owner, resident, type Tenant, trim } from "./http.ts";
import { inr, paise, rupees } from "./money.ts";
import { receiptSms } from "./notice.ts";
import { allow, notifyUser } from "./notify.ts";
import { payDeposit, payInvoice } from "./payment.ts";
import { settings } from "./platform.ts";
import { dec, need, obj, str, text, uuid } from "./valid.ts";

// --- reading a screenshot: advice only, the owner still approves ------------------------------------------------
export type Read = {
  ok: boolean;
  status: string;
  utr: string | null;
  amount: number | null;
  paidAt: string | null;
  payeeUpi: string | null;
  payeeName: string | null;
  app: string | null;
};
const FAILED: Read = { ok: false, status: "UNKNOWN", utr: null, amount: null, paidAt: null, payeeUpi: null, payeeName: null, app: null };
const PROMPT = "Read this UPI payment screenshot (GPay, PhonePe, Paytm, BHIM or a bank app). Return only what is clearly visible; use null when unsure. " +
  "status: SUCCESS when it shows the payment completed/successful, FAILED or PENDING when it says so, UNKNOWN when it is not a payment screen. " +
  "utr: the 12-digit UPI reference / UTR / UPI transaction ID (digits only). amount: rupees as a number. " +
  "paidAt: date and time as ISO-8601 (yyyy-MM-ddTHH:mm) if shown. payeeUpi: the UPI ID paid to. payeeName: the name paid to. app: the app name.";
const maybeText = { type: ["string", "null"] };
const FIELDS = {
  status: { type: "string", enum: ["SUCCESS", "FAILED", "PENDING", "UNKNOWN"] },
  utr: maybeText,
  amount: { type: ["number", "null"] },
  paidAt: maybeText,
  payeeUpi: maybeText,
  payeeName: maybeText,
  app: maybeText,
};
/** Never throws: no key, a timeout or an odd answer gives FAILED. */
async function readScreenshot(orgId: string, fileKey: string): Promise<Read> {
  const key = env("OPENAI_API_KEY");
  if (!key) return FAILED;
  try {
    const image = `data:image/${fileKey.endsWith(".png") ? "png" : "jpeg"};base64,` + Buffer.from(await readFile(orgId, fileKey)).toString("base64");
    const content = [{ type: "text", text: PROMPT }, { type: "image_url", image_url: { url: image, detail: "high" } }];
    const schema = { type: "object", additionalProperties: false, properties: FIELDS, required: Object.keys(FIELDS) };
    const r = await fetch("https://api.openai.com/v1/chat/completions", {
      method: "POST",
      headers: { Authorization: "Bearer " + key, "Content-Type": "application/json" },
      signal: AbortSignal.timeout(25_000),
      body: JSON.stringify({
        model: env("OPENAI_MODEL", "gpt-4o-mini"),
        temperature: 0,
        messages: [{ role: "user", content }],
        response_format: { type: "json_schema", json_schema: { name: "upi_payment", strict: true, schema } },
      }),
    });
    if (!r.ok) throw new Error("HTTP " + r.status);
    return parse(JSON.parse((await r.json()).choices[0].message.content));
  } catch (e) {
    console.warn("Screenshot read failed: " + (e instanceof Error ? e.message : "error")); // the key is never in the message
    return FAILED;
  }
}
function parse(a: Record<string, unknown>): Read {
  const t = (k: string) => typeof a[k] === "string" ? trim(a[k] as string) : null;
  const status = t("status") ?? "UNKNOWN", digits = t("utr")?.replace(/\s/g, "") ?? "", utr = /^\d{12}$/.test(digits) ? digits : null;
  const amount = typeof a.amount === "number" && a.amount >= 0 && a.amount < 1e10 ? a.amount : null;
  return {
    ok: status !== "UNKNOWN" && (utr !== null || amount !== null),
    status,
    utr,
    amount,
    paidAt: t("paidAt"),
    payeeUpi: t("payeeUpi"),
    payeeName: t("payeeName"),
    app: t("app"),
  };
}
/** Warnings for the owner: what the screenshot shows against what the resident sent (amount in paise). */
export function flags(r: Read, utr: string, amount: number, ownerUpi: string | null, day: string): string[] {
  if (!r.ok) return ["READ_FAILED"];
  const f: string[] = [], paid = r.paidAt?.slice(0, 10) ?? "";
  if (r.status !== "SUCCESS") f.push("NOT_SUCCESS");
  if (r.utr && r.utr !== utr) f.push("UTR_CHANGED");
  if (r.amount !== null && paise(r.amount) !== amount) f.push("AMOUNT_CHANGED");
  if (r.payeeUpi && ownerUpi && r.payeeUpi.toLowerCase() !== ownerUpi.trim().toLowerCase()) f.push("PAYEE_MISMATCH");
  if (isDate(paid) && paid < addDays(day, -7)) f.push("DATE_OLD");
  return f;
}

// --- the resident sends ---------------------------------------------------------------------------------------------
/** At most the balance; all of it when the owner turned part payments off. */
export function checkAmount(amount: number, balance: number, partAllowed: boolean) {
  if (balance <= 0) fail(409, "NOTHING_DUE", "Nothing is due on this bill");
  if (amount <= 0 || amount > balance) fail(400, "AMOUNT_EXCEEDS_DUE", "Enter an amount up to " + inr(balance), "amount");
  if (!partAllowed && amount !== balance) fail(400, "PARTIAL_NOT_ALLOWED", "Pay the full " + inr(balance), "amount");
}
const requireProofKey = (t: Tenant, key: string) => void (isKey(t.orgId, "proofs", key) || invalid("Upload the payment screenshot", "fileKey"));

const KEY = text({ max: 200 });
const PROOF = obj({
  invoiceId: uuid,
  leaseId: uuid,
  amount: need(dec(1, 100_000_000)),
  utr: text({ re: /^[0-9]{12}$/, msg: "The UTR is the 12-digit number in your UPI app" }),
  fileKey: KEY,
});
async function submit(t: Tenant, r: ReturnType<typeof PROOF>): Promise<string> {
  if ((r.invoiceId === null) === (r.leaseId === null)) invalid("Choose one bill or the deposit");
  requireProofKey(t, r.fileKey);
  const mine = db`select occupant_id from user_flats where user_id = ${t.userId}`;
  const [what] = r.invoiceId
    ? await db`select flat_id, occupant_id, null::uuid as deposit_id, total - amount_paid as balance from invoices
        where id = ${r.invoiceId} and org_id = ${t.orgId} and status in ('UNPAID','PARTIAL','OVERDUE') and occupant_id in (${mine})`
    : await db`select l.flat_id, l.occupant_id, d.id as deposit_id, d.amount - d.received as balance from deposits d join leases l on l.id = d.lease_id
        where l.id = ${r.leaseId} and l.org_id = ${t.orgId} and d.status <> 'SETTLED' and l.occupant_id in (${mine})`;
  const { flatId, occupantId, depositId, balance } = found(what, r.invoiceId ? "Bill" : "Deposit"), amount = paise(r.amount), s = await settings(t.orgId);
  checkAmount(amount, paise(balance), s.allowPartialPayments);
  // read again here: the owner's warnings never depend on what the app says it read
  const read = await readScreenshot(t.orgId, r.fileKey), aiFlags = flags(read, r.utr, amount, s.upiId, today());
  const row = { orgId: t.orgId, flatId, occupantId, invoiceId: r.invoiceId, depositId, amount: rupees(amount), utr: r.utr, fileKey: r.fileKey, submittedBy: t.userId };
  try {
    return await tx(t.userId, async (sql) => (await sql`insert into payment_proofs ${sql({ ...row, aiRead: sql.json(read), aiFlags })} returning id`)[0].id);
  } catch (e) {
    if (refused(e, "payment_proofs_utr_uq")) fail(409, "DUPLICATE_UTR", "This UTR was already sent", "utr");
    if (refused(e, "payment_proofs_one_pending")) fail(409, "PROOF_PENDING", "A payment for this bill is already waiting for the owner");
    throw e;
  }
}

// --- the owner decides ------------------------------------------------------------------------------------------------
const pending = async (sql: Sql, t: Tenant, proofId: string) =>
  found((await sql`select p.*, d.lease_id, (p.created_at at time zone 'Asia/Kolkata')::date as paid_on from payment_proofs p left join deposits d on d.id = p.deposit_id
    where p.id = ${proofId} and p.org_id = ${t.orgId} and p.status = 'PENDING' for update of p`)[0], "Payment proof");
const decided = (sql: Sql, t: Tenant, proofId: string, change: Record<string, unknown>) =>
  sql`update payment_proofs set ${sql({ ...change, reviewedBy: t.userId })}, reviewed_at = now() where id = ${proofId}`;
/** Recorded exactly like the owner's own "Record payment": receipt, bill or deposit updated, resident told. */
async function approve(t: Tenant, proofId: string) {
  const paid = await tx(t.userId, async (sql) => {
    const p = await pending(sql, t, proofId), day = p.paidOn > today() ? today() : p.paidOn;
    const r = { invoiceId: p.invoiceId, amount: p.amount, mode: "UPI", reference: p.utr, paidOn: day, note: "UPI screenshot approved" };
    const key = "proof:" + proofId, x = p.invoiceId ? await payInvoice(sql, t, r, key) : await payDeposit(sql, t, p.leaseId, r, key);
    await decided(sql, t, proofId, { status: "APPROVED", paymentId: x.id });
    return x;
  });
  await receiptSms(t.orgId, paid);
  return paid;
}
const reject = (t: Tenant, proofId: string, reason: string) =>
  tx(t.userId, async (sql) => {
    const p = await pending(sql, t, proofId);
    await decided(sql, t, proofId, { status: "REJECTED", rejectReason: reason });
    await notifyUser(sql, t.orgId, p.submittedBy, "PAYMENT", "Payment not accepted: " + reason, "Check the amount and UTR and upload again.");
  });

export function proofRoutes(app: Hono<Env>) {
  app.post("/resident/payment-proofs", async (c) => {
    const t = resident(c);
    return c.json({ id: await submit(t, await body(c, PROOF)) }, 201);
  });
  /** Fills the resident's form from the screenshot. At most 10 reads an hour each (OpenAI cost). */
  app.post("/resident/payment-proofs/read", async (c) => {
    const t = resident(c), { fileKey } = await body(c, obj({ fileKey: KEY }));
    requireProofKey(t, fileKey);
    return c.json(env("OPENAI_API_KEY") && await allow("read:" + t.userId, 10) ? await readScreenshot(t.orgId, fileKey) : FAILED);
  });
  app.post("/payment-proofs/:id/approve", async (c) => c.json(await approve(admin(c), id(c))));
  app.post("/payment-proofs/:id/reject", async (c) => {
    const t = admin(c), r = await body(c, obj({ reason: text({ max: 300 }) }));
    await reject(t, id(c), r.reason.trim());
    return none(c);
  });
  app.put("/settings/upi-qr", async (c) => {
    const t = owner(c), key = trim((await body(c, obj({ key: str({ max: 200 }) }))).key);
    if (key && !isKey(t.orgId, "qr", key)) invalid("Upload the QR image again", "key");
    await tx(t.userId, (sql) => sql`update org_settings set upi_qr_key = ${key} where org_id = ${t.orgId}`);
    return none(c);
  });
}
