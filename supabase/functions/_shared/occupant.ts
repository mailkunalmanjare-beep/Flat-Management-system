// Port of occupant/: occupants, leases, deposits, documents, KYC (P1-OCC-01..07, ADR-027, ADR-036).
// Money in this module's types is whole paise.
import type { Hono } from "npm:hono@4.13.27";
import { gunzipSync } from "npm:fflate@0.8.4";
import { billNewLease } from "./billing.ts";
import { clock, dmy, isDate, today } from "./dates.ts";
import { db, refused, type Sql, tx } from "./db.ts";
import { admin, body, type Env, fail, found, id, invalid, member, none, type Tenant, trim } from "./http.ts";
import { LANGS } from "./messages.ts";
import { inr, num, paise, rupees } from "./money.ts";
import { settings } from "./platform.ts";
import { flatInfo, setOccupied } from "./property.ts";
import { date, dec, email, int, list, need, obj, oneOf, type Out, PHONE, PHONE_MSG, PHONE_OR_BLANK, str, text, uuid } from "./valid.ts";

const MOBILE = str({ re: PHONE_OR_BLANK, msg: PHONE_MSG });
const LAST4 = (msg: string) => str({ re: /^$|^[0-9A-Za-z]{4}$/, msg });
/** P1-OCC-11: a family member is the main person's … */
const RELATION = oneOf("WIFE|HUSBAND|SON|DAUGHTER|FATHER|MOTHER|BROTHER|SISTER|GRANDFATHER|GRANDMOTHER|FATHER_IN_LAW|MOTHER_IN_LAW|SON_IN_LAW|DAUGHTER_IN_LAW|OTHER", true);
const OCCUPANT = obj({
  flatId: need(uuid),
  name: text({ max: 100 }),
  phone: MOBILE,
  email: email(),
  kind: need(oneOf("TENANT|FAMILY|SELF")),
  membersCount: int(1, 50),
  idProofType: oneOf("AADHAAR|PAN|PASSPORT|DRIVING_LICENCE|VOTER_ID|OTHER", true),
  idProofLast4: LAST4("Enter only the last 4 characters of the ID"),
  emergencyName: str({ max: 100 }),
  emergencyPhone: MOBILE,
  permanentAddress: str({ max: 500 }),
  occupation: str({ max: 100 }),
  dateOfBirth: date({ past: true }),
  gender: oneOf("M|F|T", true),
  policeStation: str({ max: 120 }),
  policeVerificationRef: str({ max: 60 }),
  policeVerificationStatus: oneOf("NOT_STARTED|APPLIED|VERIFIED|REJECTED", true),
  policeVerifiedOn: date(),
  messageLanguage: oneOf(LANGS, true),
  relation: RELATION,
});
const RENT = need(dec(0, 10_000_000)), DEPOSIT = dec(0, 100_000_000), PCT = dec(0, 100), DUE = int(1, 28), GRACE = int(0, 15);
/** The light meter when the tenant moves in (often from last month's bill): the first light bill counts from it. */
const START = { meterReading: dec(0, 99_999_999), meterReadOn: date() };
const DOCUMENT_FIELDS = {
  docType: need(oneOf("AGREEMENT|ID_PROOF|POLICE_VERIFICATION|PHOTO|OTHER|AADHAAR|PAN|SIGNATURE|PASSPORT|FAMILY_PHOTO")),
  fileKey: text({ max: 300 }),
  fileName: str({ max: 200 }),
  idLast4: LAST4("Enter only the last 4 characters of the number"),
};
const DOCUMENT = obj(DOCUMENT_FIELDS);
/** P1-OCC-10: what the owner notes about one person when they move in; all optional. */
const PERSON = {
  occupation: str({ max: 100 }),
  permanentAddress: str({ max: 500 }),
  dateOfBirth: date({ past: true }),
  emergencyName: str({ max: 100 }),
  emergencyPhone: MOBILE,
  documents: list(DOCUMENT, 0, 10),
};
/** Who moves in. The request's own person pays; `people` are the others: the family members (with a relation) or the other bachelors. */
const MOVE_IN = { ...PERSON, household: oneOf("FAMILY|BACHELORS"), people: list(obj({ name: text({ max: 100 }), phone: MOBILE, relation: RELATION, ...PERSON }), 0, 49) };
const ONBOARD = obj({
  flatId: need(uuid),
  name: text({ max: 100 }),
  phone: text({ re: PHONE, msg: PHONE_MSG }),
  email: email(),
  startDate: need(date()),
  endDate: date(),
  monthlyRent: need(dec(0.01, 10_000_000, "Enter the monthly rent")),
  depositAmount: DEPOSIT,
  dueDay: need(DUE),
  graceDays: need(GRACE),
  messageLanguage: oneOf(LANGS, true),
  ...START,
  ...MOVE_IN,
});
const LEASE_FIELDS = {
  flatId: need(uuid),
  occupantId: need(uuid),
  startDate: need(date()),
  endDate: date(),
  monthlyRent: RENT,
  depositAmount: DEPOSIT,
  rentIncreasePct: PCT,
  dueDay: DUE,
  graceDays: GRACE,
  ...START,
};
export const LEASE = obj(LEASE_FIELDS);
const NEW_LEASE = obj({ ...LEASE_FIELDS, ...MOVE_IN });
/** Rent, payment day and grace apply from the next bill; bills already made keep their amounts and dates. */
const LEASE_UPDATE = obj({ endDate: date(), monthlyRent: RENT, rentIncreasePct: PCT, dueDay: DUE, graceDays: GRACE });
const DEDUCTIONS = need(list(obj({ label: text({ max: 100 }), amount: need(dec(0.01, 100_000_000)) }), 0, 100));

