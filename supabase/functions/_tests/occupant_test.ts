// Ported from AadhaarQrTests, KycStatusTests, OnboardingLocalDbTests; plus the rules of OccupantService.
import { gzipSync } from "npm:fflate@0.8.4";
import { assert, db, fails, flat, home, ok, owner, row, setToday, TENANT, test } from "./kit.ts";
import { tx } from "../_shared/db.ts";
import { aadhaar, reviewKyc, updateResidentProfile } from "../_shared/occupant.ts";

setToday("2026-12-10");
const NONE = crypto.randomUUID();

test("add a tenant: occupant, lease, deposit, flat occupied and the first bill, at once", async () => {
  const o = await owner(), h = await home(o);
  const oc = await row(db`select name, phone, email, kind, members_count, status, created_by from occupants where id = ${h.occupant}`);
  assert.deepEqual(oc, { name: "Ravi Kumar", phone: "+919812300001", email: "ravi@test.local", kind: "TENANT", membersCount: 1, status: "ACTIVE", createdBy: o.id });
  const l = await row(db`select start_date, end_date, monthly_rent, deposit_amount, rent_increase_pct, due_day, grace_days, status from leases where id = ${h.lease}`);
  assert.deepEqual(l, { startDate: "2026-12-01", endDate: null, monthlyRent: "15000.00", depositAmount: "30000.00", rentIncreasePct: "0.00", dueDay: 5, graceDays: 3, status: "ACTIVE" });
  assert.deepEqual(await row(db`select amount, received, status, deductions from deposits where lease_id = ${h.lease}`), { amount: "30000.00", received: "0.00", status: "PENDING", deductions: [] });
  assert.equal((await row(db`select status from flats where id = ${h.flat}`)).status, "OCCUPIED");
  // the payment day has passed: the bill is due today
  assert.deepEqual(await row(db`select kind, period, issue_date, due_date, total, status, grace_days, lease_id, occupant_id, invoice_no from invoices where flat_id = ${h.flat}`),
    { kind: "MONTHLY", period: "2026-12", issueDate: "2026-12-10", dueDate: "2026-12-10", total: "15000.00", status: "UNPAID", graceDays: 3, leaseId: h.lease, occupantId: h.occupant, invoiceNo: "INV/2026-27/0001" });
});
test("a lease that starts later has no bill yet", async () => {
  const o = await owner(), h = await home(o, { startDate: "2026-12-20" });
  assert.equal((await db`select 1 from invoices where flat_id = ${h.flat}`).length, 0);
});
test("when the lease fails nothing is saved", async () => {
  const o = await owner(), h = await home(o);
  fails(await o.post("/occupants/onboard", { flatId: h.flat, ...TENANT, name: "Second" }), 409, "LEASE_ALREADY_ACTIVE");
  assert.equal((await db`select 1 from occupants where org_id = ${o.org}`).length, 1);
  const f = await flat(o);
  await db`update flats set status = 'MAINTENANCE' where id = ${f.id}`;
  fails(await o.post("/occupants/onboard", { flatId: f.id, ...TENANT }), 409, "FLAT_UNDER_MAINTENANCE");
  assert.equal((await db`select 1 from occupants where org_id = ${o.org}`).length, 1);
});
test("two people add a tenant to one flat at the same moment: one wins", async () => {
  const o = await owner();
  for (let i = 0; i < 15; i++) { // the overlap that made them wait for each other did not happen every time
    const f = await flat(o);
    const r = await Promise.all([1, 2, 3].map(() => o.post("/occupants/onboard", { flatId: f.id, ...TENANT })));
    assert.deepEqual(r.map((x) => x.status).sort(), [201, 409, 409]);
    assert.equal((await db`select 1 from occupants where flat_id = ${f.id}`).length, 1);
    assert.equal((await db`select 1 from invoices where flat_id = ${f.id}`).length, 1);
  }
});
test("add-tenant fields are checked", async () => {
  const o = await owner(), f = await flat(o);
  const bad = async (over: object, field: string) => fails(await o.post("/occupants/onboard", { flatId: f.id, ...TENANT, ...over }), 400, "VALIDATION_FAILED", field);
  await bad({ phone: "" }, "phone");
  await bad({ phone: "9812300001" }, "phone");
  await bad({ email: "x" }, "email");
  await bad({ monthlyRent: 0 }, "monthlyRent");
  await bad({ monthlyRent: null }, "monthlyRent");
  await bad({ dueDay: 29 }, "dueDay");
  await bad({ graceDays: 16 }, "graceDays");
  await bad({ endDate: "2026-12-01" }, "endDate");
  await bad({ startDate: "2026-02-30" }, "startDate");
  await bad({ flatId: "x" }, "flatId");
});
test("editing an occupant keeps what the request leaves out", async () => {
  const o = await owner(), h = await home(o);
  const base = { flatId: h.flat, name: " Ravi K ", phone: "", email: "", kind: "TENANT" };
  ok(await o.put("/occupants/" + h.occupant, { ...base, membersCount: 4, idProofType: "PAN", idProofLast4: "12ab", emergencyName: " Sita ", emergencyPhone: "+919812300002",
    permanentAddress: "Nashik", occupation: "Engineer", dateOfBirth: "1994-03-02", gender: "M", policeStation: "Kothrud", policeVerificationRef: "PV1", policeVerificationStatus: "APPLIED", policeVerifiedOn: "2026-12-02" }), 204);
  const read = () => row(db`select name, phone, email, members_count, id_proof_type, id_proof_last4, emergency_contact, permanent_address, occupation, date_of_birth, gender,
    police_station, police_verification_ref, police_verification_status, police_verified_on from occupants where id = ${h.occupant}`);
  const full = { name: "Ravi K", phone: null, email: null, membersCount: 4, idProofType: "PAN", idProofLast4: "12AB", emergencyContact: { name: "Sita", phone: "+919812300002" }, permanentAddress: "Nashik",
    occupation: "Engineer", dateOfBirth: "1994-03-02", gender: "M", policeStation: "Kothrud", policeVerificationRef: "PV1", policeVerificationStatus: "APPLIED", policeVerifiedOn: "2026-12-02" };
  assert.deepEqual(await read(), full);
  ok(await o.put("/occupants/" + h.occupant, base), 204);
  assert.deepEqual(await read(), full);
  ok(await o.put("/occupants/" + h.occupant, { ...base, idProofType: "", idProofLast4: "", emergencyName: "", gender: "", occupation: " ", policeVerificationStatus: "" }), 204);
  assert.deepEqual(await read(), { ...full, idProofType: null, idProofLast4: null, emergencyContact: null, gender: null, occupation: null });
  fails(await o.put("/occupants/" + h.occupant, { ...base, flatId: (await flat(o)).id }), 400, "FLAT_CHANGE_NOT_ALLOWED", "flatId");
  fails(await o.put("/occupants/" + h.occupant, { ...base, idProofLast4: "123456789012" }), 400, "VALIDATION_FAILED", "idProofLast4");
  fails(await o.put("/occupants/" + h.occupant, { ...base, dateOfBirth: "2030-01-01" }), 400, "VALIDATION_FAILED", "dateOfBirth");
});
test("only an occupant without a lease can be removed", async () => {
  const o = await owner(), h = await home(o);
  fails(await o.del("/occupants/" + h.occupant), 409, "OCCUPANT_HAS_LEASE");
  const fam = ok(await o.post("/occupants", { flatId: h.flat, name: "Sita", kind: "FAMILY" }), 201).id;
  ok(await o.del("/occupants/" + fam), 204);
  fails(await o.del("/occupants/" + fam), 404, "NOT_FOUND");
});
test("a lease for an occupant already added: payment day and grace come from settings", async () => {
  const o = await owner(), f = await flat(o), g = await flat(o);
  await db`update org_settings set due_day = 8, grace_days = 20 where org_id = ${o.org}`;
  const oc = ok(await o.post("/occupants", { flatId: f.id, name: "Self", kind: "SELF" }), 201).id;
  const L = { flatId: f.id, occupantId: oc, startDate: "2026-12-20", monthlyRent: "12000.555" };
  fails(await o.post("/leases", { ...L, flatId: g.id }), 400, "OCCUPANT_NOT_IN_FLAT", "occupantId");
  fails(await o.post("/leases", { ...L, endDate: "2026-12-19" }), 400, "VALIDATION_FAILED", "endDate");
  fails(await o.post("/leases", { ...L, rentIncreasePct: 101 }), 400, "VALIDATION_FAILED", "rentIncreasePct");
  const id = ok(await o.post("/leases", L), 201).id;
  assert.deepEqual(await row(db`select monthly_rent, deposit_amount, due_day, grace_days from leases where id = ${id}`), { monthlyRent: "12000.56", depositAmount: "0.00", dueDay: 8, graceDays: 15 });
  fails(await o.post("/leases", L), 409, "LEASE_ALREADY_ACTIVE");
});
test("changing a lease", async () => {
  const o = await owner(), h = await home(o), u = "/leases/" + h.lease;
  ok(await o.put(u, { endDate: "2027-11-30", monthlyRent: 16000, rentIncreasePct: 5, dueDay: 7, graceDays: 0 }), 204);
  const read = () => row(db`select end_date, monthly_rent, rent_increase_pct, due_day, grace_days from leases where id = ${h.lease}`);
  assert.deepEqual(await read(), { endDate: "2027-11-30", monthlyRent: "16000.00", rentIncreasePct: "5.00", dueDay: 7, graceDays: 0 });
  ok(await o.put(u, { monthlyRent: 16000 }), 204);
  assert.deepEqual(await read(), { endDate: null, monthlyRent: "16000.00", rentIncreasePct: "0.00", dueDay: 7, graceDays: 0 });
  fails(await o.put(u, { monthlyRent: 1, endDate: "2026-11-30" }), 400, "VALIDATION_FAILED", "endDate");
  await db`update leases set status = 'ENDED' where id = ${h.lease}`;
  fails(await o.put(u, { monthlyRent: 1 }), 409, "LEASE_NOT_ACTIVE");
});
test("deposit deductions", async () => {
  const o = await owner(), h = await home(o), dep = (await row(db`select id from deposits where lease_id = ${h.lease}`)).id, u = `/deposits/${dep}/deductions`;
  ok(await o.put(u, [{ label: " Paint ", amount: "1500.005" }]), 204);
  assert.deepEqual((await row(db`select deductions from deposits where id = ${dep}`)).deductions, [{ label: "Paint", amount: 1500.01 }]);
  fails(await o.put(u, [{ label: "Paint", amount: 0 }]), 400, "VALIDATION_FAILED");
  ok(await o.put(u, []), 204);
  await db`update deposits set status = 'SETTLED' where id = ${dep}`;
  fails(await o.put(u, []), 409, "DEPOSIT_SETTLED");
});
test("documents: own files only, one per type for KYC papers", async () => {
  const o = await owner(), h = await home(o), u = `/occupants/${h.occupant}/documents`, key = (n: string) => `documents/${o.org}/${n}.pdf`;
  const a = ok(await o.post(u, { docType: "PAN", fileKey: key("1"), fileName: "pan.pdf", idLast4: "23ab" }), 201).id;
  assert.deepEqual(await row(db`select doc_type, file_name, status, id_last4, uploaded_by from occupant_documents where id = ${a}`), { docType: "PAN", fileName: "pan.pdf", status: "APPROVED", idLast4: "23AB", uploadedBy: o.id });
  const b = ok(await o.post(u, { docType: "PAN", fileKey: key("2") }), 201).id;
  ok(await o.post(u, { docType: "OTHER", fileKey: key("3") }), 201);
  ok(await o.post(u, { docType: "OTHER", fileKey: key("4") }), 201);
  assert.deepEqual((await db`select doc_type from occupant_documents where occupant_id = ${h.occupant} and deleted_at is null order by 1`).map((d) => d.docType), ["OTHER", "OTHER", "PAN"]);
  fails(await o.post(u, { docType: "PAN", fileKey: `documents/${NONE}/1.pdf` }), 400, "INVALID_FILE_KEY", "fileKey");
  fails(await o.post(u, { docType: "PAN", fileKey: key("1"), idLast4: "ABCDE1234F" }), 400, "VALIDATION_FAILED", "idLast4");
  ok(await o.del("/documents/" + b), 204);
  fails(await o.del("/documents/" + b), 404, "NOT_FOUND");
});
test("another organization gets 404 everywhere", async () => {
  const o = await owner(), x = await owner(), h = await home(o), dep = (await row(db`select id from deposits where lease_id = ${h.lease}`)).id;
  const doc = ok(await o.post(`/occupants/${h.occupant}/documents`, { docType: "PAN", fileKey: `documents/${o.org}/1.pdf` }), 201).id;
  for (const r of [await x.post("/occupants/onboard", { flatId: h.flat, ...TENANT }), await x.post("/occupants", { flatId: h.flat, name: "X", kind: "SELF" }),
    await x.put("/occupants/" + h.occupant, { flatId: h.flat, name: "X", kind: "SELF" }), await x.del("/occupants/" + h.occupant), await x.put("/leases/" + h.lease, { monthlyRent: 1 }),
    await x.post("/leases", { flatId: h.flat, occupantId: h.occupant, startDate: "2026-12-01", monthlyRent: 1 }), await x.put(`/deposits/${dep}/deductions`, []),
    await x.post(`/occupants/${h.occupant}/documents`, { docType: "PAN", fileKey: `documents/${x.org}/1.pdf` }), await x.del("/documents/" + doc)]) {
    fails(r, 404, "NOT_FOUND");
  }
});

