// Ported from RazorpayTests, PaymentProofControllerTests, ScreenshotReaderTests; plus the rules of OnlinePaymentService and PaymentProofService.
import { createHmac } from "node:crypto";
import { assert, bill, db, fails, files, home, json, logs, net, ok, owner, type Owner, resident, row, sent, setToday, test, vars } from "./kit.ts";
import { checkAmount, flags, type Read } from "../_shared/proof.ts";
import { razorpayWebhook, reconcile } from "../_shared/razorpay.ts";

setToday("2026-12-10");
const RP = "https://api.razorpay.com/v1", KEY = { keyId: "rzp_test_abc", keySecret: "ks", webhookSecret: "ws" };
const hmac = (secret: string, s: string) => createHmac("sha256", secret).update(s).digest("hex");
/** Razorpay's side: payments by id, links by id. */
const payments = new Map<string, any>(), links = new Map<string, any>();
let n = 0;
net.push((u, r) => {
  if (!u.startsWith(RP)) return;
  if (r.headers.get("authorization") !== "Basic " + btoa("rzp_test_abc:ks")) return json({ error: {} }, 401);
  const p = u.slice(RP.length);
  if (p === "/orders?count=1") return json({ items: [] });
  if (p === "/orders") return json({ id: "order_" + ++n });
  if (p === "/payment_links") return json({ id: "plink_" + ++n, short_url: "https://rzp.io/i/" + n });
  const o = (p.startsWith("/payments/") ? payments : links).get(p.split("/")[2]);
  return o ? json(o) : json({}, 404);
});
const connect = async (o: Owner) => ok(await o.put("/settings/razorpay", KEY));
const last = (path: string) => JSON.parse(sent.findLast((s) => s.url === RP + path)!.body);
const inv = async (id: string) => Object.values(await row(db`select amount_paid, status from invoices where id = ${id}`)).join(" ");
async function world() {
  const o = await owner("Asha Homes");
  await connect(o);
  const h = await home(o);
  return { o, h, b: await bill(h.flat), r: await resident(o, h) };
}
const pay = (raw: string, orderId: string, amount: number, notes: unknown, status = "captured") => {
  const id = raw.replaceAll("-", "");
  payments.set(id, { id, order_id: orderId, amount, status, notes });
  return { orderId, paymentId: id, signature: hmac("ks", orderId + "|" + id) };
};

test("the owner connects Razorpay: keys are checked, secrets never come back", async () => {
  const o = await owner();
  const path = `/functions/v1/hooks/razorpay/${o.org}`;
  assert.deepEqual(ok(await o.get("/settings/razorpay")), { keyId: null, connected: false, webhookPath: path });
  fails(await o.put("/settings/razorpay", { ...KEY, keySecret: "wrong" }), 400, "INVALID_RAZORPAY_KEYS", "keySecret");
  fails(await o.put("/settings/razorpay", { ...KEY, keyId: "abc" }), 400, "VALIDATION_FAILED", "keyId");
  assert.deepEqual(await connect(o), { keyId: "rzp_test_abc", connected: true, webhookPath: path });
  await connect(o);
  assert.deepEqual(ok(await o.get("/settings/razorpay")), { keyId: "rzp_test_abc", connected: true, webhookPath: path });
  await db`update users set role = 'SUB_ADMIN' where id = ${o.id}`;
});
test("a payment link for the balance, sent by SMS; needs the plan and something to pay", async () => {
  const { o, h, b } = await world(), num = (await row(db`select number from flats where id = ${h.flat}`)).number;
  const l = ok(await o.post(`/invoices/${b.id}/payment-link`, { sendBy: ["SMS"] }), 201);
  assert.deepEqual([l.status, l.url.startsWith("https://rzp.io/i/")], ["CREATED", true]);
  assert.deepEqual(last("/payment_links"), {
    amount: 1500000, currency: "INR", accept_partial: false, description: `Invoice ${b.invoiceNo} · Flat ${num}`, reference_id: b.invoiceNo,
    customer: { contact: "+919812300001" }, notify: { sms: false, email: false }, notes: { org_id: o.org, invoice_id: b.id },
  });
  assert.equal((await logs(o.org))[0].body, `Asha Homes: pay Rs 15,000.00 for flat ${num} (${b.invoiceNo}) here: ${l.url}`);
  ok(await o.post(`/invoices/${b.id}/payment-link`), 201);
  fails(await (await owner()).post(`/invoices/${b.id}/payment-link`), 404, "NOT_FOUND");
  ok(await o.post("/payments", { invoiceId: b.id, amount: 15000, mode: "CASH" }), 201);
  fails(await o.post(`/invoices/${b.id}/payment-link`), 409, "INVOICE_NOT_PAYABLE");
  await db`update organizations set plan_code = 'FREE' where id = ${o.org}`;
  fails(await o.post(`/invoices/${b.id}/payment-link`), 403, "PLAN_FEATURE");
});
test("an owner without Razorpay gives a clear answer", async () => {
  const o = await owner(), h = await home(o), r = await resident(o, h);
  fails(await r.post(`/resident/invoices/${(await bill(h.flat)).id}/checkout`, {}), 503, "PAYMENTS_NOT_CONFIGURED");
});

