// Light bills (P3-OPR-06, ADR-049).
import { assert, db, fails, files, flat, home, json, net, ok, type Owner, owner, resident, row, sent, setToday, TENANT, test, vars } from "./kit.ts";
import { PDFDocument } from "npm:pdf-lib@1.17.1";
import { isCode, withCheck } from "../_shared/meter.ts";

setToday("2026-12-10");
const inv = (id: string) => row(db`select i.kind, i.period, i.total, i.due_date, i.status, i.occupant_id, x.charge_type, x.description, x.qty, x.rate from invoices i join invoice_items x on x.invoice_id = i.id where i.id = ${id}`);
const R = (flatId: string, reading: number | string, over: Record<string, unknown> = {}) => ({ flatId, reading, readOn: "2026-12-10", rate: "8.5", dueDate: "2026-12-17", bill: true, ...over });
const code = async (flatId: string) => (await row(db`select meter_code from flats where id = ${flatId}`)).meterCode as string | null;

test("the sticker number catches every single wrong digit", () => {
  const c = withCheck("40718");
  assert.ok(isCode(c));
  for (let i = 0; i < 6; i++) for (let d = 1; d < 10; d++) assert.equal(isCode(c.slice(0, i) + (+c[i] + d) % 10 + c.slice(i + 1)), false);
  for (const x of ["", "12345", "1234567", "abcdef", null, 407182]) assert.equal(isCode(x), false);
});
test("first reading starts the count; the next one bills units × price to the tenant", async () => {
  const o = await owner(), h = await home(o);
  assert.deepEqual({ ...ok(await o.post("/meter-readings", R(h.flat, 1240)), 201), id: 0 }, { id: 0, invoiceId: null, units: null, amount: null });
  assert.equal((await row(db`select electricity_rate from org_settings where org_id = ${o.org}`)).electricityRate, "8.50"); // the first price is remembered
  setToday("2027-01-10");
  const m = ok(await o.post("/meter-readings", R(h.flat, "1365.5", { readOn: "2027-01-10", dueDate: "2027-01-17", rate: 9, aiReading: 1365.5 })), 201);
  assert.deepEqual([m.units, m.amount], [125.5, 1129.5]);
  assert.deepEqual(await inv(m.invoiceId), { kind: "ADHOC", period: "2027-01", total: "1129.50", dueDate: "2027-01-17", status: "UNPAID", occupantId: h.occupant,
    chargeType: "ELECTRICITY", description: "Light bill 1240 to 1365.5", qty: "125.500", rate: "9.00" });
  const { previous, units, rate, amount, aiReading, occupantId } = await row(db`select * from meter_readings where id = ${m.id}`);
  assert.deepEqual([previous, units, rate, amount, aiReading, occupantId], ["1240.00", "125.50", "9.00", "1129.50", "1365.50", h.occupant]);
  assert.equal((await row(db`select electricity_rate from org_settings where org_id = ${o.org}`)).electricityRate, "8.50");
  setToday("2026-12-10");
});
test("sent twice, even at the same moment, it bills once", async () => {
  const o = await owner(), h = await home(o);
  ok(await o.post("/meter-readings", R(h.flat, 100)), 201);
  const both = await Promise.all([o.post("/meter-readings", R(h.flat, 150)), o.post("/meter-readings", R(h.flat, 150))]);
  assert.deepEqual(both.map((r) => ok(r, 201).units).sort(), [0, 50]);
  assert.equal((await db`select 1 from invoices where flat_id = ${h.flat} and kind = 'ADHOC'`).length, 1);
});
test("a lower number is refused unless the meter is new; a new meter bills nothing", async () => {
  const o = await owner(), h = await home(o);
  ok(await o.post("/meter-readings", R(h.flat, 900)), 201);
  assert.match(fails(await o.post("/meter-readings", R(h.flat, 12)), 400, "READING_TOO_LOW", "reading").message, /last reading was 900\./);
  const m = ok(await o.post("/meter-readings", R(h.flat, 12, { newMeter: true })), 201);
  assert.deepEqual([m.units, m.invoiceId], [null, null]);
  assert.equal(ok(await o.post("/meter-readings", R(h.flat, 22)), 201).amount, 85);
});
test("no bill without a tenant or when the owner says so; price and dates are checked", async () => {
  const o = await owner(), f = await flat(o), h = await home(o);
  for (const x of [f.id, h.flat]) ok(await o.post("/meter-readings", R(x, 10, { rate: null })), 201);
  assert.deepEqual([ok(await o.post("/meter-readings", R(f.id, 20)), 201).invoiceId, (await db`select 1 from invoices where flat_id = ${f.id}`).length], [null, 0]);
  fails(await o.post("/meter-readings", R(h.flat, 20, { rate: null })), 400, "VALIDATION_FAILED", "rate");
  fails(await o.post("/meter-readings", R(h.flat, 20, { readOn: "2026-12-11" })), 400, "VALIDATION_FAILED", "readOn");
  fails(await o.post("/meter-readings", R(h.flat, 20, { readOn: "2026-12-09" })), 400, "VALIDATION_FAILED", "readOn");
  fails(await o.post("/meter-readings", R(h.flat, 20, { dueDate: "2026-12-09" })), 400, "VALIDATION_FAILED", "dueDate");
  fails(await o.post("/meter-readings", R(h.flat, -1)), 400, "VALIDATION_FAILED", "reading");
  fails(await o.post("/meter-readings", R(h.flat, 20, { photoKey: "meters/x/a.jpg" })), 400, "VALIDATION_FAILED", "photoKey");
  const m = ok(await o.post("/meter-readings", R(h.flat, 20, { bill: false, photoKey: `meters/${o.org}/a.jpg` })), 201);
  assert.deepEqual([m.units, m.invoiceId, m.amount], [10, null, null]);
});
test("a mistake: the newest reading is deleted and its unpaid bill cancelled", async () => {
  const o = await owner(), h = await home(o);
  const a = ok(await o.post("/meter-readings", R(h.flat, 100)), 201), b = ok(await o.post("/meter-readings", R(h.flat, 200)), 201);
  fails(await o.del("/meter-readings/" + a.id), 409, "NOT_LAST_READING");
  ok(await o.del("/meter-readings/" + b.id), 204);
  assert.equal((await inv(b.invoiceId)).status, "CANCELLED");
  fails(await o.del("/meter-readings/" + b.id), 404, "NOT_FOUND");
  const c = ok(await o.post("/meter-readings", R(h.flat, 120)), 201);
  assert.equal(c.units, 20);
  ok(await o.post("/payments", { invoiceId: c.invoiceId, amount: 50, mode: "CASH", paidOn: "2026-12-10" }, { "Idempotency-Key": crypto.randomUUID() }), 201);
  fails(await o.del("/meter-readings/" + c.id), 409, "INVOICE_HAS_PAYMENTS");
});
test("another owner and a tenant cannot touch it", async () => {
  const o = await owner(), h = await home(o), x = await owner(), r = await resident(o, h), m = ok(await o.post("/meter-readings", R(h.flat, 5)), 201);
  fails(await x.post("/meter-readings", R(h.flat, 6)), 404, "NOT_FOUND");
  fails(await x.del("/meter-readings/" + m.id), 404, "NOT_FOUND");
  fails(await x.get("/meters/stickers?propertyId=" + h.propertyId), 404, "NOT_FOUND");
  fails(await r.post("/meter-readings", R(h.flat, 6)), 403, "FORBIDDEN");
  fails(await r.post("/meter-readings/scan", { fileKey: "x" }), 403, "FORBIDDEN");
  ok(await x.put("/settings/electricity-rate", { rate: "7.25" }), 204);
  fails(await x.put("/settings/electricity-rate", { rate: 0 }), 400, "VALIDATION_FAILED", "rate");
  assert.deepEqual((await db`select electricity_rate from org_settings where org_id in ${db([o.org, x.org])} order by 1`).map((s) => s.electricityRate), ["7.25", "8.50"]);
});
const sheet = async (o: Owner, q: string) => {
  const r = await o.get("/meters/stickers?" + q);
  assert.equal(r.status, 200);
  return (await PDFDocument.load(r.bytes)).getPageCount();
};
test("stickers: every flat gets its own number, which never changes", async () => {
  const o = await owner(), f = await flat(o);
  for (let i = 0; i < 10; i++) await flat(o, { propertyId: f.propertyId });
  assert.equal(await sheet(o, "propertyId=" + f.propertyId), 2); // 10 a page
  const codes = (await db`select meter_code from flats where property_id = ${f.propertyId}`).map((x) => x.meterCode);
  assert.ok(new Set(codes).size === 11 && codes.every(isCode));
  const was = await code(f.id);
  assert.equal(await sheet(o, `propertyId=${f.propertyId}&flatId=${f.id}`), 1);
  assert.equal(await code(f.id), was);
  fails(await o.get("/meters/stickers"), 400, "BAD_REQUEST");
});
test("a photo gives the flat and the number; a doubt is said; the owner's other flats and other owners stay apart", async () => {
  const o = await owner(), f = await flat(o), g = await flat(o, { propertyId: f.propertyId }), other = await owner(), k = `meters/${o.org}/p.jpg`;
  await sheet(o, "propertyId=" + f.propertyId);
  files.set(k, new Uint8Array([1, 2, 3]));
  const a = (await code(f.id))!, b = (await code(g.id))!;
  let ai: Record<string, unknown> | null = { code: a, reading: 4521.5, unit: "KWH", sure: true };
  net.push((u) => u.startsWith("https://api.openai.com/") ? (ai ? json({ choices: [{ message: { content: JSON.stringify(ai) } }] }) : json({}, 500)) : undefined);
  const scan = async (qr?: string) => ok(await o.post("/meter-readings/scan", { fileKey: k, qr }));
  assert.deepEqual(await scan("FLATMETER:" + a), { flatId: f.id, reading: null, problem: "NOT_READ" }); // no key: the QR code still finds the flat
  vars.OPENAI_API_KEY = "sk-test";
  assert.deepEqual(await scan(), { flatId: f.id, reading: 4521.5, problem: null });
  assert.equal(JSON.parse(sent.findLast((s) => s.url.includes("openai"))!.body).model, "gpt-4o");
  assert.equal((await scan("FLATMETER:" + b)).flatId, g.id); // the QR code wins
  assert.equal((await scan("https://meter.example/1")).flatId, f.id);
  ai = { code: a.slice(0, 5) + (+a[5] + 1) % 10, reading: 10, unit: "KWH", sure: false };
  assert.deepEqual(await scan(), { flatId: null, reading: 10, problem: "NOT_SURE" });
  ai = { code: null, reading: 10, unit: "OTHER", sure: true };
  assert.equal((await scan()).problem, "NOT_KWH");
  ai = { code: null, reading: 2021, unit: "UNKNOWN", sure: true };
  assert.deepEqual(await scan(), { flatId: null, reading: null, problem: "NOT_READ" });
  ai = null;
  assert.deepEqual(await scan(), { flatId: null, reading: null, problem: "NOT_READ" });
  fails(await other.post("/meter-readings/scan", { fileKey: k }), 400, "VALIDATION_FAILED", "fileKey");
  files.set(`meters/${other.org}/p.jpg`, new Uint8Array([1]));
  assert.equal(ok(await other.post("/meter-readings/scan", { fileKey: `meters/${other.org}/p.jpg`, qr: "FLATMETER:" + a })).flatId, null);
});
test("a starting reading with a new tenant: no bill, and the next reading bills only from it", async () => {
  setToday("2026-12-10");
  const o = await owner(), h = await home(o, { startDate: "2026-12-05", meterReading: "1500.5", meterReadOn: "2026-11-30" }); // last month's light bill
  assert.deepEqual(await row(db`select read_on, reading, previous, units, invoice_id, occupant_id from meter_readings where flat_id = ${h.flat}`),
    { readOn: "2026-11-30", reading: "1500.50", previous: null, units: null, invoiceId: null, occupantId: h.occupant });
  assert.equal((await db`select 1 from invoices where flat_id = ${h.flat} and kind = 'ADHOC'`).length, 0);
  setToday("2027-01-02");
  const m = ok(await o.post("/meter-readings", R(h.flat, "1620.5", { readOn: "2027-01-02", dueDate: "2027-01-09" })), 201);
  assert.deepEqual([m.units, m.amount], [120, 1020]);
  setToday("2026-12-10");
  // left out: no reading; a lease for someone already in the flat takes one too
  const plain = await home(o);
  assert.equal((await db`select 1 from meter_readings where flat_id = ${plain.flat}`).length, 0);
  const f = await flat(o), x = ok(await o.post("/occupants", { flatId: f.id, name: "Asha", phone: "+919812300002", kind: "TENANT" }), 201).id;
  ok(await o.post("/leases", { flatId: f.id, occupantId: x, startDate: "2026-12-01", monthlyRent: 9000, meterReading: 42 }), 201);
  assert.deepEqual(await row(db`select read_on, reading, occupant_id from meter_readings where flat_id = ${f.id}`), { readOn: "2026-12-10", reading: "42.00", occupantId: x });
});
test("a wrong starting reading saves nothing, and its own box shows why", async () => {
  setToday("2026-12-10");
  const o = await owner(), f = await flat(o);
  ok(await o.post("/meter-readings", R(f.id, 2000, { readOn: "2026-12-01" })), 201); // read while the flat was empty
  const add = (over: object) => o.post("/occupants/onboard", { flatId: f.id, ...TENANT, ...over });
  fails(await add({ meterReading: 1900 }), 400, "READING_TOO_LOW", "meterReading");
  fails(await add({ meterReading: 2100, meterReadOn: "2026-12-11" }), 400, "VALIDATION_FAILED", "meterReadOn");
  fails(await add({ meterReading: 2100, meterReadOn: "2026-11-20" }), 400, "VALIDATION_FAILED", "meterReadOn");
  fails(await add({ meterReading: -1 }), 400, "VALIDATION_FAILED", "meterReading");
  assert.deepEqual([(await db`select 1 from occupants where flat_id = ${f.id}`).length, (await db`select 1 from meter_readings where flat_id = ${f.id}`).length], [0, 1]);
  ok(await add({ meterReading: 2000 }), 201); // the same number: nothing used while it was empty
});
test("main meter: switched on per property; units since the last main reading; only the owner's org", async () => {
  setToday("2026-12-10");
  const o = await owner(), f = await flat(o), p = f.propertyId, M = (reading: number | string, over: object = {}) => o.post("/main-meter-readings", { propertyId: p, reading, readOn: "2026-12-10", ...over });
  fails(await M(5000), 409, "NO_MAIN_METER");
  ok(await o.put(`/properties/${p}/main-meter`, { on: true }), 204);
  assert.equal((await row(db`select main_meter from properties where id = ${p}`)).mainMeter, true);
  assert.deepEqual({ ...ok(await M(5000, { readOn: "2026-12-01" }), 201), id: 0 }, { id: 0, units: null });
  fails(await M(4999), 400, "READING_TOO_LOW", "reading");
  fails(await M(5100, { readOn: "2026-11-30" }), 400, "VALIDATION_FAILED", "readOn");
  fails(await M(5100, { readOn: "2026-12-11" }), 400, "VALIDATION_FAILED", "readOn");
  const m = ok(await M("5420.5"), 201);
  assert.equal(m.units, 420.5);
  assert.equal(ok(await M(10, { newMeter: true }), 201).units, null); // a changed meter starts again
  // only the newest can be deleted
  fails(await o.del("/main-meter-readings/" + m.id), 409, "NOT_LAST_READING");
  const other = await owner("Other Rentals");
  fails(await other.put(`/properties/${p}/main-meter`, { on: false }), 404, "NOT_FOUND");
  fails(await other.post("/main-meter-readings", { propertyId: p, reading: 1, readOn: "2026-12-10" }), 404, "NOT_FOUND");
  ok(await o.put(`/properties/${p}/main-meter`, { on: false }), 204); // readings stay; new ones are refused
  fails(await M(6000), 409, "NO_MAIN_METER");
  assert.equal((await db`select 1 from main_meter_readings where property_id = ${p} and deleted_at is null`).length, 3);
});