// --- reads other modules use ---------------------------------------------------------------------
export type LeaseInfo = {
  id: string;
  flatId: string;
  occupantId: string;
  startDate: string;
  endDate: string | null;
  endedOn: string | null;
  monthlyRent: number;
  depositAmount: number;
  status: string;
  dueDay: number;
  graceDays: number;
};
const LEASE_COLUMNS = db`l.id, l.flat_id, l.occupant_id, l.start_date, l.end_date, l.ended_on, l.monthly_rent, l.deposit_amount, l.status, l.due_day, l.grace_days`;
const toLease = (l: any): LeaseInfo => ({ ...l, monthlyRent: paise(l.monthlyRent), depositAmount: paise(l.depositAmount) });

export async function lease(orgId: string, leaseId: string, sql: Sql = db, lock = false): Promise<LeaseInfo> {
  const [l] = await sql`select ${LEASE_COLUMNS} from leases l where l.id = ${leaseId} and l.org_id = ${orgId} and l.deleted_at is null ${
    lock ? sql`for update` : sql``
  }`;
  return toLease(found(l, "Lease"));
}
export async function activeLease(orgId: string, flatId: string, sql: Sql = db): Promise<LeaseInfo | null> {
  const [l] = await sql`select ${LEASE_COLUMNS} from leases l
    where l.org_id = ${orgId} and l.flat_id = ${flatId} and l.status = 'ACTIVE' and l.deleted_at is null`;
  return l ? toLease(l) : null;
}
/** Active leases that overlap [from, to] (monthly invoice generation), of one property or all. */
export async function activeLeases(orgId: string, from: string, to: string, propertyId: string | null): Promise<LeaseInfo[]> {
  return (await db`select ${LEASE_COLUMNS} from leases l join flats f on f.id = l.flat_id
    where l.org_id = ${orgId} and l.status = 'ACTIVE' and l.deleted_at is null and l.start_date <= ${to} and (l.end_date is null or l.end_date >= ${from})
      ${propertyId ? db`and f.property_id = ${propertyId}` : db``} order by f.number, l.id`).map(toLease);
}
export type OccupantInfo = { id: string; flatId: string; name: string; phone: string | null; email: string | null; userId: string | null; status: string };
export async function occupantInfo(orgId: string, occupantId: string, sql: Sql = db): Promise<OccupantInfo> {
  const [o] = await sql`select id, flat_id, name, phone, email, user_id, status from occupants
    where id = ${occupantId} and org_id = ${orgId} and deleted_at is null`;
  return found(o, "Occupant") as OccupantInfo;
}
/** Current occupants of a flat (reminders, notices, invites). */
export async function currentOccupants(orgId: string, flatId: string, sql: Sql = db): Promise<OccupantInfo[]> {
  return await sql`select id, flat_id, name, phone, email, user_id, status from occupants
    where org_id = ${orgId} and flat_id = ${flatId} and status = 'ACTIVE' and deleted_at is null order by kind desc, created_at` as unknown as OccupantInfo[];
}

