// Ported from PoliceVerificationControllerTests, RentAgreementControllerTests, RentAgreementLocalDbTests; plus the rules of both services.
import { assert, db, fails, home, ok, operator, owner, resident, row, setToday, test } from "./kit.ts";

setToday("2026-12-10");
const told = (user: string, type: string) => db`select title, body, data from notifications where user_id = ${user} and type = ${type} order by created_at`.then((r) => r.map((x) => ({ ...x })));
const audits = (entity: string, id: string) => db`select user_id, after from audit_logs where entity = ${entity} and entity_id = ${id} and after ? 'op' order by at`.then((r) => r.map((x) => x.after));

// --- police verification (ADR-043) ---
const ADDRESS = { city: "Pune", state: "Maharashtra", district: "Pune", policeStation: "Hinjewadi", pincode: "411057" };
const DETAILS = {
  personal: { firstName: "Asha", relativeName: "Ramesh Patil", relationType: "D_O", mobile: "+919876543210", purpose: "RESIDENTIAL", occupation: "Service", gender: "F", dateOfBirth: "1995-04-01" },
  present: ADDRESS,
  permanent: ADDRESS,
  family: [{ firstName: "Ravi", relationship: "Brother", dateOfBirth: "2001-02-03" }],
  idType: "AADHAAR",
  idLast4: "1234",
};

