// Old register → tenants (P1-OCC-09): the AI reads a photo or an Excel sheet; the owner checks the rows; all are added.
import { assert, db, fails, flat, json, net, ok, owner, row, sent, setToday, test, vars } from "./kit.ts";
import { writeXlsx } from "../_shared/xlsx.ts";

setToday("2026-12-10");
let ai: unknown = null;
net.push((u) => u.startsWith("https://api.openai.com/") ? (ai ? json({ choices: [{ message: { content: JSON.stringify(ai) } }] }) : json({}, 500)) : undefined);
const file = (bytes: Uint8Array, name: string, type: string) => { const f = new FormData(); f.set("file", new File([bytes as any], name, { type })); return f; };
const PHOTO = file(new Uint8Array([255, 216, 255, 1]), "page.jpg", "image/jpeg");
const blank = { name: null, phone: null, rent: null, deposit: null, startDate: null, family: [], notes: null };

test("a register photo becomes rows: flats matched, mobiles cleaned, nothing saved yet", async () => {
  const o = await owner(), f = await flat(o, { number: "A-101" }), g = await flat(o, { propertyId: (await flat(o)).propertyId, number: "202" });
  fails(await o.post("/register/read", PHOTO), 503, "AI_NOT_READY"); // no key
  vars.OPENAI_API_KEY = "sk-test";
  ai = { rows: [
    { ...blank, flat: "a 101", name: " Ravi  Kumar ", phone: "98123 45678", rent: 12000, deposit: 24000, startDate: "2024-05-01", family: [{ name: "Sita Kumar", phone: "+91 9812300009", relation: "Wife" }] },
    { ...blank, flat: "202", name: "Asha", phone: "12345", startDate: "May 2024" },
    { ...blank, flat: "999", name: "Nobody" },
    { ...blank, flat: null, name: null }, // an empty line of the page
  ] };
  const r = ok(await o.post("/register/read", PHOTO));
  assert.deepEqual(r.rows, [
    { flatId: f.id, flat: "a 101", name: "Ravi Kumar", phone: "+919812345678", rent: 12000, deposit: 24000, startDate: "2024-05-01", family: [{ name: "Sita Kumar", phone: "+919812300009", relation: "Wife" }], notes: null },
    { flatId: g.id, flat: "202", name: "Asha", phone: "12345", rent: null, deposit: null, startDate: null, family: [], notes: null },
    { flatId: null, flat: "999", name: "Nobody", phone: null, rent: null, deposit: null, startDate: null, family: [], notes: null },
  ]);
  const asked = JSON.parse(sent.findLast((s) => s.url.includes("openai"))!.body);
  assert.equal(asked.messages[0].content[1].image_url.url.slice(0, 23), "data:image/jpeg;base64,");
  assert.equal((await db`select 1 from occupants where org_id = ${o.org}`).length, 0);
  fails(await o.post("/register/read", file(new Uint8Array([1]), "a.txt", "text/plain")), 400, "VALIDATION_FAILED", "file");
  ai = null;
  fails(await o.post("/register/read", PHOTO), 502, "AI_NOT_READ");
});
test("an Excel sheet is read as text", async () => {
  const o = await owner();
  vars.OPENAI_API_KEY = "sk-test";
  ai = { rows: [{ ...blank, flat: "1", name: "Meena" }] };
  const x = writeXlsx("Tenants", [["Room", "Name", "Mobile"], ["1", "Meena", "9812300003"]]);
  ok(await o.post("/register/read", file(x, "old.xlsx", "application/octet-stream")));
  const text = JSON.parse(sent.findLast((s) => s.url.includes("openai"))!.body).messages[0].content[1].text as string;
  assert.ok(text.includes("Room\tName\tMobile") && text.includes("1\tMeena\t9812300003"), text);
});
test("Add all: each row on its own; rent makes a lease, family members join, a bad row does not stop the rest", async () => {
  const o = await owner(), f = await flat(o), g = await flat(o, { propertyId: f.propertyId }), h = await flat(o, { propertyId: f.propertyId }), other = await owner();
  const r = ok(await o.post("/register/import", { rows: [
    { flatId: f.id, name: "Ravi Kumar", phone: "+919812345678", rent: 12000, deposit: 24000, startDate: "2024-05-01", family: [{ name: "Sita Kumar", phone: "+919812300009" }, { name: "Baby", phone: null }] },
    { flatId: g.id, name: "Asha", phone: null, rent: null, deposit: null, startDate: null, family: [] }, // no rent: only the person
    { flatId: f.id, name: "Second", phone: null, rent: 5000, deposit: null, startDate: null, family: [] }, // f has a lease now
    { flatId: (await flat(other)).id, name: "Not mine", phone: null, rent: 5000, deposit: null, startDate: null, family: [] },
    { flatId: h.id, name: "Last", phone: null, rent: 7000, deposit: null, startDate: null, family: [] },
  ] }));
  assert.deepEqual(r.results.map((x: any) => [x.ok, x.code ?? null]), [[true, null], [true, null], [false, "LEASE_ALREADY_ACTIVE"], [false, "NOT_FOUND"], [true, null]]);
  assert.match(r.results[2].message, /already has an active lease/);
  assert.deepEqual((await db`select name, kind from occupants where flat_id = ${f.id} order by created_at`).map((x) => [x.name, x.kind]), [["Ravi Kumar", "TENANT"], ["Sita Kumar", "FAMILY"], ["Baby", "FAMILY"]]);
  assert.deepEqual(await row(db`select l.start_date, l.monthly_rent, l.deposit_amount, f.status from leases l join flats f on f.id = l.flat_id where l.flat_id = ${f.id}`),
    { startDate: "2024-05-01", monthlyRent: "12000.00", depositAmount: "24000.00", status: "OCCUPIED" });
  assert.equal((await row(db`select start_date from leases where flat_id = ${h.id}`)).startDate, "2026-12-10"); // no date: today
  assert.equal((await db`select 1 from leases where flat_id = ${g.id}`).length, 0);
  assert.equal((await db`select 1 from occupants where name = 'Second'`).length, 0); // the failed row left nothing behind
  // only this month's bill, never two years of old rent
  assert.deepEqual((await db`select period from invoices where flat_id = ${f.id}`).map((x) => x.period), ["2026-12"]);
  fails(await o.post("/register/import", { rows: [{ flatId: f.id, name: "", phone: null, rent: null, deposit: null, startDate: null, family: [] }] }), 400, "VALIDATION_FAILED", "rows[0].name");
  fails(await o.post("/register/import", { rows: [] }), 400, "VALIDATION_FAILED", "rows");
});