// --- occupants -----------------------------------------------------------------------------------
async function lockOccupant(sql: Sql, orgId: string, occupantId: string) {
  return found((await sql`select * from occupants where id = ${occupantId} and org_id = ${orgId} and deleted_at is null for update`)[0], "Occupant");
}
const contact = (name: string | null, phone: string | null) => trim(name) && { name: name!.trim(), phone: phone ?? "" };
/** Name, phone, email and kind always; every other field only when the request carries it, so the short form never wipes KYC details. */
function occupantFields(sql: Sql, r: Out<typeof OCCUPANT>) {
  const f: Record<string, any> = { name: r.name.trim(), phone: trim(r.phone), email: trim(r.email), kind: r.kind };
  if (r.membersCount !== null) f.membersCount = r.membersCount;
  if (r.idProofLast4 !== null) f.idProofLast4 = trim(r.idProofLast4)?.toUpperCase() ?? null;
  if (r.emergencyName !== null) {
    const c = contact(r.emergencyName, r.emergencyPhone);
    f.emergencyContact = c && sql.json(c);
  }
  for (const k of ["idProofType", "permanentAddress", "occupation", "gender", "policeStation", "policeVerificationRef", "messageLanguage"] as const) {
    if (r[k] !== null) f[k] = trim(r[k]);
  }
  if (r.relation !== null) f.relation = r.kind === "FAMILY" ? trim(r.relation) : null;
  if (r.dateOfBirth) f.dateOfBirth = r.dateOfBirth;
  if (r.policeVerificationStatus) f.policeVerificationStatus = r.policeVerificationStatus;
  if (r.policeVerifiedOn) f.policeVerifiedOn = r.policeVerifiedOn;
  return f;
}
export async function createOccupant(sql: Sql, t: Tenant, flatId: string, fields: Record<string, any>): Promise<string> {
  await flatInfo(t.orgId, flatId, sql);
  return (await sql`insert into occupants ${sql({ orgId: t.orgId, flatId, createdBy: t.userId, ...fields })} returning id`)[0].id;
}

// --- leases and deposits ---------------------------------------------------------------------------
const alreadyActive = () => fail(409, "LEASE_ALREADY_ACTIVE", "This flat already has an active lease. End it first.");
const endAfterStart = () => invalid("End date must be after the start date", "endDate");

/** Lease + deposit + flat OCCUPIED in the caller's transaction. After the commit the caller makes the first bill (billNewLease). */
/** Before anything that points at the flat is saved: requests at the same moment then queue up instead of blocking each other (deadlock). */
export const lockFlat = (sql: Sql, orgId: string, flatId: string) => sql`select 1 from flats where id = ${flatId} and org_id = ${orgId} for update`;
export async function createLease(sql: Sql, t: Tenant, r: Out<typeof LEASE>): Promise<string> {
  await lockFlat(sql, t.orgId, r.flatId);
  const o = await lockOccupant(sql, t.orgId, r.occupantId);
  if (o.flatId !== r.flatId || o.status !== "ACTIVE") fail(400, "OCCUPANT_NOT_IN_FLAT", "Choose a current occupant of this flat", "occupantId");
  if (r.endDate && r.endDate < r.startDate) endAfterStart();
  if (await activeLease(t.orgId, r.flatId, sql)) alreadyActive();
  const s = await settings(t.orgId, sql), deposit = rupees(paise(r.depositAmount ?? 0));
  const row = {
    orgId: t.orgId,
    flatId: r.flatId,
    occupantId: r.occupantId,
    createdBy: t.userId,
    startDate: r.startDate,
    endDate: r.endDate,
    monthlyRent: rupees(paise(r.monthlyRent)),
    depositAmount: deposit,
    rentIncreasePct: r.rentIncreasePct ?? "0",
    dueDay: r.dueDay ?? s.dueDay,
    graceDays: r.graceDays ?? Math.min(s.graceDays, 15),
  };
  const [l] = await sql`insert into leases ${sql(row)} returning id`;
  await sql`insert into deposits ${sql({ orgId: t.orgId, leaseId: l.id, amount: deposit })}`;
  await setOccupied(sql, t.orgId, r.flatId, true);
  if (r.meterReading !== null) await startReading(sql, t, r.flatId, r.occupantId, r.meterReading, r.meterReadOn ?? today());
  return l.id;
}
/** No bill: the next reading bills the units from here. The flat is already locked. */
async function startReading(sql: Sql, t: Tenant, flatId: string, occupantId: string, reading: string, readOn: string) {
  if (readOn > today()) invalid("The reading date cannot be in the future", "meterReadOn");
  const [last] = await sql`select reading, read_on from meter_readings where org_id = ${t.orgId} and flat_id = ${flatId} and deleted_at is null order by created_at desc, id limit 1`;
  if (last && readOn < last.readOn) invalid(`The last reading was on ${dmy(last.readOn)}. Choose that day or later.`, "meterReadOn");
  const now = paise(reading);
  if (last && now < paise(last.reading)) fail(400, "READING_TOO_LOW", `The last reading of this flat was ${Number(last.reading)}. Check the number.`, "meterReading");
  await sql`insert into meter_readings ${sql({ orgId: t.orgId, flatId, occupantId, readOn, reading: rupees(now), createdBy: t.userId })}`;
}
/** leases_one_active catches a parallel request. */
export const oneLease = <T>(work: Promise<T>) => work.catch((e) => refused(e, "leases_one_active") ? alreadyActive() : Promise.reject(e));