test("police: form checks name the field", async () => {
  const o = await owner(), h = await home(o), r = await resident(o, h), url = "/resident/police-verification";
  const form = (over: object) => ({ flatId: h.flat, photoKey: `police/${o.org}/p.jpg`, idDocKey: `police/${o.org}/i.pdf`, details: { ...DETAILS, ...over } });
  const bad = async (over: object, field: string) => fails(await r.post(url, form(over)), 400, "VALIDATION_FAILED", field);
  await bad({ present: { ...ADDRESS, pincode: "12" } }, "details.present.pincode");
  await bad({ idLast4: "123456789012" }, "details.idLast4");
  await bad({ family: [{ ...DETAILS.family[0], mobile: "98" }] }, "details.family[0].mobile");
  await bad({ personal: { ...DETAILS.personal, dateOfBirth: "2026-12-10" } }, "details.personal.dateOfBirth");
  await bad({ permanent: null }, "details.permanent");
  await bad({ previous: { ...ADDRESS, from: "2024-01-01", to: "2023-01-01" } }, "previous.to");
  fails(await r.post(url, { ...form({}), photoKey: `documents/${o.org}/p.jpg` }), 400, "VALIDATION_FAILED", "photoKey");
  fails(await r.post(url, { ...form({}), idDocKey: `police/${crypto.randomUUID()}/i.pdf` }), 400, "VALIDATION_FAILED", "idDocKey");
});
test("police: the main tenant applies, the operator rejects then approves, the owner watches", async () => {
  const o = await owner("Asha Homes"), h = await home(o), r = await resident(o, h), family = await resident(o, h, "FAMILY"), op = await operator();
  const url = "/resident/police-verification", key = (n: string) => `police/${o.org}/${n}`;
  const form = { flatId: h.flat, photoKey: key("p.jpg"), idDocKey: key("i.pdf"), details: DETAILS };
  const start = ok(await r.get(`${url}?flatId=${h.flat}`));
  assert.equal(start.application, null);
  assert.deepEqual([start.prefill.name, start.prefill.phone, start.prefill.flat.startsWith("Tower · ")], ["Ravi Kumar", "+919812300001", true]);
  fails(await family.get(`${url}?flatId=${h.flat}`), 403, "MAIN_TENANT_ONLY");
  fails(await family.post(url, form), 403, "MAIN_TENANT_ONLY");
  fails(await r.get(`${url}?flatId=${crypto.randomUUID()}`), 404, "NOT_FOUND");
  fails(await r.get(url), 400, "VALIDATION_FAILED", "flatId");
  fails(await o.post(url, form), 403, "FORBIDDEN");

  const before = ok(await op.get("/ops/police-verifications/waiting")).count;
  const both = await Promise.all([r.post(url, form), r.post(url, form)]);
  assert.deepEqual(both.map((x) => x.status).sort(), [201, 409]);
  const id = both.find((x) => x.status === 201)!.body.id, at = "/ops/police-verifications/" + id;
  fails(both.find((x) => x.status === 409)!, 409, "ALREADY_SUBMITTED");
  assert.equal(ok(await op.get("/ops/police-verifications/waiting")).count, before + 1);
  const list = ok(await op.get("/ops/police-verifications?status=SUBMITTED"));
  const mine = list.find((x: any) => x.id === id);
  assert.deepEqual([mine.orgName, mine.residentName, mine.status, mine.reviewedAt], ["Asha Homes", "Ravi Kumar", "SUBMITTED", null]);
  const d = ok(await op.get(at));
  assert.deepEqual([d.application.details.personal.firstName, d.application.details.personal.middleName, d.orgName, d.residentPhone, d.owners[0].name],
    ["Asha", null, "Asha Homes", "+919812300001", "Asha Patil"]);
  assert.match(ok(await op.get(`${at}/file?key=${key("i.pdf")}`)).url, /token=down/);
  fails(await op.get(`${at}/file?key=${key("other.pdf")}`), 404, "NOT_FOUND");

  for (const [p, b] of [["/approve", { certificateKey: key("c.pdf") }], ["/reject", { reason: "x" }]] as const) fails(await o.post(at + p, b), 403, "FORBIDDEN");
  fails(await op.post(at + "/reject", { reason: " " }), 400, "VALIDATION_FAILED", "reason");
  ok(await op.post(at + "/reject", { reason: "Blurry photo " }), 204);
  fails(await op.post(at + "/reject", { reason: "again" }), 409, "NOT_WAITING");
  assert.equal(ok(await r.get(`${url}?flatId=${h.flat}`)).application.rejectReason, "Blurry photo");
  assert.equal(ok(await r.post(url, form), 201).id, id); // the same application, fixed
  assert.equal(ok(await r.get(`${url}?flatId=${h.flat}`)).application.rejectReason, null);

  assert.ok(ok(await op.post(at + "/certificate-url", { contentType: "application/pdf", size: 1000 })).key.startsWith(`police/${o.org}/`));
  fails(await op.post(at + "/approve", { certificateKey: "police/x/c.pdf" }), 400, "VALIDATION_FAILED", "certificateKey");
  ok(await op.post(at + "/approve", { certificateKey: key("c.pdf") }), 204);
  fails(await op.post(at + "/approve", { certificateKey: key("c.pdf") }), 409, "NOT_WAITING");
  assert.deepEqual((await told(r.id, "DOCUMENT")).map((n) => [n.title, n.data]), [["Police verification needs changes: Blurry photo", { police_verification_id: id }],
    ["Police verification approved", { police_verification_id: id }]]);
  assert.deepEqual(await audits("police_verifications", id), [{ op: "REJECT", reason: "Blurry photo" }, { op: "APPROVE" }]);

  ok(await o.post(`/police-verifications/${id}/seen`), 204);
  fails(await (await owner()).post(`/police-verifications/${id}/seen`), 404, "NOT_FOUND");
  fails(await op.get("/ops/police-verifications/" + crypto.randomUUID()), 404, "NOT_FOUND");
  assert.notEqual(ok(await r.post(url, form), 201).id, id); // the approved one is history
});

