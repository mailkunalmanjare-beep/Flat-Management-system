// The rules of PaymentService.java: offline payments, deposits, reversals, move-out, receipts.
import { assert, bill, db, fails, home, logs, ok, owner, row, setToday, test } from "./kit.ts";
import { recordOnline, recordOnlineDeposit, recordOnlineDues } from "../_shared/payment.ts";

setToday("2026-12-10");
const inv = async (id: string) => Object.values(await row(db`select amount_paid, status from invoices where id = ${id}`)).join(" ");
const P = (invoiceId: string, over = {}) => ({ invoiceId, amount: 5000, mode: "CASH", ...over });

test("part, then full; receipts are numbered; more than the balance is refused", async () => {
  const o = await owner(), h = await home(o), b = await bill(h.flat);
  const p = ok(await o.post("/payments", P(b.id, { amount: 5000.005 })), 201);
  assert.deepEqual({ ...p, id: 0 }, { id: 0, type: "INVOICE", amount: 5000.01, mode: "CASH", receiptNo: "RCP/2026-27/0001", invoiceId: b.id, flatId: h.flat });
  assert.equal(await inv(b.id), "5000.01 PARTIAL");
  fails(await o.post("/payments", P(b.id, { amount: 10000 })), 400, "AMOUNT_EXCEEDS_DUE", "amount");
  assert.equal(ok(await o.post("/payments", P(b.id, { amount: 9999.99, mode: "UPI", reference: " 412 " })), 201).receiptNo, "RCP/2026-27/0002");
  assert.equal(await inv(b.id), "15000.00 PAID");
  fails(await o.post("/payments", P(b.id)), 409, "INVOICE_NOT_PAYABLE");
});
test("the same Idempotency-Key records one payment, also when sent at the same time", async () => {
  const o = await owner(), h = await home(o), b = await bill(h.flat), key = { "Idempotency-Key": "k1" };
  const r = await Promise.all([1, 2, 3, 4].map(() => o.post("/payments", P(b.id), key)));
  assert.equal(new Set(r.map((x) => ok(x, 201).id)).size, 1);
  assert.equal(ok(await o.post("/payments", P(b.id), key), 201).id, r[0].body.id);
  assert.equal(await inv(b.id), "5000.00 PARTIAL");
  const o2 = await owner(), b2 = await bill((await home(o2)).flat); // another organization may use the same key
  assert.notEqual(ok(await o2.post("/payments", P(b2.id), key), 201).id, r[0].body.id);
  fails(await o.post("/payments", P(b.id), { "Idempotency-Key": "x".repeat(101) }), 400, "VALIDATION_FAILED");
});
test("parallel payments never pay more than the bill", async () => {
  const o = await owner(), b = await bill((await home(o)).flat);
  const r = await Promise.all([1, 2, 3, 4].map(() => o.post("/payments", P(b.id, { amount: 6000 }))));
  assert.deepEqual(r.map((x) => x.status).sort(), [201, 201, 400, 400]);
  assert.equal(await inv(b.id), "12000.00 PARTIAL");
});
test("checks: invoice, mode, amount, future date, role and organization", async () => {
  const o = await owner(), b = await bill((await home(o)).flat), other = await owner();
  fails(await o.post("/payments", { amount: 1, mode: "CASH" }), 400, "VALIDATION_FAILED", "invoiceId");
  fails(await o.post("/payments", P(b.id, { mode: "ONLINE" })), 400, "VALIDATION_FAILED", "mode");
  fails(await o.post("/payments", P(b.id, { amount: 0 })), 400, "VALIDATION_FAILED", "amount");
  fails(await o.post("/payments", P(b.id, { paidOn: "2026-12-11" })), 400, "VALIDATION_FAILED", "paidOn");
  fails(await other.post("/payments", P(b.id)), 404, "NOT_FOUND");
  assert.equal(await inv(b.id), "0.00 UNPAID");
});
test("an earlier date is stored at noon in India and numbers the receipt by that date's year", async () => {
  const o = await owner(), b = await bill((await home(o)).flat);
  const p = ok(await o.post("/payments", P(b.id, { paidOn: "2026-03-31", note: " adv " })), 201);
  assert.equal(p.receiptNo, "RCP/2025-26/0001");
  const r = await row(db`select paid_at, note from payments where id = ${p.id}`);
  assert.deepEqual([r.paidAt.toISOString(), r.note], ["2026-03-31T06:30:00.000Z", "adv"]);
});
test("a wrong payment is reversed once, the bill is open again and nothing is deleted", async () => {
  const o = await owner(), b = await bill((await home(o)).flat), p = ok(await o.post("/payments", P(b.id)), 201);
  fails(await o.post(`/payments/${p.id}/reverse`, { reason: "no" }), 400, "VALIDATION_FAILED", "reason");
  const rs = await Promise.all([1, 2].map(() => o.post(`/payments/${p.id}/reverse`, { reason: " cheque bounced " })));
  assert.deepEqual(rs.map((x) => x.status).sort(), [201, 409]);
  fails(rs.find((x) => x.status === 409)!, 409, "ALREADY_REVERSED");
  const r = rs.find((x) => x.status === 201)!.body;
  assert.deepEqual([r.type, r.amount, r.receiptNo], ["REVERSAL", 5000, null]);
  const saved = await row(db`select note, reference from payments where id = ${r.id}`);
  assert.deepEqual(saved, { note: "cheque bounced", reference: p.receiptNo });
  assert.equal(await inv(b.id), "0.00 UNPAID");
  fails(await o.post(`/payments/${r.id}/reverse`, { reason: "again" }), 409, "NOT_REVERSIBLE");
  fails(await (await owner()).post(`/payments/${p.id}/reverse`, { reason: "other" }), 404, "NOT_FOUND");
});
test("deposit money: part, not more than agreed, and reversed", async () => {
  const o = await owner(), h = await home(o), dep = () => row(db`select received, status from deposits where lease_id = ${h.lease}`);
  const p = ok(await o.post(`/leases/${h.lease}/deposit-payments`, { amount: 20000, mode: "BANK" }), 201);
  assert.deepEqual([p.type, p.invoiceId, p.receiptNo], ["DEPOSIT", null, "RCP/2026-27/0001"]);
  fails(await o.post(`/leases/${h.lease}/deposit-payments`, { amount: 10001, mode: "BANK" }), 400, "AMOUNT_EXCEEDS_DEPOSIT", "amount");
  assert.deepEqual(await dep(), { received: "20000.00", status: "HELD" });
  ok(await o.post(`/payments/${p.id}/reverse`, { reason: "mistake" }), 201);
  assert.deepEqual(await dep(), { received: "0.00", status: "PENDING" });
  fails(await (await owner()).post(`/leases/${h.lease}/deposit-payments`, { amount: 1, mode: "CASH" }), 404, "NOT_FOUND");
});
test("move-out: dues from the deposit oldest first, deductions kept, the rest refunded, later bills cancelled, invites closed", async () => {
  const o = await owner(), h = await home(o), b = await bill(h.flat);
  ok(await o.post(`/leases/${h.lease}/deposit-payments`, { amount: 30000, mode: "BANK" }), 201);
  ok(await o.post("/invoices/generate", { period: "2027-01" }));
  ok(await o.post("/payments", P(b.id)), 201);
  const d = await row(db`select id from deposits where lease_id = ${h.lease}`);
  ok(await o.put(`/deposits/${d.id}/deductions`, [{ label: "Paint", amount: 2500.5 }]), 204);
  await db`insert into resident_invites ${db({ orgId: o.org, occupantId: h.occupant, flatId: h.flat, name: "Ravi", phone: "+919812300001" })}`;
  fails(await o.get(`/leases/${h.lease}/settlement`), 409, "LEASE_NOT_ENDED");
  const s = ok(await o.post(`/leases/${h.lease}/move-out`, { endDate: "2026-12-31", refundMode: "UPI" }));
  assert.deepEqual(s, { leaseId: h.lease, depositHeld: 30000, deductions: [{ label: "Paint", amount: 2500.5 }], duesPaidFromDeposit: 10000, refund: 17499.5, advanceReturned: 0, duesLeft: 0 });
  assert.deepEqual((await db`select period, status from invoices where flat_id = ${h.flat} order by period`).map((x) => x.period + x.status), ["2026-12PAID", "2027-01CANCELLED"]);
  assert.deepEqual((await db`select type, mode, amount from payments where flat_id = ${h.flat} order by receipt_no`).map((x) => `${x.type} ${x.mode} ${x.amount}`),
    ["DEPOSIT BANK 30000.00", "INVOICE CASH 5000.00", "INVOICE DEPOSIT 10000.00", "REFUND UPI 17499.50"]);
  assert.deepEqual(await row(db`select refunded, status from deposits where id = ${d.id}`), { refunded: "17499.50", status: "SETTLED" });
  assert.ok((await row(db`select revoked_at from resident_invites where occupant_id = ${h.occupant}`)).revokedAt);
  assert.equal((await row(db`select status from flats where id = ${h.flat}`)).status, "VACANT");
  const pdf = await o.get(`/leases/${h.lease}/settlement`);
  assert.deepEqual([pdf.status, pdf.headers.get("content-type"), new TextDecoder().decode(pdf.bytes.slice(0, 5))], [200, "application/pdf", "%PDF-"]);
  fails(await o.post(`/leases/${h.lease}/move-out`, { endDate: "2026-12-31", refundMode: "UPI" }), 409, "LEASE_NOT_ACTIVE");
  const used = await row(db`select id from payments where flat_id = ${h.flat} and mode = 'DEPOSIT'`);
  fails(await o.post(`/payments/${used.id}/reverse`, { reason: "nope" }), 409, "NOT_REVERSIBLE");
});
test("move-out with too little deposit leaves the dues; deductions above the deposit change nothing", async () => {
  const o = await owner(), h = await home(o), d = await row(db`select id from deposits where lease_id = ${h.lease}`);
  ok(await o.post(`/leases/${h.lease}/deposit-payments`, { amount: 4000, mode: "BANK" }), 201);
  ok(await o.put(`/deposits/${d.id}/deductions`, [{ label: "Paint", amount: 4001 }]), 204);
  const go = () => o.post(`/leases/${h.lease}/move-out`, { endDate: "2026-12-20", refundMode: "CASH" });
  fails(await go(), 400, "DEDUCTIONS_EXCEED_DEPOSIT");
  assert.equal((await row(db`select status from leases where id = ${h.lease}`)).status, "ACTIVE");
  ok(await o.put(`/deposits/${d.id}/deductions`, [{ label: "Paint", amount: 1000 }]), 204);
  const s = ok(await go());
  assert.deepEqual([s.duesPaidFromDeposit, s.refund, s.duesLeft], [3000, 0, 12000]);
});
test("receipt PDF; a reversal has none; another organization gets 404", async () => {
  const o = await owner(), b = await bill((await home(o)).flat), p = ok(await o.post("/payments", P(b.id)), 201);
  const r = await o.get(`/payments/${p.id}/receipt`);
  assert.deepEqual([r.status, r.headers.get("content-disposition")], [200, 'inline; filename="RCP-2026-27-0001.pdf"']);
  const v = ok(await o.post(`/payments/${p.id}/reverse`, { reason: "wrong" }), 201);
  fails(await o.get(`/payments/${v.id}/receipt`), 404, "NOT_FOUND");
  fails(await (await owner()).get(`/payments/${p.id}/receipt`), 404, "NOT_FOUND");
});
test("a recorded payment queues one receipt SMS; a plan without reminders sends none", async () => {
  const o = await owner("Asha Homes"), h = await home(o), b = await bill(h.flat);
  ok(await o.post("/payments", P(b.id)), 201);
  const l = await logs(o.org);
  assert.deepEqual([l.length, l[0].template, l[0].recipient, l[0].body], [1, "RECEIPT", "+919812300001",
    `Asha Homes: received Rs 5,000.00 for ${b.invoiceNo}. Receipt RCP/2026-27/0001. Balance Rs 10,000.00.`]);
  await db`update organizations set plan_code = 'FREE' where id = ${o.org}`;
  ok(await o.post("/payments", P(b.id)), 201);
  assert.equal((await logs(o.org)).length, 1);
});
test("an online payment is recorded once, also when webhook and app come together", async () => {
  const o = await owner(), h = await home(o), b = await bill(h.flat);
  const r = await Promise.all([1, 2, 3].map(() => recordOnline(o.org, b.id, 1500000, "pay_A" + b.id)));
  assert.equal(new Set(r.flat().map((x) => x.id)).size, 1);
  assert.equal(r.flat().length, 3);
  assert.equal(await inv(b.id), "15000.00 PAID");
  const d = await Promise.all([1, 2].map(async () => recordOnlineDeposit(o.org, (await row(db`select id from deposits where lease_id = ${h.lease}`)).id, h.lease, 3000000, "pay_D" + b.id)));
  assert.equal(d[0][0].id, d[1][0].id);
  assert.equal((await row(db`select received from deposits where lease_id = ${h.lease}`)).received, "30000.00");
});
test("pay all dues: oldest bill first, one receipt per bill", async () => {
  const o = await owner(), h = await home(o);
  ok(await o.post("/invoices/generate", { period: "2027-01" }));
  const r = await recordOnlineDues(o.org, h.flat, h.occupant, 2000000, "pay_X" + h.flat);
  assert.deepEqual(r.map((x) => x.amount), [15000, 5000]);
  assert.deepEqual((await db`select status from invoices where flat_id = ${h.flat} order by period`).map((x) => x.status), ["PAID", "PARTIAL"]);
  assert.equal((await recordOnlineDues(o.org, h.flat, h.occupant, 2000000, "pay_X" + h.flat)).length, 2);
});