/** Move-out step 1 (P1-OCC-06): lease ENDED, occupants MOVED_OUT, flat VACANT. `gone` = occupants whose invites must be closed. */
export async function endLease(sql: Sql, orgId: string, leaseId: string, endedOn: string): Promise<{ lease: LeaseInfo; gone: string[] }> {
  const l = await lease(orgId, leaseId, sql, true);
  if (l.status !== "ACTIVE") fail(409, "LEASE_NOT_ACTIVE", "This lease has already ended");
  if (endedOn < l.startDate) invalid("Move-out date is before the lease start", "endDate");
  await sql`update leases set status = 'ENDED', ended_on = ${endedOn} where id = ${l.id}`;
  const gone = await sql`update occupants set status = 'MOVED_OUT', moved_out_on = ${endedOn}
    where org_id = ${orgId} and flat_id = ${l.flatId} and status = 'ACTIVE' and deleted_at is null returning id`;
  await setOccupied(sql, orgId, l.flatId, false);
  return { lease: { ...l, status: "ENDED", endedOn }, gone: gone.map((g) => g.id) };
}

export type Deduction = { label: string; amount: number };
export type DepositInfo = { id: string; leaseId: string; amount: number; received: number; refunded: number; deductions: Deduction[]; status: string };
const toDeposit = (d: any): DepositInfo => ({
  id: d.id,
  leaseId: d.leaseId,
  amount: paise(d.amount),
  received: paise(d.received),
  refunded: paise(d.refunded),
  deductions: d.deductions.map((x: any) => ({ label: x.label, amount: paise(x.amount) })),
  status: d.status,
});
export const totalDeductions = (d: DepositInfo) => d.deductions.reduce((s, x) => s + x.amount, 0);
export async function depositOfLease(orgId: string, leaseId: string, sql: Sql = db): Promise<DepositInfo> {
  return toDeposit(found((await sql`select * from deposits where lease_id = ${leaseId} and org_id = ${orgId}`)[0], "Deposit"));
}
const lockDeposit = async (sql: Sql, orgId: string, depositId: string) =>
  toDeposit(found((await sql`select * from deposits where id = ${depositId} and org_id = ${orgId} for update`)[0], "Deposit"));
const settled = () => fail(409, "DEPOSIT_SETTLED", "This deposit is already settled");
const tooMuch = (message: string) => fail(400, "AMOUNT_EXCEEDS_DEPOSIT", message, "amount");