// --- rent agreements (ADR-044) ---
async function world() {
  const o = await owner("Asha Homes"), h = await home(o), r = await resident(o, h), key = (n: string) => `agreements/${o.org}/${n}`;
  const person = (name: string, addressProofKey: string | null = null) => ({
    name, mobile: "+919876543210", email: "a@example.test", dateOfBirth: "1990-04-01", address: "12 MG Road, Pune", aadhaarLast4: "1234", panLast4: "123F",
    aadhaarKey: key(name + "-aadhaar.pdf"), panKey: key(name + "-pan.pdf"), photoKey: key(name + "-photo.jpg"), addressProofKey,
  });
  const witness = (name: string) => ({ name, address: "Pune", mobile: "+919800000000", aadhaarLast4: "9876", aadhaarKey: key(name + ".pdf") });
  const terms = (rent: number) => ({ startDate: "2026-12-01", endDate: "2027-10-31", months: 11, rent, deposit: 50000, purpose: "RESIDENTIAL", lockInMonths: 6, noticeMonths: 1, maintenance: "INCLUDED" });
  const docs = { proofType: "INDEX_II", ownershipKey: key("index.pdf"), electricityKey: key("bill.pdf") };
  const saveOwner = async (name = "Owner") => ok(await o.put("/rent-agreements/profile", { owner: person(name), witness: witness("W1") }), 204);
  const saveDocs = async () => ok(await o.put("/rent-agreements/profile/properties/" + h.propertyId, docs), 204);
  const create = (rent = 15000) => o.post("/rent-agreements", { flatId: h.flat, terms: terms(rent) });
  return { o, h, r, key, person, witness, terms, docs, saveOwner, saveDocs, create, tenantPart: { tenant: person("Tenant", key("address.pdf")), witness: witness("W2") } };
}
test("agreement: the owner's details are asked once and copied into the request", async () => {
  const w = await world(), { o, h, r } = w, prefill = async () => ok(await o.get("/rent-agreements/prefill?flatId=" + h.flat));
  assert.equal(ok(await o.get("/rent-agreements/profile")), null);
  const first = await prefill();
  assert.deepEqual([first.areaSqft, first.profile, first.open, first.lease.rent, first.lease.startDate, first.tenant.name, first.ownerLogin.name],
    [955, null, null, 15000, "2026-12-01", "Ravi Kumar", "Asha Patil"]);
  fails(await w.create(), 409, "OWNER_DETAILS_MISSING");
  fails(await o.put("/rent-agreements/profile", { owner: { ...w.person("O"), aadhaarLast4: "12345678" }, witness: w.witness("W") }), 400, "VALIDATION_FAILED", "owner.aadhaarLast4");
  fails(await o.put("/rent-agreements/profile", { owner: { ...w.person("O"), email: "" }, witness: w.witness("W") }), 400, "VALIDATION_FAILED", "owner.email");
  fails(await o.put("/rent-agreements/profile", { owner: { ...w.person("O"), panKey: "agreements/x/p.pdf" }, witness: w.witness("W") }), 400, "VALIDATION_FAILED", "owner");
  await w.saveOwner();
  fails(await w.create(), 409, "PROPERTY_DOCS_MISSING");
  fails(await o.put("/rent-agreements/profile/properties/" + crypto.randomUUID(), w.docs), 404, "NOT_FOUND");
  await w.saveDocs();
  const id = ok(await w.create(), 201).id;
  fails(await w.create(), 409, "ALREADY_OPEN");
  const again = await prefill();
  assert.deepEqual([again.propertyDocs.proofType, again.open.id, again.profile.witness.name], ["INDEX_II", id, "W1"]);
  await w.saveOwner("Renamed"); // does not touch what was sent
  assert.equal((await prefill()).open.ownerPart.owner.name, "Owner");
  const stranger = await owner();
  fails(await stranger.get("/rent-agreements/prefill?flatId=" + h.flat), 404, "NOT_FOUND");
  fails(await stranger.post(`/rent-agreements/${id}/cancel`), 404, "NOT_FOUND");
  fails(await r.post("/rent-agreements", { flatId: h.flat, terms: w.terms(1) }), 403, "FORBIDDEN");
  fails(await o.post("/rent-agreements", { flatId: h.flat, terms: { ...w.terms(1), endDate: "2026-12-01" } }), 400, "VALIDATION_FAILED", "terms.endDate");
  ok(await o.post(`/rent-agreements/${id}/cancel`), 204);
  fails(await o.post(`/rent-agreements/${id}/cancel`), 409, "LOCKED");
  assert.equal(ok(await r.get("/resident/rent-agreement?flatId=" + h.flat)).agreement, null);
  ok(await w.create(), 201); // a new one can start
});
test("agreement: the tenant completes it, the operator rejects and registers", async () => {
  const w = await world(), { o, h, r, key } = w, op = await operator(), family = await resident(o, h, "FAMILY");
  await w.saveOwner();
  await w.saveDocs();
  const id = ok(await w.create(), 201).id, mine = `/resident/rent-agreement/${id}`, at = `/ops/rent-agreements/${id}`;
  assert.equal((await told(r.id, "AGREEMENT")).length, 1);
  const seen = ok(await r.get("/resident/rent-agreement?flatId=" + h.flat));
  assert.equal(seen.agreement.ownerPart.owner.name, "Owner");
  assert.ok(!JSON.stringify(seen).includes("agreements/") && !("property" in seen.agreement.ownerPart)); // never the owner's document keys
  assert.equal(seen.prefill.dateOfBirth, null);
  fails(await family.get("/resident/rent-agreement?flatId=" + h.flat), 403, "MAIN_TENANT_ONLY");
  fails(await op.post(at + "/in-process"), 409, "NOT_WAITING");
  fails(await r.post(mine, { ...w.tenantPart, tenant: w.person("Tenant") }), 400, "VALIDATION_FAILED", "tenant.addressProofKey");
  ok(await r.post(mine, w.tenantPart), 204);
  fails(await r.post(mine, w.tenantPart), 409, "ALREADY_SUBMITTED");
  fails(await o.put("/rent-agreements/" + id, { terms: w.terms(16000) }), 409, "LOCKED");
  assert.ok(ok(await op.get("/ops/rent-agreements/waiting")).count > 0);
  const line = ok(await op.get("/ops/rent-agreements?status=SUBMITTED")).find((x: any) => x.id === id);
  assert.deepEqual([line.orgName, line.ownerName, line.tenantName], ["Asha Homes", "Owner", "Ravi Kumar"]);
  assert.equal(ok(await op.get(at)).areaSqft, 955);
  ok(await op.get(`${at}/file?key=${key("index.pdf")}`));
  ok(await op.get(`${at}/file?key=${key("W2.pdf")}`));
  fails(await op.get(`${at}/file?key=${key("other.pdf")}`), 404, "NOT_FOUND");
  fails(await o.post(at + "/register", { agreementKey: key("r.pdf") }), 403, "FORBIDDEN");

  // the owner must fix it: the tenant's part stays, and it goes straight back to the operator
  fails(await op.post(at + "/reject", { reason: "Wrong rent" }), 400, "VALIDATION_FAILED", "fixBy");
  ok(await op.post(at + "/reject", { reason: " Wrong rent ", fixBy: "OWNER" }), 204);
  fails(await r.post(mine, w.tenantPart), 409, "ALREADY_SUBMITTED");
  ok(await o.put("/rent-agreements/" + id, { terms: w.terms(16000), witness: w.witness("W9") }), 204);
  const fixed = ok(await op.get(at)).agreement;
  assert.deepEqual([fixed.status, fixed.rejectReason, fixed.fixBy, fixed.ownerPart.terms.rent, fixed.ownerPart.witness.name, fixed.tenantPart.tenant.name],
    ["SUBMITTED", null, null, 16000, "W9", "Tenant"]);

  ok(await op.post(at + "/in-process"), 204);
  ok(await op.post(at + "/reject", { reason: "Blurry PAN", fixBy: "TENANT" }), 204);
  fails(await o.put("/rent-agreements/" + id, { terms: w.terms(1) }), 409, "LOCKED");
  ok(await r.post(mine, w.tenantPart), 204);
  fails(await op.post(at + "/register", { agreementKey: `agreements/${crypto.randomUUID()}/x.pdf` }), 400, "VALIDATION_FAILED", "agreementKey");
  ok(await op.post(at + "/agreement-url", { contentType: "application/pdf", size: 10 }));
  ok(await op.post(at + "/register", { agreementKey: key("registered.pdf") }), 204);
  assert.deepEqual(await row(db`select file_key, status from occupant_documents where occupant_id = ${h.occupant} and doc_type = 'AGREEMENT'`), { fileKey: key("registered.pdf"), status: "APPROVED" });
  assert.deepEqual((await audits("rent_agreements", id)).map((a) => a.op), ["REJECT", "IN_PROCESS", "REJECT", "REGISTER"]);
  assert.equal((await told(r.id, "AGREEMENT")).at(-1)!.title, "Rent agreement registered");

  // the tenant opens their own uploads and the result, never the owner's documents
  const file = (c: typeof r, n: string) => c.get("/resident/files?key=" + key(n));
  ok(await file(r, "registered.pdf"));
  ok(await file(r, "Tenant-pan.pdf"));
  for (const n of ["Owner-pan.pdf", "index.pdf", "W1.pdf"]) fails(await file(r, n), 404, "NOT_FOUND");
  fails(await file(family, "Tenant-pan.pdf"), 404, "NOT_FOUND");
  ok(await o.post(`/rent-agreements/${id}/seen`), 204);
  ok(await w.create(17000), 201); // renewal: the registered one is history
});
