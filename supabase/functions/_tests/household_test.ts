// P1-OCC-10: a family or bachelors move in; for bachelors everyone is saved and one of them pays.
import { assert, db, fails, flat, ok, owner, row, setToday, test } from "./kit.ts";

setToday("2026-12-10");
const NONE = crypto.randomUUID();
const BASE = { name: "Ravi Kumar", phone: "+919812300001", startDate: "2026-12-10", monthlyRent: 12000, depositAmount: 0, dueDay: 5, graceDays: 3 };
const file = (org: string, n: string) => `documents/${org}/${n}.jpg`;

test("bachelors: everyone is saved with their papers, one pays", async () => {
  const o = await owner(), f = await flat(o);
  const doc = (docType: string, n: string) => ({ docType, fileKey: file(o.org, n), fileName: n + ".jpg" });
  const r = ok(await o.post("/occupants/onboard", {
    flatId: f.id, ...BASE, household: "BACHELORS", occupation: "Driver", documents: [doc("AADHAAR", "a1"), doc("PAN", "p1")],
    people: [
      { name: " Amit Shah ", phone: "+919812300002", occupation: "Student", permanentAddress: "Nashik", dateOfBirth: "2003-01-05", emergencyName: "Father", emergencyPhone: "+919812300099", documents: [doc("AADHAAR", "a2")] },
      { name: "Sunil", phone: "" },
    ],
  }), 201);
  const all = await db`select id, name, phone, kind, occupation, permanent_address, date_of_birth, emergency_contact, members_count from occupants where flat_id = ${f.id} order by created_at`;
  assert.deepEqual(all.map((x) => [x.name, x.phone, x.kind, x.occupation]), [["Ravi Kumar", "+919812300001", "TENANT", "Driver"], ["Amit Shah", "+919812300002", "TENANT", "Student"], ["Sunil", null, "TENANT", null]]);
  assert.deepEqual([all[1].permanentAddress, all[1].dateOfBirth, all[1].emergencyContact, all[0].membersCount], ["Nashik", "2003-01-05", { name: "Father", phone: "+919812300099" }, 3]);
  assert.deepEqual({ ...(await row(db`select id, occupant_id, household from leases where flat_id = ${f.id}`)) }, { id: r.leaseId, occupantId: all[0].id, household: "BACHELORS" });
  assert.deepEqual((await db`select occupant_id, doc_type from occupant_documents where org_id = ${o.org} order by file_key`).map((d) => [d.occupantId, d.docType]), [[all[0].id, "AADHAAR"], [all[1].id, "AADHAAR"], [all[0].id, "PAN"]]);
  assert.deepEqual((await db`select occupant_id from invoices where flat_id = ${f.id}`).map((i) => i.occupantId), [all[0].id]); // one bill, for the payer
});
test("a family with a photo; a new photo replaces it", async () => {
  const o = await owner(), f = await flat(o), key = file(o.org, "family");
  const { occupantId } = ok(await o.post("/occupants/onboard", { flatId: f.id, ...BASE, household: "FAMILY", documents: [{ docType: "FAMILY_PHOTO", fileKey: key }] }), 201);
  assert.equal((await row(db`select household from leases where flat_id = ${f.id}`)).household, "FAMILY");
  ok(await o.post(`/occupants/${occupantId}/documents`, { docType: "FAMILY_PHOTO", fileKey: file(o.org, "new") }), 201);
  assert.deepEqual((await db`select file_key from occupant_documents where occupant_id = ${occupantId} and deleted_at is null`).map((d) => d.fileKey), [file(o.org, "new")]);
});
test("family members: relation, papers, and no mobile needed; one more can be added and corrected later", async () => {
  const o = await owner(), f = await flat(o);
  const { occupantId } = ok(await o.post("/occupants/onboard", {
    flatId: f.id, ...BASE, household: "FAMILY",
    people: [
      { name: "Asha Kumar", phone: "", relation: "WIFE", documents: [{ docType: "AADHAAR", fileKey: file(o.org, "a") }, { docType: "OTHER", fileKey: file(o.org, "b") }] },
      { name: "Rohan Kumar", phone: "+919812300005", relation: "SON" },
    ],
  }), 201);
  const people = async () => (await db`select name, phone, kind, relation from occupants where flat_id = ${f.id} and deleted_at is null order by created_at`).map((x) => [x.name, x.phone, x.kind, x.relation]);
  assert.deepEqual(await people(), [["Ravi Kumar", "+919812300001", "TENANT", null], ["Asha Kumar", null, "FAMILY", "WIFE"], ["Rohan Kumar", "+919812300005", "FAMILY", "SON"]]);
  assert.equal((await row(db`select members_count from occupants where id = ${occupantId}`)).membersCount, 3);
  assert.equal((await db`select 1 from occupant_documents d join occupants x on x.id = d.occupant_id where x.name = 'Asha Kumar' and d.org_id = ${o.org}`).length, 2);
  assert.deepEqual((await db`select occupant_id from invoices where flat_id = ${f.id}`).map((i) => i.occupantId), [occupantId]);
  const more = { flatId: f.id, name: "Sita", phone: "", kind: "FAMILY" };
  const id = ok(await o.post("/occupants", { ...more, relation: "SISTER" }), 201).id;
  ok(await o.put("/occupants/" + id, { ...more, relation: "MOTHER" }), 204);
  assert.deepEqual((await people()).at(-1), ["Sita", null, "FAMILY", "MOTHER"]);
});
test("one wrong thing and nobody is saved", async () => {
  const o = await owner(), f = await flat(o), post = (x: object) => o.post("/occupants/onboard", { flatId: f.id, ...BASE, household: "BACHELORS", ...x });
  fails(await post({ people: [{ name: "Amit", documents: [{ docType: "PAN", fileKey: file(NONE, "x") }] }] }), 400, "INVALID_FILE_KEY", "fileKey");
  fails(await post({ people: [{ name: "Amit", phone: BASE.phone }] }), 400, "SAME_MOBILE", "people");
  fails(await post({ people: [{ name: "Amit", phone: "123" }] }), 400, "VALIDATION_FAILED", "people[0].phone");
  fails(await post({ people: [{ name: " " }] }), 400, "VALIDATION_FAILED", "people[0].name");
  fails(await post({ household: "HOSTEL" }), 400, "VALIDATION_FAILED", "household");
  fails(await post({ household: null, people: [{ name: "Amit" }] }), 400, "VALIDATION_FAILED", "household");
  fails(await post({ household: "FAMILY", people: [{ name: "Amit", relation: "BOSS" }] }), 400, "VALIDATION_FAILED", "people[0].relation");
  assert.equal((await db`select 1 from occupants where org_id = ${o.org}`).length, 0);
});
test("a lease for someone already in the flat takes the others too; without the question it stays empty", async () => {
  const o = await owner(), f = await flat(o), g = await flat(o), { name, phone, ...terms } = BASE;
  const id = ok(await o.post("/occupants", { flatId: f.id, name, phone, kind: "TENANT" }), 201).id;
  ok(await o.post("/leases", { flatId: f.id, occupantId: id, ...terms, household: "BACHELORS", people: [{ name: "Amit", phone: "+919812300002" }] }), 201);
  assert.deepEqual((await db`select name from occupants where flat_id = ${f.id} order by created_at`).map((x) => x.name), [name, "Amit"]);
  ok(await o.post("/occupants/onboard", { flatId: g.id, ...BASE }), 201);
  assert.equal((await row(db`select household from leases where flat_id = ${g.id}`)).household, null);
});