/** Deposit money in (P1-PAY-07), in the payment's transaction. */
export async function depositReceived(sql: Sql, orgId: string, depositId: string, amount: number): Promise<DepositInfo> {
  const d = await lockDeposit(sql, orgId, depositId), received = d.received + amount;
  if (d.status === "SETTLED") settled();
  if (received > d.amount) tooMuch(`Only ${inr(d.amount - d.received)} of the deposit is still to be received`);
  await sql`update deposits set received = ${rupees(received)}, status = 'HELD' where id = ${d.id}`;
  return { ...d, received, status: "HELD" };
}
/** Deposit money back, never more than was received. */
export async function depositRefunded(sql: Sql, orgId: string, depositId: string, amount: number): Promise<DepositInfo> {
  const d = await lockDeposit(sql, orgId, depositId), refunded = d.refunded + amount;
  if (refunded > d.received) tooMuch("Refund is more than the deposit held");
  await sql`update deposits set refunded = ${rupees(refunded)} where id = ${d.id}`;
  return { ...d, refunded };
}
/** Reverses a deposit-received payment (P1-PAY-08). */
export async function depositReceivedReversed(sql: Sql, orgId: string, depositId: string, amount: number) {
  const d = await lockDeposit(sql, orgId, depositId), received = d.received - amount;
  if (received < d.refunded || d.status === "SETTLED") fail(409, "DEPOSIT_ALREADY_USED", "This deposit was already refunded or settled");
  await sql`update deposits set received = ${rupees(received)}, status = ${received === 0 ? "PENDING" : "HELD"} where id = ${d.id}`;
}
export async function settleDeposit(sql: Sql, orgId: string, depositId: string): Promise<DepositInfo> {
  const d = await lockDeposit(sql, orgId, depositId);
  await sql`update deposits set status = 'SETTLED' where id = ${d.id}`;
  return { ...d, status: "SETTLED" };
}

// --- moving in (P1-OCC-10) --------------------------------------------------------------------------
type MoveIn = { [K in keyof typeof MOVE_IN]: Out<(typeof MOVE_IN)[K]> };
/** Family or bachelors on the lease, the payer's details, and the other people, in the lease's transaction: everybody or nobody is saved. */
async function moveIn(sql: Sql, t: Tenant, flatId: string, payerId: string, leaseId: string, r: MoveIn) {
  const others = r.people ?? [];
  if (others.length && !r.household) invalid("Say if they are a family or bachelors", "household");
  const family = r.household === "FAMILY";
  const [payer] = await sql`select phone from occupants where id = ${payerId} and org_id = ${t.orgId}`;
  const phones = [payer.phone, ...others.map((p) => p.phone)].filter(Boolean);
  if (new Set(phones).size < phones.length) fail(400, "SAME_MOBILE", "Two people have the same mobile number", "people");
  if (r.household) await sql`update leases set household = ${r.household} where id = ${leaseId}`;
  if (others.length) await sql`update occupants set members_count = ${others.length + 1} where id = ${payerId}`;
  const details = async (occupantId: string, p: Omit<MoveIn, "household" | "people">) => {
    const c = contact(p.emergencyName, p.emergencyPhone);
    const f = { occupation: trim(p.occupation), permanentAddress: trim(p.permanentAddress), dateOfBirth: p.dateOfBirth, emergencyContact: c && sql.json(c) };
    const given = Object.fromEntries(Object.entries(f).filter(([, v]) => v)); // what is left out keeps what was there
    if (Object.keys(given).length) await sql`update occupants set ${sql(given)} where id = ${occupantId}`;
    for (const d of p.documents ?? []) await addDocument(sql, t, occupantId, d, "APPROVED");
  };
  await details(payerId, r);
  for (const p of others) {
    // clock_timestamp: later than the payer, who is saved with the time the transaction began, so lists show the payer first
    await details(await createOccupant(sql, t, flatId, { name: p.name.trim(), phone: trim(p.phone), kind: family ? "FAMILY" : "TENANT", relation: family ? trim(p.relation) : null, createdAt: sql`clock_timestamp()` }), p);
  }
}

// --- documents and KYC -----------------------------------------------------------------------------
/** The four documents that make a KYC complete (with the saved profile). */
const KYC = ["AADHAAR", "PAN", "PHOTO", "SIGNATURE"];
/** A new one replaces the previous one of its type. */
const ONE_PER_TYPE = [...KYC, "PASSPORT", "FAMILY_PHOTO"];

