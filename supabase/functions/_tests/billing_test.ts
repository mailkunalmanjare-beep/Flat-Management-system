// Ported from BillingDevDbTests and OnboardingLocalDbTests; plus the rules of BillingService. Pure money rules: money_test.ts.
import { assert, db, fails, flat, home, ok, owner, type Owner, row, setToday, test } from "./kit.ts";
import { tx } from "../_shared/db.ts";
import { paise } from "../_shared/money.ts";
import { applyPayment, closeAfterMoveOut, generateFor, openInvoices, orgsToBill, unapplyPayment } from "../_shared/billing.ts";

const TODAY = "2026-12-10";
setToday(TODAY);
const bills = (flatId: string) => db`select kind, period, due_date, total, status from invoices where flat_id = ${flatId} order by invoice_no`.then((r) => r.map((x) => Object.values(x).join(" ")));
const lines = async (flatId: string, period: string) => (await db`select i.charge_type, i.qty, i.rate, i.amount from invoice_items i join invoices v on v.id = i.invoice_id
  where v.flat_id = ${flatId} and v.period = ${period} order by v.invoice_no, i.charge_type`).map((x) => Object.values(x).join(" "));
const C = (flatId: string, over = {}) => ({ flatId, chargeType: "MAINTENANCE", calc: "FIXED", rate: 1200, activeFrom: "2026-12-01", ...over });
const generate = async (o: Owner, period: string, propertyId: string | null = null) => ok(await o.post("/invoices/generate", { period, propertyId }));

