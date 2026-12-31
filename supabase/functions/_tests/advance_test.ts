// P1-PAY-11 advance rent: one receipt for the money, open bills first, the rest pays the next bills by itself, counted once.
import { assert, bill, db, fails, home, logs, ok, owner, row, setToday, TENANT, test } from "./kit.ts";

setToday("2026-12-10");
type O = Awaited<ReturnType<typeof owner>>;
const left = async (occupant: string) => Number((await db`select coalesce(sum(left_amount), 0) as n from v_advance where occupant_id = ${occupant}`)[0].n);
const bills = async (flatId: string) => (await db`select coalesce(period, kind) as p, amount_paid, status from invoices where flat_id = ${flatId} order by due_date, invoice_no`).map((i) => `${i.p} ${Number(i.amountPaid)} ${i.status}`);
const income = async (o: O) => Number((await db`select coalesce(sum(amount), 0) as n from v_income where org_id = ${o.org}`)[0].n);
const give = (o: O, lease: string, amount: number, over = {}) => o.post(`/leases/${lease}/advance-payments`, { amount, mode: "CASH", ...over });
const next = (o: O, period: string) => o.post("/invoices/generate", { period });

test("3 months together: this bill is paid, the rest is kept and pays the next bills by itself", async () => {
  const o = await owner("Asha Homes"), h = await home(o), b = await bill(h.flat);
  fails(await o.post("/payments", { invoiceId: b.id, amount: 40000, mode: "UPI" }), 400, "AMOUNT_EXCEEDS_DUE", "amount"); // an old app, or a typing mistake
  const p = ok(await o.post("/payments", { invoiceId: b.id, amount: 40000, mode: "UPI", advance: true }), 201);
  assert.deepEqual([p.type, p.amount, p.receiptNo, p.kept, p.bills], ["ADVANCE", 40000, "RCP/2026-27/0001", 25000, [{ no: b.invoiceNo, amount: 15000 }]]);
  assert.deepEqual([await left(h.occupant), await income(o)], [25000, 40000]);
  assert.match((await logs(o.org))[0].body, /^Asha Homes: received Rs 40,000\.00\. Receipt RCP\/2026-27\/0001\. .*Rs 25,000\.00/);
  ok(await next(o, "2027-01")); ok(await next(o, "2027-02"));
  assert.deepEqual(await bills(h.flat), ["2026-12 15000 PAID", "2027-01 15000 PAID", "2027-02 10000 PARTIAL"]);
  assert.deepEqual([await left(h.occupant), await income(o)], [0, 40000]); // still the money of one day
  const pdf = await o.get(`/payments/${p.id}/receipt`);
  assert.deepEqual([pdf.status, new TextDecoder().decode(pdf.bytes.slice(0, 5))], [200, "%PDF-"]);
});
test("a payment up to the bill is an ordinary payment, also with `advance`", async () => {
  const o = await owner(), h = await home(o), b = await bill(h.flat);
  const p = ok(await o.post("/payments", { invoiceId: b.id, amount: 15000, mode: "CASH", advance: true }), 201);
  assert.deepEqual([p.type, p.invoiceId, p.kept], ["INVOICE", b.id, undefined]);
});
test("an advance without an open bill; the chosen bill first, then the oldest; one receipt for a double click", async () => {
  const o = await owner(), h = await home(o);
  ok(await next(o, "2027-01"));
  const jan = await row(db`select id from invoices where flat_id = ${h.flat} and period = '2027-01'`);
  ok(await o.post("/payments", { invoiceId: jan.id, amount: 20000, mode: "CASH", advance: true }), 201);
  assert.deepEqual(await bills(h.flat), ["2026-12 5000 PARTIAL", "2027-01 15000 PAID"]);
  const key = { "Idempotency-Key": "adv" }, body = { amount: 30000, mode: "CASH" }, path = `/leases/${h.lease}/advance-payments`;
  const r = await Promise.all([1, 2, 3].map(() => o.post(path, body, key)));
  assert.deepEqual(new Set(r.map((x) => `${ok(x, 201).id} ${x.body.kept}`)).size, 1);
  assert.deepEqual([await left(h.occupant), await income(o)], [20000, 50000]);
  fails(await (await owner()).post(path, body), 404, "NOT_FOUND");
  fails(await o.post(path, { ...body, amount: 0 }), 400, "VALIDATION_FAILED", "amount");
});
test("a bill and an advance saved at the same moment always meet", async () => {
  for (let i = 0; i < 6; i++) {
    const o = await owner(), h = await home(o), b = await bill(h.flat);
    ok(await o.post("/payments", { invoiceId: b.id, amount: 15000, mode: "CASH" }), 201);
    await Promise.all([next(o, "2027-01"), give(o, h.lease, 15000)]);
    assert.deepEqual([await left(h.occupant), (await bills(h.flat))[1]], [0, "2027-01 15000 PAID"]);
  }
});
test("a wrong advance is reversed: its bills open again; what it paid cannot be reversed alone", async () => {
  const o = await owner(), h = await home(o), p = ok(await give(o, h.lease, 40000), 201);
  ok(await next(o, "2027-01"));
  const use = (await db`select id from payments where advance_id = ${p.id}`)[0];
  fails(await o.post(`/payments/${use.id}/reverse`, { reason: "wrong" }), 409, "NOT_REVERSIBLE");
  ok(await o.post(`/payments/${p.id}/reverse`, { reason: "typed one zero too many" }), 201);
  assert.deepEqual(await bills(h.flat), ["2026-12 0 UNPAID", "2027-01 0 UNPAID"]);
  assert.deepEqual([await left(h.occupant), await income(o)], [0, 0]);
  fails(await o.post(`/payments/${p.id}/reverse`, { reason: "again" }), 409, "ALREADY_REVERSED");
});
test("cancelling a bill gives its advance back, which then pays the other open bills", async () => {
  const o = await owner(), h = await home(o), b = await bill(h.flat);
  ok(await give(o, h.lease, 15000), 201);
  ok(await next(o, "2027-01"));
  ok(await o.post(`/invoices/${b.id}/cancel`, { reason: "wrong bill" }), 204);
  assert.deepEqual(await bills(h.flat), ["2026-12 0 CANCELLED", "2027-01 15000 PAID"]);
  assert.equal(await left(h.occupant), 0);
});
test("a light bill is paid from the advance; deleting the reading gives the money back", async () => {
  const o = await owner(), h = await home(o), read = (reading: number) => o.post("/meter-readings", { flatId: h.flat, reading, readOn: "2026-12-10", rate: 10, bill: true });
  ok(await give(o, h.lease, 20000), 201);
  ok(await read(100), 201);
  const m = ok(await read(150), 201);
  assert.equal((await row(db`select status from invoices where id = ${m.invoiceId}`)).status, "PAID");
  assert.equal(await left(h.occupant), 4500);
  ok(await o.del(`/meter-readings/${m.id}`), 204);
  assert.equal(await left(h.occupant), 5000);
});
test("move-out: later months are given back, the advance pays what is open, the rest is returned", async () => {
  const o = await owner(), h = await home(o);
  ok(await give(o, h.lease, 50000), 201);
  ok(await next(o, "2027-01"));
  const s = ok(await o.post(`/leases/${h.lease}/move-out`, { endDate: "2026-12-31", refundMode: "UPI" }));
  assert.deepEqual([s.advanceReturned, s.refund, s.duesLeft], [35000, 0, 0]);
  assert.deepEqual(await bills(h.flat), ["2026-12 15000 PAID", "2027-01 0 CANCELLED"]);
  assert.deepEqual([await left(h.occupant), await income(o)], [0, 15000]);
  assert.equal((await o.get(`/leases/${h.lease}/settlement`)).status, 200);
  const p = await row(db`select id from payments where occupant_id = ${h.occupant} and type = 'ADVANCE'`), back = await row(db`select id from payments where occupant_id = ${h.occupant} and type = 'REFUND'`);
  assert.equal((await o.get(`/payments/${back.id}/receipt`)).status, 200);
  fails(await o.post(`/payments/${p.id}/reverse`, { reason: "too late" }), 409, "ADVANCE_RETURNED");
  fails(await give(o, h.lease, 100), 409, "LEASE_NOT_ACTIVE");
  // the next tenant of the flat never pays with this money
  const n = ok(await o.post("/occupants/onboard", { flatId: h.flat, ...TENANT, phone: "+919812300777", startDate: "2027-01-01" }), 201);
  assert.equal(await left(n.occupantId), 0);
});
test("reports count the money once and the flat ledger shows the advance as money in hand", async () => {
  const o = await owner(), h = await home(o), q = "from=2026-12-01&to=2027-01-31";
  ok(await give(o, h.lease, 40000), 201);
  ok(await next(o, "2027-01"));
  assert.deepEqual(ok(await o.get(`/reports/collection?${q}`)).rows.map((r: any[]) => r[5]), [40000]);
  assert.deepEqual(ok(await o.get(`/reports/income-expense?${q}`)).rows.map((r: any[]) => r[1]), [40000, 0]);
  assert.equal(ok(await o.get(`/reports/ledger?${q}&flatId=${h.flat}`)).rows.at(-1)[5], -10000);
});