export type NewDocument = { docType: string; fileKey: string; fileName: string | null; idLast4?: string | null };
export async function addDocument(sql: Sql, t: Tenant, occupantId: string, d: NewDocument, status: "PENDING" | "APPROVED"): Promise<string> {
  await lockOccupant(sql, t.orgId, occupantId);
  // Keys are issued as "{kind}/{org}/…": a key from another organization is refused.
  if (!d.fileKey.startsWith(`documents/${t.orgId}/`) || d.fileKey.includes("..")) fail(400, "INVALID_FILE_KEY", "Upload the file again", "fileKey");
  if (ONE_PER_TYPE.includes(d.docType)) {
    await sql`update occupant_documents set deleted_at = now()
      where occupant_id = ${occupantId} and org_id = ${t.orgId} and doc_type = ${d.docType} and deleted_at is null`;
  }
  const row = { orgId: t.orgId, occupantId, docType: d.docType, fileKey: d.fileKey, fileName: d.fileName, uploadedBy: t.userId, status };
  const [x] = await sql`insert into occupant_documents ${sql({ ...row, idLast4: trim(d.idLast4)?.toUpperCase() ?? null })} returning id`;
  if (KYC.includes(d.docType)) await kycRecheck(sql, t.orgId, occupantId);
  return x.id;
}
export async function removeDocument(sql: Sql, orgId: string, documentId: string) {
  const [d] = await sql`update occupant_documents set deleted_at = now()
    where id = ${documentId} and org_id = ${orgId} and deleted_at is null returning occupant_id, doc_type`;
  if (KYC.includes(found(d, "Document").docType)) await kycRecheck(sql, orgId, d.occupantId);
}
/**
 * ADR-036: the tenant changed their details or a KYC document. Complete → waiting for the owner again (also after an approval).
 * Incomplete → not submitted, except a rejection stays so its reason remains visible until fixed.
 */
async function kycRecheck(sql: Sql, orgId: string, occupantId: string) {
  const o = await lockOccupant(sql, orgId, occupantId);
  const [{ n }] = await sql`select count(distinct doc_type) as n from occupant_documents
    where occupant_id = ${occupantId} and org_id = ${orgId} and deleted_at is null and status <> 'REJECTED' and doc_type in ${sql(KYC)}`;
  if (o.profileSubmittedAt !== null && n === KYC.length) {
    if (o.kycStatus !== "SUBMITTED") await sql`update occupants set kyc_status = 'SUBMITTED', kyc_reject_reason = null where id = ${occupantId}`;
  } else if (o.kycStatus !== "REJECTED") {
    await sql`update occupants set kyc_status = 'NOT_SUBMITTED' where id = ${occupantId}`;
  }
}
export type ResidentProfile = {
  name: string;
  phone: string | null;
  email: string | null;
  permanentAddress: string | null;
  occupation: string | null;
  membersCount: number | null;
  emergencyName: string | null;
  emergencyPhone: string | null;
  dateOfBirth: string | null;
  gender: string | null;
  policeStation: string | null;
  policeVerificationRef: string | null;
};
/** KYC: the tenant's own details (the caller checked it is their occupancy); kind, status and lease stay with the admin. */
export async function updateResidentProfile(sql: Sql, orgId: string, occupantId: string, p: ResidentProfile) {
  const o = await lockOccupant(sql, orgId, occupantId), c = contact(p.emergencyName, p.emergencyPhone), ref = trim(p.policeVerificationRef);
  await sql`update occupants set ${
    sql({
      name: p.name.trim(),
      phone: trim(p.phone),
      email: trim(p.email),
      permanentAddress: trim(p.permanentAddress),
      occupation: trim(p.occupation),
      membersCount: p.membersCount ?? o.membersCount,
      emergencyContact: c && sql.json(c),
      dateOfBirth: p.dateOfBirth,
      gender: trim(p.gender),
      policeStation: trim(p.policeStation),
      policeVerificationRef: ref,
      // the tenant has applied; the owner marks it verified
      policeVerificationStatus: ref && o.policeVerificationStatus === "NOT_STARTED" ? "APPLIED" : o.policeVerificationStatus,
      profileSubmittedAt: clock.now(),
    })
  } where id = ${occupantId}`;
  await kycRecheck(sql, orgId, occupantId);
}
/** ADR-036: the owner's one decision on a submitted KYC; approving approves its documents. Returns the tenant's login, if any. */
export async function reviewKyc(sql: Sql, t: Tenant, occupantId: string, approve: boolean, reason: string | null): Promise<string | null> {
  const o = await lockOccupant(sql, t.orgId, occupantId);
  if (o.kycStatus !== "SUBMITTED") fail(409, "KYC_NOT_SUBMITTED", "This KYC is not waiting for review");
  if (!approve && !trim(reason)) fail(400, "REASON_REQUIRED", "Say what the tenant must fix", "reason");
  await sql`update occupants set kyc_status = ${approve ? "APPROVED" : "REJECTED"}, kyc_reject_reason = ${approve ? null : trim(reason)},
    kyc_reviewed_at = now(), kyc_reviewed_by = ${t.userId} where id = ${occupantId}`;
  if (approve) {
    await sql`update occupant_documents set status = 'APPROVED'
      where occupant_id = ${occupantId} and org_id = ${t.orgId} and deleted_at is null and doc_type in ${sql(KYC)}`;
  }
  return o.userId;
}
/** P2-RES-02: link a signed-in resident to the occupant they were invited as. */
export async function linkUser(sql: Sql, orgId: string, occupantId: string, userId: string) {
  await lockOccupant(sql, orgId, occupantId);
  await sql`update occupants set user_id = ${userId} where id = ${occupantId}`;
}