const PROFILE = { name: "Ravi Kumar", phone: "+919812300001", email: null, permanentAddress: "Nashik", occupation: null, membersCount: 2, emergencyName: null, emergencyPhone: null, dateOfBirth: "1994-03-02", gender: "M", policeStation: null, policeVerificationRef: "PV9" };
test("KYC: complete → waits for the owner → approved or rejected; a change needs approval again", async () => {
  const o = await owner(), h = await home(o), t = { orgId: o.org, userId: o.id, role: "OWNER_ADMIN" };
  const read = () => row(db`select kyc_status, kyc_reject_reason, kyc_reviewed_by, police_verification_status from occupants where id = ${h.occupant}`);
  const doc = async (docType: string) => ok(await o.post(`/occupants/${h.occupant}/documents`, { docType, fileKey: `documents/${o.org}/${docType}.jpg` }), 201).id;
  const profile = () => tx(o.id, (sql) => updateResidentProfile(sql, o.org, h.occupant, PROFILE));
  const review = (approve: boolean, reason: string | null) => tx(o.id, (sql) => reviewKyc(sql, t, h.occupant, approve, reason));
  const code = (c: string) => (e: any) => e.code === c;
  for (const d of ["AADHAAR", "PAN", "PHOTO"]) await doc(d);
  await profile();
  assert.deepEqual(await read(), { kycStatus: "NOT_SUBMITTED", kycRejectReason: null, kycReviewedBy: null, policeVerificationStatus: "APPLIED" });
  await assert.rejects(review(true, null), code("KYC_NOT_SUBMITTED"));
  const sign = await doc("SIGNATURE");
  assert.equal((await read()).kycStatus, "SUBMITTED");
  await assert.rejects(review(false, " "), code("REASON_REQUIRED"));
  await review(false, " PAN photo blurry ");
  assert.deepEqual(await read(), { kycStatus: "REJECTED", kycRejectReason: "PAN photo blurry", kycReviewedBy: o.id, policeVerificationStatus: "APPLIED" });
  ok(await o.del("/documents/" + sign), 204); // still fixing: the reason stays visible
  assert.equal((await read()).kycRejectReason, "PAN photo blurry");
  await doc("SIGNATURE");
  assert.deepEqual([(await read()).kycStatus, (await read()).kycRejectReason], ["SUBMITTED", null]);
  await db`update occupant_documents set status = 'PENDING' where occupant_id = ${h.occupant}`;
  await review(true, null);
  assert.equal((await read()).kycStatus, "APPROVED");
  assert.equal((await db`select 1 from occupant_documents where occupant_id = ${h.occupant} and deleted_at is null and status <> 'APPROVED'`).length, 0);
  await profile();
  assert.equal((await read()).kycStatus, "SUBMITTED");
});