test("'Generate now' twice makes one bill per lease, with the lease's own day and grace", async () => {
  const o = await owner(), h = await home(o, { dueDay: 12, graceDays: 1 });
  assert.deepEqual(await generate(o, "2027-01"), { created: 1, alreadyBilled: 0, errors: [] });
  assert.deepEqual(await generate(o, "2027-01"), { created: 0, alreadyBilled: 1, errors: [] });
  assert.deepEqual(await bills(h.flat), ["MONTHLY 2026-12 2026-12-12 15000.00 UNPAID", "MONTHLY 2027-01 2027-01-12 15000.00 UNPAID"]);
  assert.equal((await row(db`select grace_days from invoices where flat_id = ${h.flat} and period = '2027-01'`)).graceDays, 1);
});
test("parallel runs never bill a month twice and leave no gap in the numbers", async () => {
  const o = await owner(), h = await home(o);
  for (let i = 0; i < 4; i++) await home(o);
  const r = await Promise.all([1, 2, 3].map(() => generate(o, "2027-02")));
  assert.deepEqual([r.reduce((s, x) => s + x.created, 0), r.flatMap((x) => x.errors)], [5, []]);
  assert.equal((await bills(h.flat)).length, 2);
  assert.deepEqual((await db`select invoice_no from invoices where org_id = ${o.org} order by 1`).map((x) => x.invoiceNo), Array.from({ length: 10 }, (_, i) => `INV/2026-27/${String(i + 1).padStart(4, "0")}`));
});
test("one property only; another organization's property is 404", async () => {
  const o = await owner(), a = await home(o), b = await home(o);
  assert.equal((await generate(o, "2027-01", a.propertyId)).created, 1);
  assert.equal((await bills(b.flat)).length, 1);
  fails(await (await owner()).post("/invoices/generate", { period: "2027-01", propertyId: a.propertyId }), 404, "NOT_FOUND");
  fails(await o.post("/invoices/generate", { period: "2027-13" }), 400, "VALIDATION_FAILED", "period");
});
test("the nightly job bills lead days before each payment day, for plans with automatic invoices", async () => {
  const o = await owner(), a = await home(o, { dueDay: 5 }), b = await home(o, { dueDay: 20 }), free = await owner(), c = await home(free);
  await db`update organizations set plan_code = 'FREE' where id = ${free.org}`;
  const run = async (d: string) => { setToday(d); return await generateFor(o.org); };
  try {
    assert.deepEqual(await run("2026-12-14"), { created: 0, alreadyBilled: 1, errors: [] });
    assert.deepEqual(await run("2026-12-15"), { created: 1, alreadyBilled: 1, errors: [] }); // b: 20 − 5 days
    assert.deepEqual(await run("2026-12-31"), { created: 1, alreadyBilled: 2, errors: [] }); // a: January, due on the 5th
    assert.deepEqual(await bills(a.flat), [`MONTHLY 2026-12 ${TODAY} 15000.00 UNPAID`, "MONTHLY 2027-01 2027-01-05 15000.00 UNPAID"]);
    assert.deepEqual(await bills(b.flat), ["MONTHLY 2026-12 2026-12-20 15000.00 UNPAID"]);
    const orgs = await orgsToBill();
    assert.deepEqual([orgs.includes(o.org), orgs.includes(free.org), (await bills(c.flat)).length], [true, false, 1]);
  } finally {
    setToday(TODAY);
  }
});
test("a new charge is billed at once for months that already have their rent bill", async () => {
  const o = await owner(), h = await home(o);
  await generate(o, "2027-01");
  const r = ok(await o.post("/charges", C(h.flat, { label: " Society " })), 201);
  assert.deepEqual(r.billedNow, ["2026-12", "2027-01"]);
  assert.deepEqual((await bills(h.flat)).slice(2), [`ADHOC 2026-12 ${TODAY} 1200.00 UNPAID`, "ADHOC 2027-01 2027-01-05 1200.00 UNPAID"]);
  await generate(o, "2027-02");
  assert.deepEqual(await lines(h.flat, "2027-02"), ["MAINTENANCE 1.000 1200.00 1200.00", "RENT 1.000 15000.00 15000.00"]);
  assert.equal((await db`select description from invoice_items i join invoices v on v.id = i.invoice_id where v.flat_id = ${h.flat} and charge_type = 'MAINTENANCE' order by v.invoice_no limit 1`)[0].description, "Society Dec 2026");
});
test("charges: per sq ft, per unit, ended, edited and removed", async () => {
  const o = await owner(), h = await home(o);
  const a = ok(await o.post("/charges", C(h.flat, { calc: "PER_SQFT", rate: 2.5, activeFrom: "2027-01-01" })), 201);
  assert.deepEqual(a.billedNow, []);
  ok(await o.post("/charges", C(h.flat, { chargeType: "WATER", calc: "PER_UNIT", rate: 20 })), 201);
  const p = ok(await o.post("/charges", C(h.flat, { chargeType: "PARKING", rate: 500, activeFrom: "2027-01-01", activeTo: "2027-01-31" })), 201).id;
  await generate(o, "2027-01");
  assert.deepEqual(await lines(h.flat, "2027-01"), ["MAINTENANCE 1.000 2387.50 2387.50", "PARKING 1.000 500.00 500.00", "RENT 1.000 15000.00 15000.00"]);
  await generate(o, "2027-02");
  assert.equal((await lines(h.flat, "2027-02")).length, 2);
  ok(await o.put("/charges/" + p, C(h.flat, { chargeType: "PARKING", rate: 600, activeFrom: "2027-03-01" })), 204);
  ok(await o.del("/charges/" + a.id), 204);
  await generate(o, "2027-03");
  assert.deepEqual(await lines(h.flat, "2027-03"), ["PARKING 1.000 600.00 600.00", "RENT 1.000 15000.00 15000.00"]);
  fails(await o.post("/charges", C(h.flat, { activeTo: "2026-11-30" })), 400, "VALIDATION_FAILED", "activeTo");
  fails(await o.post("/charges", C(h.flat, { chargeType: "RENT" })), 400, "VALIDATION_FAILED", "chargeType");
  fails(await o.put("/charges/" + p, C((await flat(o)).id)), 404, "NOT_FOUND");
  const x = await owner();
  fails(await x.post("/charges", C(h.flat)), 404, "NOT_FOUND");
  fails(await x.put("/charges/" + p, C((await flat(x)).id)), 404, "NOT_FOUND");
  fails(await x.del("/charges/" + p), 404, "NOT_FOUND");
});
const ITEM = { chargeType: "ELECTRICITY", description: " Meter ", qty: "12.5", rate: "7.35" };
test("a bill made by hand", async () => {
  const o = await owner(), h = await home(o), empty = await flat(o);
  const A = { flatId: h.flat, dueDate: "2026-12-15", period: "2026-12", items: [ITEM, { ...ITEM, chargeType: "OTHER", qty: 1, rate: 100 }] };
  const id = ok(await o.post("/invoices", A), 201).id;
  assert.deepEqual(await row(db`select kind, period, total, due_date, lease_id, grace_days from invoices where id = ${id}`), { kind: "ADHOC", period: "2026-12", total: "191.88", dueDate: "2026-12-15", leaseId: h.lease, graceDays: 3 });
  assert.deepEqual((await row(db`select qty, rate, amount, description from invoice_items where invoice_id = ${id} and charge_type = 'ELECTRICITY'`)), { qty: "12.500", rate: "7.35", amount: "91.88", description: "Meter" });
  const e = ok(await o.post("/invoices", { ...A, flatId: empty.id, period: null }), 201).id;
  assert.deepEqual(await row(db`select period, lease_id, occupant_id from invoices where id = ${e}`), { period: null, leaseId: null, occupantId: null });
  fails(await o.post("/invoices", { ...A, dueDate: "2026-12-09" }), 400, "VALIDATION_FAILED", "dueDate");
  fails(await o.post("/invoices", { ...A, items: [] }), 400, "VALIDATION_FAILED", "items");
  fails(await o.post("/invoices", { ...A, items: [{ ...ITEM, qty: 0 }] }), 400, "VALIDATION_FAILED", "items[0].qty");
  fails(await (await owner()).post("/invoices", A), 404, "NOT_FOUND");
});
test("cancel needs a reason and no payments; the month is not billed again", async () => {
  const o = await owner(), h = await home(o), id = (await row(db`select id from invoices where flat_id = ${h.flat}`)).id, u = `/invoices/${id}/cancel`;
  fails(await o.post(u, { reason: "x" }), 400, "VALIDATION_FAILED", "reason");
  fails(await (await owner()).post(u, { reason: "wrong rent" }), 404, "NOT_FOUND");
  await tx(o.id, (sql) => applyPayment(sql, o.org, id, paise(100)));
  fails(await o.post(u, { reason: "wrong rent" }), 409, "INVOICE_HAS_PAYMENTS");
  await tx(o.id, (sql) => unapplyPayment(sql, o.org, id, paise(100)));
  ok(await o.post(u, { reason: " wrong rent " }), 204);
  assert.deepEqual(await row(db`select status, cancel_reason, cancelled_at is not null as at from invoices where id = ${id}`), { status: "CANCELLED", cancelReason: "wrong rent", at: true });
  fails(await o.post(u, { reason: "again" }), 409, "ALREADY_CANCELLED");
  assert.deepEqual(await generate(o, "2026-12"), { created: 0, alreadyBilled: 1, errors: [] });
});
test("payments on an invoice: never more than the balance, status follows", async () => {
  const o = await owner(), h = await home(o), id = (await row(db`select id from invoices where flat_id = ${h.flat}`)).id;
  const pay = (p: number) => tx(o.id, (sql) => applyPayment(sql, o.org, id, p));
  const i = await pay(paise(5000));
  assert.deepEqual([i.status, i.amountPaid, i.balance], ["PARTIAL", 500000, 1000000]);
  await assert.rejects(pay(1000001), (e: any) => e.code === "AMOUNT_EXCEEDS_DUE" && e.message === "Payment is more than the balance (₹10,000.00). Enter ₹10,000.00 or less.");
  const two = await Promise.allSettled([pay(1000000), pay(1000000)]);
  assert.deepEqual(two.map((r) => r.status).sort(), ["fulfilled", "rejected"]);
  assert.equal((await openInvoices(o.org, h.flat)).length, 0);
  await assert.rejects(pay(1), (e: any) => e.code === "INVOICE_NOT_PAYABLE");
  setToday("2026-12-14");
  assert.equal((await tx(o.id, (sql) => unapplyPayment(sql, o.org, id, 1000000))).status, "OVERDUE");
  setToday(TODAY);
});
test("move-out cancels only unpaid monthly bills of later months", async () => {
  const o = await owner(), h = await home(o);
  await generate(o, "2027-01");
  await generate(o, "2027-02");
  const jan = (await row(db`select id from invoices where flat_id = ${h.flat} and period = '2027-01'`)).id;
  await tx(o.id, (sql) => applyPayment(sql, o.org, jan, 100));
  await tx(o.id, (sql) => closeAfterMoveOut(sql, o.org, h.flat, "2026-12-20"));
  assert.deepEqual((await db`select period, status, cancel_reason from invoices where flat_id = ${h.flat} order by period`).map((r) => Object.values(r).join("|")),
    ["2026-12|UNPAID|", "2027-01|PARTIAL|", "2027-02|CANCELLED|Moved out on 20 Dec 2026"]);
});
test("invoice PDF, for the own organization only", async () => {
  const o = await owner(), h = await home(o), id = (await row(db`select id from invoices where flat_id = ${h.flat}`)).id;
  const r = await o.get(`/invoices/${id}/pdf`);
  assert.equal(new TextDecoder().decode(r.bytes.slice(0, 5)), "%PDF-");
  assert.equal(r.headers.get("content-disposition"), 'inline; filename="INV-2026-27-0001.pdf"');
  fails(await (await owner()).get(`/invoices/${id}/pdf`), 404, "NOT_FOUND");
});