// --- Aadhaar QR (ADR-027) ----------------------------------------------------------------------------
const noQr = () =>
  fail(422, "AADHAAR_QR_NOT_FOUND", "Could not read the QR code on this Aadhaar. Upload a clear photo of the side with the QR code, or type the details.");
const join = (...parts: (string | undefined)[]) => [...new Set(parts.map((p) => p?.trim()).filter(Boolean))].join(", ");
const pin = (pc: string | undefined) => pc?.trim() ? " - " + pc.trim() : "";
const gender = (g: string | undefined) => /^\s*[mft]/i.test(g ?? "") ? g!.trim()[0].toUpperCase() : null;
function qrDate(s: string | undefined): string | null {
  const m = /^(\d\d)[-/](\d\d)[-/](\d{4})$/.exec(s?.trim() ?? ""), d = m ? `${m[3]}-${m[2]}-${m[1]}` : s?.trim() ?? "";
  return isDate(d) ? d : null;
}
/**
 * The text of the QR code on an Aadhaar card, read by the app's camera or file picker → the form's fields. Only the last 4 digits come back.
 * Secure QR (2019+): a decimal number → bytes → gzip → fields separated by byte 255; the reference id starts with the last 4 digits.
 * Old cards: XML with attributes. The photo and signature in the Secure QR are ignored.
 */
export function aadhaar(qr: string) {
  const t = qr.trim();
  if (t.startsWith("<")) return fromXml(t);
  return /^\d{100,20000}$/.test(t) ? fromSecureQr(t) : noQr();
}
function fromSecureQr(number: string) {
  const hex = BigInt(number).toString(16), even = hex.length % 2 ? "0" + hex : hex;
  let data: Uint8Array;
  try {
    data = gunzipSync(Uint8Array.from(even.match(/../g)!, (h) => parseInt(h, 16)));
  } catch {
    return noQr();
  }
  const f: string[] = [];
  for (let i = 0, start = 0; i < data.length && f.length < 17; i++) { // text fields come first, the photo bytes follow
    if (data[i] !== 255) continue;
    f.push(new TextDecoder().decode(data.subarray(start, i)));
    start = i + 1;
  }
  if (f[0]?.startsWith("V")) f.shift(); // "V2"/"V3" prefix on newer codes
  if (f.length < 16) noQr();
  // order on the card: care of, house, street, landmark, location, VTC, PO, sub-district, district, state - PIN
  const address = join(f[5], f[8], f[13], f[7], f[9], f[15], f[11], f[14], f[6], f[12]) + pin(f[10]);
  return { name: f[2], dateOfBirth: qrDate(f[3]), gender: gender(f[4]), address, last4: /^\d{4}/.exec(f[1])?.[0] ?? null };
}
function fromXml(xml: string) {
  const a: Record<string, string> = Object.create(null);
  for (const m of xml.matchAll(/(\w+)="([^"]*)"/g)) a[m[1]] = m[2].trim();
  if (!a.name) return noQr();
  const year = /^\d{4}$/.test(a.yob ?? "") ? a.yob + "-01-01" : null;
  const address = join(a.co, a.house, a.street, a.lm, a.loc, a.vtc, a.po, a.subdist, a.dist, a.state) + pin(a.pc);
  return { name: a.name, dateOfBirth: qrDate(a.dob) ?? year, gender: gender(a.gender), address, last4: /^\d*(\d{4})$/.exec(a.uid ?? "")?.[1] ?? null };
}

