// Port of police/ (ADR-043, P2-RNT-10, P1-ADM-12, P1-OPS-10). The main tenant applies; the operator files it on the state police portal by hand,
// then approves with the certificate or rejects with a reason. A rejected application is fixed and sent again (same row).
import type { Hono } from "npm:hono@4.13.27";
import { db, refused, type Sql, tx } from "./db.ts";
import { downloadUrl, isKey, uploadUrl } from "./files.ts";
import { admin, body, type Env, fail, found, id, invalid, none, notFound, resident, superAdmin, type Tenant } from "./http.ts";
import { ADDRESS, audit, FLAT, flatIdOf, ownersOf, PLACE, primaryOccupant, UPLOAD } from "./review.ts";
import { date, list, maybe, need, obj, oneOf, PHONE, PHONE_MSG, str, text, uuid } from "./valid.ts";

// Modelled on the state police "Tenant Information" form. ID numbers are never stored in full: type + last 4 (same rule as KYC).
const MOBILE = { re: PHONE, msg: PHONE_MSG }, ID_TYPE = oneOf("AADHAAR|PAN|PASSPORT|VOTER_ID|DRIVING_LICENCE");
const LAST4 = { re: /^[0-9A-Z]{4}$/, msg: "Last 4 characters of the ID" };
const ADDR = obj({
  houseNo: str({ max: 40 }),
  street: str({ max: 120 }),
  colony: str({ max: 120 }),
  city: text({ max: 80 }),
  tehsil: str({ max: 80 }),
  state: text({ max: 60 }),
  district: text({ max: 80 }),
  policeStation: text({ max: 120 }),
  pincode: str({ re: /^[1-9]\d{5}$/, msg: "Enter a 6-digit pincode" }),
  from: date(), // from/to: only for the previous address
  to: date(),
});
const DETAILS = obj({
  personal: obj({
    firstName: text({ max: 60 }),
    middleName: str({ max: 60 }),
    lastName: str({ max: 60 }),
    relativeName: text({ max: 120 }),
    relationType: need(oneOf("S_O|D_O|W_O|C_O")),
    mobile: text(MOBILE),
    purpose: need(oneOf("RESIDENTIAL|COMMERCIAL")),
    occupation: text({ max: 60 }),
    gender: need(oneOf("M|F|T")),
    dateOfBirth: need(date({ past: true })),
  }),
  present: ADDR,
  previous: maybe(ADDR), // optional, like the portal
  permanent: ADDR,
  family: list(
    obj({
      firstName: text({ max: 60 }),
      middleName: str({ max: 60 }),
      lastName: str({ max: 60 }),
      relationship: text({ max: 40 }),
      dateOfBirth: need(date({ past: true })),
      mobile: str(MOBILE),
      idType: ID_TYPE,
      idLast4: str(LAST4),
    }),
    0,
    20,
  ),
  idType: need(ID_TYPE),
  idLast4: text(LAST4),
});
const SUBMIT = obj({ flatId: need(uuid), details: DETAILS, photoKey: text(), idDocKey: text() });

const COLS = db`v.id, v.flat_id, v.occupant_id, v.status, v.details, v.photo_key, v.id_doc_key, v.reject_reason, v.certificate_key,
  v.submitted_at, v.reviewed_at, v.certificate_uploaded_at`;
const main = (sql: Sql, t: Tenant, flatId: string) => primaryOccupant(sql, t, flatId, "apply for police verification");

/** The latest application and what an empty form starts with. */
async function forResident(t: Tenant, flatId: string) {
  const occupant = await main(db, t, flatId);
  const [a] = await db`select ${COLS} from police_verifications v where occupant_id = ${occupant} and org_id = ${t.orgId} order by submitted_at desc limit 1`;
  const [prefill] = await db`select o.name, o.phone, o.date_of_birth, o.gender, ${FLAT} as flat, p.address, p.city, p.state, p.pincode
    from occupants o join flats f on f.id = o.flat_id ${PLACE} where o.id = ${occupant} and o.org_id = ${t.orgId}`;
  return { application: a ?? null, prefill };
}
const waiting = () => fail(409, "ALREADY_SUBMITTED", "Your application is already with the verification team");
/** A new application, or the fixed version of a rejected one. One waiting at a time. */
const submit = (t: Tenant, r: ReturnType<typeof SUBMIT>): Promise<string> =>
  tx(t.userId, async (sql) => {
    const occupantId = await main(sql, t, r.flatId), was = r.details.previous;
    if (!isKey(t.orgId, "police", r.photoKey)) invalid("Upload the tenant's photo", "photoKey");
    if (!isKey(t.orgId, "police", r.idDocKey)) invalid("Upload a scan of the identity document", "idDocKey");
    if (was?.from && was.to && was.to < was.from) invalid("The leaving date must be after the date of occupancy", "previous.to");
    const form = { details: sql.json(r.details), photoKey: r.photoKey, idDocKey: r.idDocKey, submittedBy: t.userId };
    const [open] = await sql`select id, status from police_verifications where occupant_id = ${occupantId} and status <> 'APPROVED' for update`;
    if (open?.status === "SUBMITTED") waiting();
    const [v] = open
      ? await sql`update police_verifications set ${sql({ ...form, status: "SUBMITTED", rejectReason: null, reviewedBy: null, reviewedAt: null })}, submitted_at = now()
          where id = ${open.id} returning id`
      : await sql`insert into police_verifications ${sql({ ...form, orgId: t.orgId, flatId: r.flatId, occupantId })} returning id`;
    return v.id;
  }).catch((e) => refused(e, "police_verifications_open_uq") ? waiting() : Promise.reject(e)); // two taps at once

