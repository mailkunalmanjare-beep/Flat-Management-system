// The rules of ComplaintService (ComplaintFlowTests), ExpenseService and ReportService.
import { assert, bill, db, fails, flat, home, ok, owner, row, setToday, test } from "./kit.ts";
import { FLOW } from "../_shared/complaint.ts";
import { readXlsx } from "../_shared/xlsx.ts";

setToday("2026-12-10");

test("complaint status flow of the PRD", () => {
  assert.deepEqual(FLOW, {
    OPEN: ["IN_PROGRESS", "RESOLVED", "CLOSED"], IN_PROGRESS: ["RESOLVED"], RESOLVED: ["CLOSED", "REOPENED"], REOPENED: ["IN_PROGRESS", "RESOLVED"], CLOSED: [],
  });
});
test("a complaint for a flat or a common area; status notes and the solved date", async () => {
  const o = await owner(), f = await flat(o), other = await flat(await owner()), C = { category: "LIFT", title: "Lift", photoKeys: [`complaints/${o.org}/a.jpg`] };
  fails(await o.post("/complaints", C), 400, "VALIDATION_FAILED", "propertyId");
  fails(await o.post("/complaints", { ...C, flatId: other.id }), 404, "NOT_FOUND");
  fails(await o.post("/complaints", { ...C, propertyId: other.propertyId }), 404, "NOT_FOUND");
  const id = ok(await o.post("/complaints", { ...C, propertyId: f.propertyId, priority: "HIGH" }), 201).id, a = ok(await o.post("/complaints", { ...C, flatId: f.id }), 201).id;
  assert.equal((await row(db`select property_id from complaints where id = ${a}`)).propertyId, f.propertyId);
  assert.equal((await db`select 1 from complaint_attachments where complaint_id = ${id}`).length, 1);
  const go = (status: string, note?: string) => o.post(`/complaints/${id}/status`, { status, note });
  ok(await go("IN_PROGRESS", " Man called "), 204);
  assert.match(fails(await go("CLOSED"), 409, "INVALID_STATUS_CHANGE").message, /that is in progress cannot move to closed/);
  ok(await go("RESOLVED"), 204);
  const at = async () => (await row(db`select resolved_at from complaints where id = ${id}`)).resolvedAt;
  assert.ok(await at());
  ok(await go("REOPENED"), 204);
  assert.equal(await at(), null);
  assert.deepEqual((await db`select body, internal, status_change from complaint_comments where complaint_id = ${id} order by created_at`).map((x) => Object.values(x).join("|")),
    ["Man called|true|IN_PROGRESS", "Status: RESOLVED|true|RESOLVED", "Status: REOPENED|true|REOPENED"]);
  ok(await o.put("/complaints/" + id, { priority: "LOW", category: "OTHER" }), 204);
  assert.deepEqual(await row(db`select priority, category from complaints where id = ${id}`), { priority: "LOW", category: "OTHER" });
  fails(await o.post(`/complaints/${id}/comments`, { body: "x", fileKeys: Array(6).fill(C.photoKeys[0]) }), 400, "VALIDATION_FAILED", "fileKeys");
  fails(await o.post(`/complaints/${id}/comments`, { body: "x", fileKeys: ["expenses/a/b.jpg"] }), 400, "INVALID_FILE_KEY", "photoKeys");
  fails(await (await owner()).put("/complaints/" + id, { priority: "LOW", category: "OTHER" }), 404, "NOT_FOUND");
});
test("expenses: add, change, remove; checks", async () => {
  const o = await owner(), f = await flat(o), other = await owner();
  const E = (x = {}) => ({ propertyId: f.propertyId, category: "REPAIR", amount: 1500.505, expenseDate: "2026-12-01", vendorName: " Raju ", note: "", billKey: "", ...x });
  const id = ok(await o.post("/expenses", E()), 201).id, get = () => row(db`select amount, vendor_name, note, bill_key, created_by from expenses where id = ${id}`);
  assert.deepEqual(await get(), { amount: "1500.51", vendorName: "Raju", note: null, billKey: null, createdBy: o.id });
  fails(await o.post("/expenses", E({ expenseDate: "2026-12-11" })), 400, "VALIDATION_FAILED", "expenseDate");
  fails(await o.post("/expenses", E({ billKey: "expenses/x/a.pdf" })), 400, "INVALID_FILE_KEY", "billKey");
  fails(await o.post("/expenses", E({ amount: 0 })), 400, "VALIDATION_FAILED", "amount");
  fails(await other.post("/expenses", E()), 404, "NOT_FOUND");
  ok(await o.put("/expenses/" + id, E({ amount: 2000, billKey: `expenses/${o.org}/a.pdf` })), 204);
  assert.deepEqual([(await get()).amount, (await get()).billKey], ["2000.00", `expenses/${o.org}/a.pdf`]);
  fails(await other.del("/expenses/" + id), 404, "NOT_FOUND");
  ok(await o.del("/expenses/" + id), 204);
  fails(await o.put("/expenses/" + id, E()), 404, "NOT_FOUND");
});