export function occupantRoutes(app: Hono<Env>) {
  app.post("/kyc/aadhaar-qr", async (c) => {
    member(c);
    return c.json(aadhaar((await body(c, obj({ text: text({ max: 20_000 }) }))).text));
  });
  app.post("/occupants", async (c) => {
    const t = admin(c), r = await body(c, OCCUPANT);
    return c.json({ id: await tx(t.userId, (sql) => createOccupant(sql, t, r.flatId, occupantFields(sql, r))) }, 201);
  });
  /** P1-OCC-01/02 "Add tenant": occupant + lease + deposit in one transaction; the tenant fills the rest through KYC. */
  app.post("/occupants/onboard", async (c) => {
    const t = admin(c), r = await body(c, ONBOARD);
    if (r.endDate && r.endDate <= r.startDate) endAfterStart();
    const made = await oneLease(tx(t.userId, async (sql) => {
      const fields = { name: r.name.trim(), phone: r.phone, email: trim(r.email), kind: "TENANT", messageLanguage: trim(r.messageLanguage) };
      await lockFlat(sql, t.orgId, r.flatId);
      const occupantId = await createOccupant(sql, t, r.flatId, fields);
      const leaseId = await createLease(sql, t, { ...r, occupantId, rentIncreasePct: null });
      await moveIn(sql, t, r.flatId, occupantId, leaseId, r);
      return { occupantId, leaseId };
    }));
    await billNewLease(t.orgId, made.leaseId, t.userId);
    return c.json(made, 201);
  });
  app.put("/occupants/:id", async (c) => {
    const t = admin(c), r = await body(c, OCCUPANT);
    await tx(t.userId, async (sql) => {
      const o = await lockOccupant(sql, t.orgId, id(c));
      if (o.flatId !== r.flatId) fail(400, "FLAT_CHANGE_NOT_ALLOWED", "An occupant cannot move to another flat", "flatId");
      await sql`update occupants set ${sql(occupantFields(sql, r))} where id = ${o.id}`;
    });
    return none(c);
  });
  /** Only an occupant without any lease can be removed (a mistake); others move out. */
  app.delete("/occupants/:id", async (c) => {
    const t = admin(c);
    await tx(t.userId, async (sql) => {
      const o = await lockOccupant(sql, t.orgId, id(c));
      if ((await sql`select 1 from leases where occupant_id = ${o.id} and deleted_at is null limit 1`).length) {
        fail(409, "OCCUPANT_HAS_LEASE", "This occupant has a lease. Use Move out instead.");
      }
      await sql`update occupants set deleted_at = now() where id = ${o.id}`;
    });
    return none(c);
  });
  app.post("/leases", async (c) => {
    const t = admin(c), r = await body(c, NEW_LEASE);
    const leaseId = await oneLease(tx(t.userId, async (sql) => {
      const id = await createLease(sql, t, r);
      await moveIn(sql, t, r.flatId, r.occupantId, id, r);
      return id;
    }));
    await billNewLease(t.orgId, leaseId, t.userId);
    return c.json({ id: leaseId }, 201);
  });
  app.put("/leases/:id", async (c) => {
    const t = admin(c), r = await body(c, LEASE_UPDATE);
    await tx(t.userId, async (sql) => {
      const l = await lease(t.orgId, id(c), sql, true);
      if (l.status !== "ACTIVE") fail(409, "LEASE_NOT_ACTIVE", "Only an active lease can be changed");
      if (r.endDate && r.endDate < l.startDate) endAfterStart();
      await sql`update leases set end_date = ${r.endDate}, monthly_rent = ${rupees(paise(r.monthlyRent))}, rent_increase_pct = ${r.rentIncreasePct ?? "0"},
        due_day = ${r.dueDay ?? l.dueDay}, grace_days = ${r.graceDays ?? l.graceDays} where id = ${l.id}`;
    });
    return none(c);
  });
  app.put("/deposits/:id/deductions", async (c) => {
    const t = admin(c), r = await body(c, DEDUCTIONS);
    await tx(t.userId, async (sql) => {
      const d = await lockDeposit(sql, t.orgId, id(c));
      if (d.status === "SETTLED") settled();
      const rows = r.map((x) => ({ label: x.label.trim(), amount: num(paise(x.amount)) }));
      await sql`update deposits set deductions = ${sql.json(rows)} where id = ${d.id}`;
    });
    return none(c);
  });
  app.post("/occupants/:id/documents", async (c) => {
    const t = admin(c), r = await body(c, DOCUMENT);
    return c.json({ id: await tx(t.userId, (sql) => addDocument(sql, t, id(c), r, "APPROVED")) }, 201);
  });
  app.delete("/documents/:id", async (c) => {
    const t = admin(c);
    await tx(t.userId, (sql) => removeDocument(sql, t.orgId, id(c)));
    return none(c);
  });
}