test("checkout for one bill: amount rules, then verify records it once and returns the receipt", async () => {
  const { o, b, r } = await world();
  await db`update org_settings set allow_partial_payments = false where org_id = ${o.org}`;
  fails(await r.post(`/resident/invoices/${b.id}/checkout`, { amount: 600 }), 400, "PARTIAL_NOT_ALLOWED", "amount");
  await db`update org_settings set allow_partial_payments = true where org_id = ${o.org}`;
  fails(await r.post(`/resident/invoices/${b.id}/checkout`, { amount: 499.99 }), 400, "AMOUNT_TOO_SMALL", "amount");
  fails(await r.post(`/resident/invoices/${b.id}/checkout`, { amount: 15000.01 }), 400, "AMOUNT_EXCEEDS_DUE", "amount");
  const c = ok(await r.post(`/resident/invoices/${b.id}/checkout`, { amount: 5000 }));
  assert.deepEqual({ ...c, orderId: 0 }, { keyId: "rzp_test_abc", orderId: 0, amountPaise: 500000, invoiceNo: b.invoiceNo, description: "Bill " + b.invoiceNo });
  const notes = last("/orders").notes, good = pay("pay_b" + b.id, c.orderId, 500000, notes), url = `/resident/invoices/${b.id}/verify`;
  fails(await r.post(url, { ...good, signature: "00" }), 400, "BAD_SIGNATURE");
  const rs = await Promise.all([r.post(url, good), r.post(url, good)]);
  const x = ok(rs[0]);
  assert.deepEqual([x.amount, x.method, x.reference, x.newBalance, x.payments[0].receiptNo], [5000, "Online (Razorpay)", good.paymentId, 10000, "RCP/2026-27/0001"]);
  assert.equal(ok(rs[1]).payments[0].id, x.payments[0].id);
  assert.equal(await inv(b.id), "5000.00 PARTIAL");
  // a real payment of another bill cannot be used for this one
  fails(await r.post(url, pay("pay_o" + b.id, "order_x", 500000, { org_id: o.org, invoice_id: crypto.randomUUID() })), 400, "BAD_SIGNATURE");
  fails(await r.post(url, pay("pay_w" + b.id, "order_y", 500000, notes, "authorized")), 409, "PAYMENT_PENDING");
});
test("pay all dues and the deposit; only the tenant's own", async () => {
  const { o, h, r } = await world();
  ok(await o.post("/invoices/generate", { period: "2027-01" }));
  const c = ok(await r.post(`/resident/flats/${h.flat}/checkout`, {}));
  assert.deepEqual([c.amountPaise, c.invoiceNo, c.description], [3000000, null, "Rent and bills"]);
  const v = ok(await r.post(`/resident/flats/${h.flat}/verify`, pay("pay_d" + h.flat, c.orderId, 3000000, last("/orders").notes)));
  assert.deepEqual([v.payments.length, v.amount, v.newBalance], [2, 30000, 0]);
  fails(await r.post(`/resident/flats/${h.flat}/checkout`, {}), 409, "INVOICE_NOT_PAYABLE");
  const d = ok(await r.post(`/resident/leases/${h.lease}/deposit/checkout`));
  assert.equal(d.amountPaise, 3000000);
  const w = ok(await r.post(`/resident/leases/${h.lease}/deposit/verify`, pay("pay_e" + h.flat, d.orderId, 3000000, last("/orders").notes)));
  assert.equal(w.payments[0].type, "DEPOSIT");
  fails(await r.post(`/resident/leases/${h.lease}/deposit/checkout`), 409, "DEPOSIT_PAID");
  const other = await world();
  fails(await other.r.post(`/resident/flats/${h.flat}/checkout`, {}), 404, "NOT_FOUND");
  fails(await other.r.post(`/resident/leases/${h.lease}/deposit/checkout`), 404, "NOT_FOUND");
  fails(await other.r.post(`/resident/invoices/${(await bill(h.flat)).id}/checkout`, {}), 404, "NOT_FOUND");
  fails(await o.post(`/resident/flats/${h.flat}/checkout`, {}), 403, "FORBIDDEN");
});

