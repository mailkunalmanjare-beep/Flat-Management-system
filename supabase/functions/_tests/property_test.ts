// Ported from PropertyServiceTests, PropertyControllerTests, FlatImporterTests.
import { assert, call, client, db, fails, login, ok, owner, type Owner, test } from "./kit.ts";
import { readXlsx, writeXlsx } from "../_shared/xlsx.ts";

const prop = async (o: Owner, name = "Tower") => ok(await o.post("/properties", { name }), 201).id as string;
const F = (propertyId: string, number: string, over = {}) => ({ propertyId, number, floor: 1, type: "2BHK", ...over });
const status = (id: string, s: string) => db`update flats set status = ${s} where id = ${id}`;
const live = async (o: Owner) => (await db`select number from flats where org_id = ${o.org} and deleted_at is null order by number`).map((f) => f.number);

test("Excel files are written and read back", () => {
  const rows = readXlsx(writeXlsx("S", [["A & <b>", "x"], [1, null, 2.5], ["", "नाम"]]));
  assert.deepEqual(rows, [["A & <b>", "x"], ["1", "", "2.5"], ["", "नाम"]]);
});
test("properties: create, edit, archive; another organization gets 404", async () => {
  const o = await owner(), other = await owner();
  const id = await prop(o, " Tower ");
  ok(await o.put("/properties/" + id, { name: "Tower 2", address: " ", city: "Pune", pincode: "411001" }), 204);
  const [p] = await db`select name, address, city, pincode, created_by from properties where id = ${id}`;
  assert.deepEqual({ ...p }, { name: "Tower 2", address: null, city: "Pune", pincode: "411001", createdBy: o.id });
  for (const r of [await other.put("/properties/" + id, { name: "X" }), await other.del("/properties/" + id), await other.post("/flats", F(id, "1")),
    await other.post(`/properties/${id}/blocks`, { name: "A" }), await other.post(`/properties/${id}/flats/bulk`, { flats: [F(id, "1")] })]) {
    fails(r, 404, "NOT_FOUND");
  }
  fails(await o.post("/properties", { name: "T", pincode: "41100" }), 400, "VALIDATION_FAILED", "pincode");
  const flat = ok(await o.post("/flats", F(id, "101")), 201).id;
  fails(await o.del("/properties/" + id), 409, "PROPERTY_HAS_FLATS");
  ok(await o.del("/flats/" + flat), 204);
  ok(await o.del("/properties/" + id), 204);
  fails(await o.put("/properties/" + id, { name: "X" }), 404, "NOT_FOUND");
});
test("residents and people without an organization cannot write", async () => {
  const o = await owner(), l = await login(), n = await client(await login());
  await db`insert into users (id, org_id, role, name, email, auth_method) values (${l.sub}, ${o.org}, 'RESIDENT', 'R', ${l.email!}, 'EMAIL')`;
  const r = await client(l), x = crypto.randomUUID();
  fails(await n.post("/properties", { name: "T" }), 403, "NOT_ONBOARDED");
  for (const res of [await r.post("/properties", { name: "T" }), await r.put("/blocks/" + x, { name: "B" }), await r.del("/blocks/" + x),
    await r.post(`/properties/${x}/flats/bulk`, { flats: [] }), await r.post(`/properties/${x}/flats/import`, new FormData())]) {
    fails(res, 403, "FORBIDDEN");
  }
});
test("flats: upper case, unique per block, checked fields", async () => {
  const o = await owner(), p = await prop(o);
  const id = ok(await o.post("/flats", F(p, " a-101 ", { areaSqft: 950.5 })), 201).id;
  const [f] = await db`select number, status, area_sqft from flats where id = ${id}`;
  assert.deepEqual({ ...f }, { number: "A-101", status: "VACANT", areaSqft: "950.50" });
  assert.match(fails(await o.post("/flats", F(p, "A-101")), 409, "FLAT_NUMBER_TAKEN", "number").message, /A-101 already exists/);
  const block = ok(await o.post(`/properties/${p}/blocks`, { name: "B" }), 201).id;
  ok(await o.post("/flats", F(p, "A-101", { blockId: block })), 201);
  fails(await o.post("/flats", F(p, "1", { type: "VILLA" })), 400, "VALIDATION_FAILED", "type");
  fails(await o.post("/flats", F(p, "1", { areaSqft: 0 })), 400, "VALIDATION_FAILED", "areaSqft");
  fails(await o.post("/flats", F(p, "1_")), 400, "VALIDATION_FAILED", "number");
  fails(await o.post("/flats", F(p, "1", { blockId: crypto.randomUUID() })), 400, "BLOCK_NOT_IN_PROPERTY", "blockId");
  const q = await prop(o, "Other");
  fails(await o.put("/flats/" + id, F(q, "A-101")), 400, "PROPERTY_CHANGE_NOT_ALLOWED", "propertyId");
  ok(await o.put("/flats/" + id, F(p, "A-102", { status: "MAINTENANCE" })), 204);
  assert.equal((await db`select status from flats where id = ${id}`)[0].status, "MAINTENANCE");
});
test("OCCUPIED is only set by a lease, and an occupied flat cannot be archived", async () => {
  const o = await owner(), p = await prop(o), id = ok(await o.post("/flats", F(p, "101")), 201).id;
  fails(await o.put("/flats/" + id, F(p, "101", { status: "OCCUPIED" })), 409, "STATUS_SET_BY_LEASE", "status");
  await status(id, "OCCUPIED");
  fails(await o.put("/flats/" + id, F(p, "101", { status: "VACANT" })), 409, "STATUS_SET_BY_LEASE", "status");
  ok(await o.put("/flats/" + id, F(p, "101", { status: "OCCUPIED" })), 204);
  fails(await o.del("/flats/" + id), 409, "FLAT_HAS_ACTIVE_LEASE");
});
test("the plan's flat limit", async () => {
  const o = await owner(), p = await prop(o);
  await db`update organizations set plan_code = 'FREE' where id = ${o.org}`;
  const many = (n: number, from = 0) => Array.from({ length: n }, (_, i) => ({ number: String(i + from + 1), floor: 0, type: "1BHK" }));
  assert.deepEqual(ok(await o.post(`/properties/${p}/flats/bulk`, { flats: many(24) }), 201), { created: 24 });
  fails(await o.post(`/properties/${p}/flats/bulk`, { flats: many(2, 24) }), 403, "PLAN_FLAT_LIMIT");
  ok(await o.post("/flats", F(p, "25")), 201);
  assert.match(fails(await o.post("/flats", F(p, "26")), 403, "PLAN_FLAT_LIMIT").message, /allows 25 flats/);
});
test("many flats at once: all or nothing", async () => {
  const o = await owner(), p = await prop(o), url = `/properties/${p}/flats/bulk`;
  const n = (...x: string[]) => x.map((number) => ({ number, floor: 1, type: "1BHK" }));
  ok(await o.post(url, { newBlockName: " B ", flats: n("101", "102") }), 201);
  ok(await o.post(url, { newBlockName: "B", flats: n("103") }), 201);
  const blocks = await db`select id from blocks where property_id = ${p}`;
  assert.equal(blocks.length, 1);
  assert.match(fails(await o.post(url, { blockId: blocks[0].id, flats: n("101", "104") }), 409, "FLAT_NUMBER_TAKEN", "flats").message, /: 101$/);
  fails(await o.post(url, { flats: n("a1", "A1") }), 409, "FLAT_NUMBER_TAKEN");
  fails(await o.post(url, { blockId: crypto.randomUUID(), flats: n("1") }), 400, "BLOCK_NOT_IN_PROPERTY");
  fails(await o.post(url, { blockId: blocks[0].id, newBlockName: "C", flats: n("1") }), 400, "BLOCK_AMBIGUOUS");
  fails(await o.post(url, { flats: [] }), 400, "VALIDATION_FAILED", "flats");
  fails(await o.post(url, { flats: [{ number: "", type: "1BHK" }] }), 400, "VALIDATION_FAILED", "flats[0].number");
  fails(await o.post(url, { flats: Array(301).fill(n("1")[0]) }), 400, "VALIDATION_FAILED", "flats");
  assert.deepEqual(await live(o), ["101", "102", "103"]);
});
test("blocks: rename, and delete with their flats unless a flat has a tenant", async () => {
  const o = await owner(), other = await owner(), p = await prop(o);
  const a = ok(await o.post(`/properties/${p}/blocks`, { name: "Wing A" }), 201).id;
  ok(await o.post(`/properties/${p}/blocks`, { name: "Wing C" }), 201);
  fails(await o.post(`/properties/${p}/blocks`, { name: "Wing A " }), 409, "BLOCK_NAME_TAKEN", "name");
  ok(await o.put("/blocks/" + a, { name: "  Wing B " }), 204);
  fails(await o.put("/blocks/" + a, { name: "Wing C" }), 409, "BLOCK_NAME_TAKEN", "name");
  for (const name of ["", " ", "x".repeat(41)]) fails(await o.put("/blocks/" + a, { name }), 400, "VALIDATION_FAILED", "name");
  fails(await other.put("/blocks/" + a, { name: "X" }), 404, "NOT_FOUND");
  fails(await other.del("/blocks/" + a), 404, "NOT_FOUND");
  const ids = [];
  for (const n of ["101", "202", "102"]) ids.push(ok(await o.post("/flats", F(p, n, { blockId: a })), 201).id);
  await status(ids[1], "OCCUPIED");
  await status(ids[2], "OCCUPIED");
  assert.match(fails(await o.del("/blocks/" + a), 409, "BLOCK_HAS_TENANTS").message, /: 102, 202$/);
  assert.equal((await live(o)).length, 3);
  await db`update flats set status = 'VACANT' where org_id = ${o.org}`;
  ok(await o.del("/blocks/" + a), 204);
  assert.deepEqual(await live(o), []);
});
test("a flat's own reminder days", async () => {
  const o = await owner(), p = await prop(o), id = ok(await o.post("/flats", F(p, "101")), 201).id;
  const read = async () => ({ ...(await db`select reminders_enabled, reminder_offsets from flats where id = ${id}`)[0] });
  ok(await o.put(`/flats/${id}/reminders`, { enabled: false, offsets: [5, -1, 5] }), 204);
  assert.deepEqual(await read(), { remindersEnabled: false, reminderOffsets: [-1, 5] });
  ok(await o.put(`/flats/${id}/reminders`, { enabled: true, offsets: [] }), 204);
  assert.deepEqual(await read(), { remindersEnabled: true, reminderOffsets: null });
  fails(await o.put(`/flats/${id}/reminders`, { enabled: true, offsets: [31] }), 400, "VALIDATION_FAILED", "offsets[0]");
});
const upload = (o: Owner, p: string, bytes: Uint8Array) => {
  const f = new FormData();
  f.set("file", new File([bytes as any], "flats.xlsx"));
  return o.post(`/properties/${p}/flats/import`, f);
};
test("import: good rows are saved, bad rows are reported with their row number", async () => {
  const o = await owner(), p = await prop(o);
  ok(await o.post("/flats", F(p, "A-102", { blockId: ok(await o.post(`/properties/${p}/blocks`, { name: "A" }), 201).id })), 201);
  const r = ok(await upload(o, p, writeXlsx("S", [["Block", "Flat number", "Floor", "Type", "Area (sq ft)"],
    ["A", "A-101", 1, "2bhk", 950], ["A", "A-102", 1, "2BHK", 950], [], ["", "G-1", "ground", "SHOP", ""], ["", "G-2", 0, "VILLA", ""], ["A", "A-103", 1, "1BHK", ""]])));
  assert.equal(r.created, 2);
  assert.deepEqual(r.errors.map((e: any) => [e.row, e.number]), [[3, "A-102"], [5, "G-1"], [6, "G-2"]]);
  assert.equal(r.errors[1].message, "Floor must be a number");
  assert.match(r.errors[2].message, /^Type/);
  assert.deepEqual(await live(o), ["A-101", "A-102", "A-103"]);
  assert.equal((await db`select 1 from blocks where property_id = ${p}`).length, 1);
});
test("a single room can be added, and imported in the owner's own words", async () => {
  const o = await owner(), p = await prop(o);
  ok(await o.post("/flats", F(p, "S1", { type: "ROOM" })), 201);
  ok(await o.post(`/properties/${p}/flats/bulk`, { flats: [{ number: "S2", floor: 0, type: "ROOM" }] }), 201);
  const r = ok(await upload(o, p, writeXlsx("S", [["Block", "Flat number", "Floor", "Type", "Area (sq ft)"], ["", "S3", 0, "Single room", ""], ["", "S4", 0, "room", ""], ["", "D1", 0, "1 rk", ""]])));
  assert.deepEqual(r, { created: 3, errors: [] });
  assert.deepEqual((await db`select number, type from flats where property_id = ${p} order by number`).map((f) => f.number + " " + f.type), ["D1 1RK", "S1 ROOM", "S2 ROOM", "S3 ROOM", "S4 ROOM"]);
});
test("import refuses other files; the public template imports as one flat", async () => {
  const o = await owner(), p = await prop(o);
  fails(await upload(o, p, new TextEncoder().encode("a,b")), 400, "INVALID_FILE", "file");
  fails(await upload(o, p, writeXlsx("S", Array.from({ length: 1002 }, (_, i) => ["", String(i), 1, "1BHK"]))), 400, "TOO_MANY_ROWS", "file");
  const t = await call("GET", "/flats/import-template");
  assert.equal(t.status, 200);
  assert.match(t.headers.get("content-disposition")!, /flats-import-template\.xlsx/);
  assert.deepEqual(ok(await upload(o, p, t.bytes)), { created: 1, errors: [] });
});
test("property photo: kept when it is not sent, changed, removed; only a photo of this organization", async () => {
  const o = await owner(), other = await owner(), key = `properties/${o.org}/a.png`;
  const id = ok(await o.post("/properties", { name: "Tower", photoKey: key }), 201).id;
  const photo = async () => (await db`select photo_key from properties where id = ${id}`)[0].photoKey;
  assert.equal(await photo(), key);
  ok(await o.put("/properties/" + id, { name: "Tower 2" }), 204);
  assert.equal(await photo(), key);
  ok(await o.put("/properties/" + id, { name: "Tower", photoKey: key.replace("a.", "b.") }), 204);
  assert.equal(await photo(), key.replace("a.", "b."));
  for (const k of [`properties/${other.org}/a.png`, `documents/${o.org}/a.png`, `properties/${o.org}/../a.png`]) {
    fails(await o.put("/properties/" + id, { name: "T", photoKey: k }), 400, "INVALID_FILE_KEY", "photoKey");
    fails(await o.post("/properties", { name: "T", photoKey: k }), 400, "INVALID_FILE_KEY", "photoKey");
  }
  assert.match(ok(await o.get("/files/download-url?key=" + key)).url, /properties/);
  fails(await other.get("/files/download-url?key=" + key), 404, "NOT_FOUND");
  ok(await o.put("/properties/" + id, { name: "Tower", photoKey: "" }), 204);
  assert.equal(await photo(), null);
});