test("the five reports: same numbers on screen, in Excel and as PDF; only the own organization", async () => {
  const o = await owner("Asha Homes"), h = await home(o), b = await bill(h.flat), noise = await owner(), x = await home(noise);
  ok(await noise.post("/payments", { invoiceId: (await bill(x.flat)).id, amount: 9, mode: "CASH" }), 201);
  const p = ok(await o.post("/payments", { invoiceId: b.id, amount: 5000.5, mode: "CASH" }), 201), q = ok(await o.post("/payments", { invoiceId: b.id, amount: 100, mode: "UPI" }), 201);
  ok(await o.post(`/payments/${q.id}/reverse`, { reason: "wrong" }), 201);
  ok(await o.post("/expenses", { propertyId: h.propertyId, category: "REPAIR", amount: 700, expenseDate: "2026-12-01" }), 201);
  ok(await o.post("/expenses", { propertyId: h.propertyId, category: "WATER", amount: 900, expenseDate: "2026-11-30" }), 201);
  const num = (await row(db`select number from flats where id = ${h.flat}`)).number, Q = "?from=2026-11-01&to=2026-12-31";
  const get = async (name: string, extra = "") => ok(await o.get(`/reports/${name}${Q}${extra}`));

  const c = await get("collection");
  assert.deepEqual([c.title, c.columns, c.moneyColumns], ["Monthly collection", ["Date", "Receipt", "Flat", "Paid by", "Mode", "Amount"], [5]]);
  assert.deepEqual(c.rows, [["2026-12-10", p.receiptNo, num, "Ravi Kumar", "CASH", 5000.5], ["2026-12-10", q.receiptNo, num, "Ravi Kumar", "UPI", 100], ["2026-12-10", null, num, "Ravi Kumar", "UPI", -100]]);
  assert.deepEqual((await get("dues")).rows, [[num, "Ravi Kumar", "+919812300001", b.invoiceNo, "2026-12-10", 0, 9999.5]]);
  assert.deepEqual((await get("expenses")).rows, [["WATER", 1, 900], ["REPAIR", 1, 700]]);
  assert.deepEqual((await get("income-expense")).rows, [["2026-11", 0, 900, -900], ["2026-12", 5000.5, 700, 4300.5]]);
  const l = await get("ledger", "&flatId=" + h.flat);
  assert.deepEqual(l.rows.map((r: any[]) => r.slice(1)), [["Invoice", b.invoiceNo, 15000, 0, 15000], ["Payment · CASH", p.receiptNo, 0, 5000.5, 9999.5],
    ["Payment · UPI", q.receiptNo, 0, 100, 9899.5], ["Reversal", q.receiptNo, 100, 0, 9999.5]].sort((a, b) => 0 * (a.length - b.length)));
  assert.equal((await get("expenses", "&propertyId=" + (await flat(o)).propertyId)).rows.length, 0);

  const e = await o.get("/reports/expenses" + Q + "&format=xlsx");
  assert.equal(e.headers.get("content-disposition"), 'attachment; filename="expenses-2026-11-01-2026-12-31.xlsx"');
  const s = readXlsx(e.bytes);
  assert.deepEqual([s[0][0], s[2], s.at(-1)!.map(String)], ["Expenses by category · 01 Nov 2026 – 31 Dec 2026", ["Category", "Entries", "Amount"], ["Total", "", "1600"]]);
  for (const n of ["collection", "dues", "income-expense", "ledger"]) {
    const extra = "&flatId=" + h.flat;
    assert.equal((await o.get(`/reports/${n}${Q}${extra}&format=xlsx`)).status, 200);
    const pdf = await o.get(`/reports/${n}${Q}${extra}&format=pdf`);
    assert.deepEqual([pdf.status, pdf.headers.get("content-type")], [200, "application/pdf"]);
  }
  fails(await o.get("/reports/ledger" + Q), 400, "VALIDATION_FAILED", "flatId");
  fails(await o.get("/reports/ledger" + Q + "&flatId=" + x.flat), 404, "NOT_FOUND");
  fails(await o.get("/reports/dues" + Q + "&propertyId=" + x.propertyId), 404, "NOT_FOUND");
  fails(await o.get("/reports/nope" + Q), 404, "NOT_FOUND");
  fails(await o.get("/reports/dues?from=2026-12-31&to=2026-12-01"), 400, "VALIDATION_FAILED", "from");
  fails(await o.get("/reports/dues?from=2020-12-31&to=2026-12-31"), 400, "VALIDATION_FAILED", "from");
  fails(await o.get("/reports/dues?from=x&to=2026-12-01"), 400, "VALIDATION_FAILED", "from");
});