test("webhook: signed by this organization's secret; repeated and foreign events change nothing", async () => {
  const { o, b } = await world(), other = await world();
  const event = (type: string, notes: unknown, id: string, status = "captured", amount = 1500000) =>
    JSON.stringify({ event: type, payload: { payment: { entity: { id, amount, status, notes } } } });
  const notes = { org_id: o.org, invoice_id: b.id }, good = event("payment.captured", notes, "pay_h" + b.id);
  const bad = async (p: Promise<unknown>) => await assert.rejects(p, { code: "BAD_SIGNATURE", status: 401 });
  await bad(razorpayWebhook(o.org, good, hmac("other", good)));
  await bad(razorpayWebhook(o.org, good, null));
  await bad(razorpayWebhook(crypto.randomUUID(), good, hmac("ws", good)));
  for (const b2 of [event("refund.created", notes, "pay_1"), event("payment.captured", { org_id: other.o.org, invoice_id: other.b.id }, "pay_2"),
    event("payment.captured", notes, "pay_3", "failed"), event("payment.captured", [], "pay_4")]) {
    await razorpayWebhook(o.org, b2, hmac("ws", b2));
  }
  assert.equal(await inv(b.id), "0.00 UNPAID");
  await Promise.all([1, 2].map(() => razorpayWebhook(o.org, good, hmac("ws", good))));
  assert.equal(await inv(b.id), "15000.00 PAID");
  const twice = event("payment.captured", notes, "pay_i" + b.id); // paid again: kept in the log for a refund, no error to Razorpay
  await razorpayWebhook(o.org, twice, hmac("ws", twice));
  assert.equal(await inv(other.b.id), "0.00 UNPAID");
});
test("the nightly check finds a paid link whose webhook was lost, and closes expired ones", async () => {
  const { o, b } = await world(), gone = await world();
  const link = async (w: typeof gone) => {
    ok(await w.o.post(`/invoices/${w.b.id}/payment-link`), 201);
    return (await row(db`select gateway_link_id as id from payment_links where invoice_id = ${w.b.id}`)).id as string;
  };
  const a = await link({ o, b } as typeof gone), x = await link(gone);
  payments.set("pay_l" + b.id, { id: "pay_l" + b.id, amount: 1500000, status: "captured", notes: [] });
  links.set(a, { status: "paid", payments: [{ payment_id: "pay_l" + b.id, status: "captured" }] });
  links.set(x, { status: "expired" });
  await reconcile();
  assert.equal(await inv(b.id), "15000.00 PAID");
  const st = async (id: string) => (await row(db`select status from payment_links where gateway_link_id = ${id}`)).status;
  assert.deepEqual([await st(a), await st(x)], ["PAID", "EXPIRED"]);
});