const secure = (f: string[]) => {
  const bytes: number[] = [];
  for (const s of f) bytes.push(...new TextEncoder().encode(s), 255);
  const gz = gzipSync(new Uint8Array([...bytes, 1, 2, 3])); // photo
  return BigInt("0x" + Array.from(gz, (b) => b.toString(16).padStart(2, "0")).join("")).toString();
};
test("Aadhaar Secure QR", async () => {
  const f = ["V2", "3", "123420190101120000000", "Priya Shah", "02-03-1994", "F", "D/O Ramesh Shah", "Nashik", "Near Temple", "12", "MG Road", "422001", "Nashik HO", "Maharashtra", "Lane 4", "Nashik", "Nashik City"];
  const d = { name: "Priya Shah", dateOfBirth: "1994-03-02", gender: "F", address: "D/O Ramesh Shah, 12, Lane 4, Near Temple, MG Road, Nashik City, Nashik HO, Nashik, Maharashtra - 422001", last4: "1234" };
  assert.deepEqual(aadhaar(secure(f)), d);
  assert.equal(aadhaar(secure(f.with(3, "प्रिया शाह"))).name, "प्रिया शाह");
  assert.deepEqual(aadhaar(secure(f.slice(1))), d); // without the version field
  const o = await owner();
  assert.deepEqual(ok(await o.post("/kyc/aadhaar-qr", { text: secure(f) })), d);
  fails(await o.post("/kyc/aadhaar-qr", { text: "hello" }), 422, "AADHAAR_QR_NOT_FOUND");
});
test("old Aadhaar XML keeps only the last 4; any other QR is refused", () => {
  const d = aadhaar('<?xml version="1.0"?><PrintLetterBarcodeData uid="123456789012" name="Amit Kumar" gender="M" yob="1990" co="S/O Raj" house="5" loc="Kothrud" vtc="Pune" dist="Pune" state="Maharashtra" pc="411038"/>');
  assert.deepEqual(d, { name: "Amit Kumar", dateOfBirth: "1990-01-01", gender: "M", address: "S/O Raj, 5, Kothrud, Pune, Maharashtra - 411038", last4: "9012" });
  for (const t of ["https://example.com", "1".repeat(200), "<x/>", ""]) assert.throws(() => aadhaar(t), (e: any) => e.code === "AADHAAR_QR_NOT_FOUND");
});