// --- operator -----------------------------------------------------------------------------------------------------------
const orgOf = async (verificationId: string): Promise<string> =>
  found((await db`select org_id from police_verifications where id = ${verificationId}`)[0], "Police verification").orgId;
async function detail(verificationId: string) {
  const orgId = await orgOf(verificationId);
  const [application] = await db`select ${COLS} from police_verifications v where id = ${verificationId}`;
  const [h] = await db`select g.name as org_name, ${FLAT} as flat, ${ADDRESS} as property_address, o.name as resident_name, o.phone as resident_phone
    from police_verifications v join organizations g on g.id = v.org_id join occupants o on o.id = v.occupant_id join flats f on f.id = v.flat_id ${PLACE}
    where v.id = ${verificationId}`;
  return { application, ...h, owners: await ownersOf(orgId) };
}
/** Only a waiting application can be decided; the tenant who sent it is told and the decision is logged. */
const decide = (operator: string, vId: string, change: Record<string, unknown>, note: { op: string; reason?: string; title: string; body: string }) =>
  tx(operator, async (sql) => {
    const [v] = await sql`update police_verifications set ${sql({ ...change, reviewedBy: operator })}, reviewed_at = now(),
        certificate_uploaded_at = case when ${note.op} = 'APPROVE' then now() else certificate_uploaded_at end
      where id = ${vId} and status = 'SUBMITTED' returning org_id, submitted_by`;
    if (!v) fail(409, "NOT_WAITING", "This application is not waiting for a decision");
    const data = sql.json({ police_verification_id: vId });
    await sql`insert into notifications ${sql({ orgId: v.orgId, userId: v.submittedBy, type: "DOCUMENT", title: note.title, body: note.body, data })}`;
    await audit(sql, v.orgId, operator, "police_verifications", vId, note.op, note.reason);
  });

export function policeRoutes(app: Hono<Env>) {
  app.get("/resident/police-verification", async (c) => {
    const t = resident(c);
    return c.json(await forResident(t, flatIdOf(c)));
  });
  app.post("/resident/police-verification", async (c) => {
    const t = resident(c);
    return c.json({ id: await submit(t, await body(c, SUBMIT)) }, 201);
  });
  /** The owner downloaded the certificate: their "new certificate" badge clears. */
  app.post("/police-verifications/:id/seen", async (c) => {
    const t = admin(c);
    const r = await db`update police_verifications set owner_seen_at = coalesce(owner_seen_at, now()) where id = ${id(c)} and org_id = ${t.orgId}`;
    return r.count ? none(c) : notFound("Police verification");
  });

  app.get("/ops/police-verifications", async (c) => {
    superAdmin(c);
    const status = c.req.query("status")?.trim() || null;
    return c.json(await db`select v.id, v.org_id, g.name as org_name, ${FLAT} as flat, o.name as resident_name, o.phone, v.status, v.submitted_at, v.reviewed_at
      from police_verifications v join organizations g on g.id = v.org_id join occupants o on o.id = v.occupant_id join flats f on f.id = v.flat_id ${PLACE}
      where ${status}::text is null or v.status = ${status} order by (v.status = 'SUBMITTED') desc, v.submitted_at desc limit 300`);
  });
  app.get("/ops/police-verifications/waiting", async (c) => {
    superAdmin(c);
    return c.json((await db`select count(*) as count from police_verifications where status = 'SUBMITTED'`)[0]);
  });
  app.get("/ops/police-verifications/:id", async (c) => {
    superAdmin(c);
    return c.json(await detail(id(c)));
  });
  /** This application's photo, ID scan or certificate only. */
  app.get("/ops/police-verifications/:id/file", async (c) => {
    superAdmin(c);
    const orgId = await orgOf(id(c)), key = c.req.query("key") ?? "";
    const [f] = await db`select 1 from police_verifications where id = ${id(c)} and ${key} in (photo_key, id_doc_key, certificate_key)`;
    return f ? c.json({ url: await downloadUrl(orgId, key) }) : notFound("File");
  });
  app.post("/ops/police-verifications/:id/certificate-url", async (c) => {
    superAdmin(c);
    const r = await body(c, UPLOAD);
    return c.json(await uploadUrl(await orgOf(id(c)), "police", r.contentType, r.size));
  });
  app.post("/ops/police-verifications/:id/approve", async (c) => {
    const op = superAdmin(c), { certificateKey } = await body(c, obj({ certificateKey: text() }));
    if (!isKey(await orgOf(id(c)), "police", certificateKey)) invalid("Upload the police certificate", "certificateKey");
    await decide(op, id(c), { status: "APPROVED", certificateKey, ownerSeenAt: null }, {
      op: "APPROVE",
      title: "Police verification approved",
      body: "Your police verification certificate is ready. Open Police verification to download it.",
    });
    return none(c);
  });
  app.post("/ops/police-verifications/:id/reject", async (c) => {
    const op = superAdmin(c), reason = (await body(c, obj({ reason: text({ max: 300 }) }))).reason.trim();
    await orgOf(id(c));
    await decide(op, id(c), { status: "REJECTED", rejectReason: reason }, {
      op: "REJECT",
      reason,
      title: "Police verification needs changes: " + reason,
      body: "Open Police verification, fix it and submit again.",
    });
    return none(c);
  });
}