// --- UPI screenshots (ADR-037, ADR-038) ---
let ai: unknown = null;
net.push((u) => u === "https://api.openai.com/v1/chat/completions" ? (ai === null ? json({}, 500) : json({ choices: [{ message: { content: JSON.stringify(ai) } }] })) : undefined);
const SEEN = { status: "SUCCESS", utr: "4123 5678 9012", amount: 15000, paidAt: "2026-12-10T10:15", payeeUpi: "Owner@OKAXIS", payeeName: "Owner", app: "Google Pay" };
const proofKey = (org: string) => {
  const k = `proofs/${org}/${crypto.randomUUID()}.png`;
  files.set(k, new Uint8Array([1, 2, 3]));
  return k;
};
const utr = () => String(100000000000 + ++n);

test("screenshot: OpenAI gets the image and a strict schema; the form is filled; 10 reads an hour", async () => {
  const { o, r } = await world(), k = proofKey(o.org), url = "/resident/payment-proofs/read";
  const none = { ok: false, status: "UNKNOWN", utr: null, amount: null, paidAt: null, payeeUpi: null, payeeName: null, app: null };
  ai = SEEN;
  assert.deepEqual(ok(await r.post(url, { fileKey: k })), none); // no key set: no call
  vars.OPENAI_API_KEY = "sk-test";
  assert.deepEqual(ok(await r.post(url, { fileKey: k })), { ...SEEN, ok: true, utr: "412356789012" });
  const q = JSON.parse(sent.findLast((s) => s.url.includes("openai"))!.body);
  assert.deepEqual([q.model, q.messages[0].content[1].image_url.url, q.response_format.json_schema.strict], ["gpt-4o-mini", "data:image/png;base64,AQID", true]);
  ai = { ...SEEN, utr: "T2312", amount: 500 };
  assert.deepEqual([ok(await r.post(url, { fileKey: k })).utr, ok(await r.post(url, { fileKey: k })).ok], [null, true]);
  ai = { ...none, ok: undefined };
  assert.equal(ok(await r.post(url, { fileKey: k })).ok, false);
  ai = null;
  assert.deepEqual(ok(await r.post(url, { fileKey: k })), none);
  ai = SEEN;
  for (let i = 0; i < 5; i++) assert.equal(ok(await r.post(url, { fileKey: k })).ok, true);
  assert.deepEqual(ok(await r.post(url, { fileKey: k })), none); // the 11th
  fails(await r.post(url, { fileKey: `documents/${o.org}/x.png` }), 400, "VALIDATION_FAILED", "fileKey");
  fails(await r.post(url, { fileKey: `proofs/${crypto.randomUUID()}/x.png` }), 400, "VALIDATION_FAILED", "fileKey");
  fails(await o.post(url, { fileKey: k }), 403, "FORBIDDEN");
});
test("a proof is sent once, approved into a normal UPI payment, or rejected with a reason", async () => {
  const { o, h, b, r } = await world(), url = "/resident/payment-proofs";
  await db`update org_settings set upi_id = 'someone@ybl' where org_id = ${o.org}`;
  ai = SEEN;
  const good = { invoiceId: b.id, amount: 15000, utr: "412356789012", fileKey: proofKey(o.org) };
  fails(await r.post(url, { ...good, utr: "T2312ABC" }), 400, "VALIDATION_FAILED", "utr");
  fails(await r.post(url, { ...good, leaseId: h.lease }), 400, "VALIDATION_FAILED");
  fails(await r.post(url, { ...good, amount: 15001 }), 400, "AMOUNT_EXCEEDS_DUE", "amount");
  const p = ok(await r.post(url, good), 201).id;
  assert.deepEqual((await row(db`select ai_flags, ai_read->>'utr' as utr from payment_proofs where id = ${p}`)), { aiFlags: ["PAYEE_MISMATCH"], utr: "412356789012" });
  fails(await r.post(url, good), 409, "DUPLICATE_UTR", "utr");
  fails(await r.post(url, { ...good, utr: utr() }), 409, "PROOF_PENDING");
  fails(await r.post(`/payment-proofs/${p}/approve`), 403, "FORBIDDEN");
  fails(await (await owner()).post(`/payment-proofs/${p}/approve`), 404, "NOT_FOUND");
  fails(await o.post(`/payment-proofs/${p}/reject`, { reason: "" }), 400, "VALIDATION_FAILED", "reason");
  ok(await o.post(`/payment-proofs/${p}/reject`, { reason: " Not in my account " }), 204);
  assert.equal((await row(db`select title from notifications where user_id = ${r.id} and type = 'PAYMENT'`)).title, "Payment not accepted: Not in my account");
  const again = ok(await r.post(url, good), 201).id; // a rejected UTR may be sent again
  const done = await Promise.all([1, 2].map(() => o.post(`/payment-proofs/${again}/approve`)));
  assert.deepEqual(done.map((x) => x.status).sort(), [200, 404]);
  const paid = done.find((x) => x.status === 200)!.body;
  assert.deepEqual(await row(db`select mode, reference, note, idempotency_key from payments where id = ${paid.id}`),
    { mode: "UPI", reference: "412356789012", note: "UPI screenshot approved", idempotencyKey: "proof:" + again });
  assert.equal(await inv(b.id), "15000.00 PAID");
  assert.equal((await logs(o.org)).filter((l) => l.template === "RECEIPT").length, 1);
  fails(await r.post(url, { ...good, utr: utr() }), 404, "NOT_FOUND");
});
test("a deposit proof; another tenant's bill or deposit is 404", async () => {
  const { o, h, r } = await world(), other = await world(), url = "/resident/payment-proofs";
  ai = null;
  const p = ok(await r.post(url, { leaseId: h.lease, amount: 10000, utr: utr(), fileKey: proofKey(o.org) }), 201).id;
  assert.deepEqual((await row(db`select ai_flags from payment_proofs where id = ${p}`)).aiFlags, ["READ_FAILED"]);
  assert.equal(ok(await o.post(`/payment-proofs/${p}/approve`)).type, "DEPOSIT");
  assert.equal((await row(db`select received from deposits where lease_id = ${h.lease}`)).received, "10000.00");
  const mine = { amount: 1, utr: utr(), fileKey: proofKey(other.o.org) };
  fails(await other.r.post(url, { ...mine, leaseId: h.lease }), 404, "NOT_FOUND");
  fails(await other.r.post(url, { ...mine, invoiceId: (await bill(h.flat)).id }), 404, "NOT_FOUND");
});
test("the owner's UPI QR image", async () => {
  const o = await owner(), key = `qr/${o.org}/a.png`, saved = async () => (await row(db`select upi_qr_key from org_settings where org_id = ${o.org}`)).upiQrKey;
  fails(await o.put("/settings/upi-qr", { key: `logos/${o.org}/a.png` }), 400, "VALIDATION_FAILED", "key");
  ok(await o.put("/settings/upi-qr", { key }), 204);
  assert.equal(await saved(), key);
  ok(await o.put("/settings/upi-qr", { key: "" }), 204);
  assert.equal(await saved(), null);
});
test("amount rules and the owner's warnings", () => {
  const bad = (a: number, b: number, part: boolean) => assert.throws(() => checkAmount(a, b, part));
  checkAmount(387097, 387097, false);
  checkAmount(100000, 387097, true);
  bad(100000, 387097, false);
  bad(387100, 387097, true);
  bad(387097, 0, true);
  const read = (o: Partial<Read>): Read => ({ ok: true, status: "SUCCESS", utr: "123456789012", amount: 500, paidAt: "2026-12-08T10:00", payeeUpi: "Owner@OKAXIS", payeeName: null, app: null, ...o });
  assert.deepEqual(flags(read({}), "123456789012", 50000, "owner@okaxis", "2026-12-08"), []);
  assert.deepEqual(flags(read({ ok: false }), "123456789012", 1000, null, "2026-12-08"), ["READ_FAILED"]);
  assert.deepEqual(flags(read({ status: "PENDING", utr: "999999999999", amount: 400, paidAt: "2026-11-20", payeeUpi: "someone@ybl" }), "123456789012", 50000, "owner@okaxis", "2026-12-08"),
    ["NOT_SUCCESS", "UTR_CHANGED", "AMOUNT_CHANGED", "PAYEE_MISMATCH", "DATE_OLD"]);
  assert.deepEqual(flags(read({ paidAt: "yesterday" }), "123456789012", 50000, null, "2026-12-08"), []);
});
