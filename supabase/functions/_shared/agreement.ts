// Port of agreement/ (ADR-044, P1-ADM-13, P2-RNT-11, P1-OPS-11). The owner sends a request for a flat (saved details + terms are copied into it),
// the main tenant adds their part, the operator registers it on the state portal by hand and uploads the result, or rejects it naming who must
// fix it. Residents never see the owner's document keys.
import type { Hono } from "npm:hono@4.13.27";
import { db, refused, type Sql, tx } from "./db.ts";
import { downloadUrl, isKey, uploadUrl } from "./files.ts";
import { admin, body, type Env, fail, found, id, invalid, none, notFound, resident, superAdmin, type Tenant } from "./http.ts";
import { num, paise } from "./money.ts";
import { ADDRESS, area, audit, FLAT, flatIdOf, ownersOf, PLACE, primaryOccupant, UPLOAD } from "./review.ts";
import { date, dec, email, int, maybe, need, obj, oneOf, type Out, PHONE, PHONE_MSG, str, text, uuid, type V } from "./valid.ts";

// --- what the registration portal asks for: Aadhaar / PAN as last 4 only (same rule as KYC); *Key fields are Storage keys ---
const last4 = (of: string) => text({ re: /^[0-9A-Z]{4}$/, msg: `Last 4 characters of the ${of}` });
const MOBILE = text({ re: PHONE, msg: PHONE_MSG });
/** Rupees, stored as a JSON number. */
const money: V<number | null> = (x, p) => {
  const s = dec(0, 1e12)(x, p);
  return s === null ? null : num(paise(s));
};
const PERSON = obj({
  name: text({ max: 120 }),
  mobile: MOBILE,
  email: email(),
  dateOfBirth: need(date({ past: true })),
  occupation: str({ max: 60 }),
  address: text({ max: 300 }),
  aadhaarLast4: last4("Aadhaar number"),
  panLast4: last4("PAN"),
  aadhaarKey: text(),
  panKey: text(),
  photoKey: text(),
  addressProofKey: str(), // tenant only
});
const WITNESS = obj({
  name: text({ max: 120 }),
  address: text({ max: 300 }),
  mobile: MOBILE,
  aadhaarLast4: last4("Aadhaar number"),
  aadhaarKey: text(),
  photoKey: str(),
});
const PROPERTY_DOCS = obj({ proofType: need(oneOf("SALE_DEED|INDEX_II|TAX_RECEIPT")), ownershipKey: text(), electricityKey: text() });
const TERMS = obj({
  startDate: need(date()),
  endDate: need(date()),
  months: need(int(1, 60)),
  rent: need(money),
  deposit: need(money),
  purpose: need(oneOf("RESIDENTIAL|COMMERCIAL")),
  lockInMonths: int(0, 60),
  noticeMonths: int(0, 12),
  maintenance: need(oneOf("INCLUDED|TENANT|NONE")),
  maintenanceAmount: money,
});
const CHANGE = obj({ terms: TERMS, witness: maybe(WITNESS) });
type Change = Out<typeof CHANGE>;

const COLS = db`a.id, a.flat_id, a.lease_id, a.occupant_id, a.status, a.owner_part, a.tenant_part, a.reject_reason, a.fix_by, a.agreement_key,
  a.sent_at, a.submitted_at, a.registered_at`;

function requireKeys(orgId: string, field: string, ...keys: (string | null)[]) {
  if (keys.some((k) => !isKey(orgId, "agreements", k))) invalid("Upload all the required documents", field);
}
const requireWitnessKeys = (orgId: string, w: Out<typeof WITNESS>) =>
  requireKeys(orgId, "witness", w.aadhaarKey, ...(w.photoKey?.trim() ? [w.photoKey] : []));

// --- owner: details saved once per organization, documents once per property --------------------------------------
const profileOf = async (sql: Sql, orgId: string) =>
  (await sql`select owner, witness, property_docs from agreement_profiles where org_id = ${orgId}`)[0] ?? null;
async function saveProfile(t: Tenant, p: { owner: Out<typeof PERSON>; witness: Out<typeof WITNESS> }) {
  if (!p.owner.email) invalid("Enter the owner's email", "owner.email");
  requireKeys(t.orgId, "owner", p.owner.aadhaarKey, p.owner.panKey, p.owner.photoKey);
  requireWitnessKeys(t.orgId, p.witness);
  await tx(t.userId, (sql) =>
    sql`insert into agreement_profiles ${sql({ orgId: t.orgId, owner: sql.json(p.owner), witness: sql.json(p.witness) })}
      on conflict (org_id) do update set owner = excluded.owner, witness = excluded.witness`);
}
async function savePropertyDocs(t: Tenant, propertyId: string, d: Out<typeof PROPERTY_DOCS>) {
  if (!(await db`select 1 from properties where id = ${propertyId} and org_id = ${t.orgId} and deleted_at is null`).length) notFound("Property");
  requireKeys(t.orgId, "", d.ownershipKey, d.electricityKey);
  await tx(t.userId, (sql) =>
    sql`insert into agreement_profiles ${sql({ orgId: t.orgId, propertyDocs: sql.json({ [propertyId]: d }) })}
      on conflict (org_id) do update set property_docs = agreement_profiles.property_docs || excluded.property_docs`);
}

// --- owner: requests -------------------------------------------------------------------------------------------------
const noLease = () => fail(409, "NO_ACTIVE_LEASE", "This flat has no active tenant. Add the tenant first.");
/** Everything the owner's Apply page starts with. `profile` / `propertyDocs`: null until saved. */
async function prefill(t: Tenant, flatId: string) {
  const [h] = await db`select ${FLAT} as flat, p.id as property_id, ${ADDRESS} as property_address, f.area_sqft from flats f ${PLACE}
    where f.id = ${flatId} and f.org_id = ${t.orgId} and f.deleted_at is null`;
  found(h, "Flat");
  const [l] = await db`select l.id, l.start_date, l.end_date, l.monthly_rent, l.deposit_amount, o.name, o.phone, o.email
    from leases l join occupants o on o.id = l.occupant_id
    where l.flat_id = ${flatId} and l.org_id = ${t.orgId} and l.status = 'ACTIVE' and l.deleted_at is null`;
  if (!l) noLease();
  const [me] = await db`select name, phone, email from users where id = ${t.userId}`, profile = await profileOf(db, t.orgId);
  const [open] = await db`select ${COLS} from rent_agreements a where a.lease_id = ${l.id} and a.status not in ('REGISTERED', 'CANCELLED')`;
  return {
    ...h,
    areaSqft: area(h.areaSqft),
    lease: { id: l.id, startDate: l.startDate, endDate: l.endDate, rent: num(paise(l.monthlyRent)), deposit: num(paise(l.depositAmount)) },
    tenant: { name: l.name, phone: l.phone, email: l.email },
    ownerLogin: me ?? null,
    profile: profile?.owner ? profile : null,
    propertyDocs: profile?.propertyDocs[h.propertyId] ?? null,
    open: open ?? null,
  };
}
/** The saved owner details, this property's documents, the terms and the witness (the saved one unless another is given). */
async function ownerPart(sql: Sql, t: Tenant, propertyId: string, r: Change) {
  const p = await profileOf(sql, t.orgId);
  if (!p?.owner) fail(409, "OWNER_DETAILS_MISSING", "Fill in your owner details first");
  const property = p!.propertyDocs[propertyId] ??
    fail(409, "PROPERTY_DOCS_MISSING", "Upload this property's ownership proof and electricity bill first");
  if (r.witness) requireWitnessKeys(t.orgId, r.witness);
  return { terms: r.terms, owner: p!.owner, witness: r.witness ?? p!.witness, property };
}
function checkTerms(r: Change) {
  if (r.terms.endDate <= r.terms.startDate) invalid("The end date must be after the start date", "terms.endDate");
}
const alreadyOpen = () => fail(409, "ALREADY_OPEN", "A rent agreement for this tenant is already in progress");
const create = (t: Tenant, flatId: string, r: Change): Promise<string> =>
  tx(t.userId, async (sql) => {
    checkTerms(r);
    const [l] = await sql`select l.id, l.occupant_id, f.property_id from leases l join flats f on f.id = l.flat_id
      where l.flat_id = ${flatId} and l.org_id = ${t.orgId} and l.status = 'ACTIVE' and l.deleted_at is null for update of l`;
    if (!l) noLease();
    if ((await sql`select 1 from rent_agreements where lease_id = ${l.id} and status not in ('REGISTERED', 'CANCELLED')`).length) alreadyOpen();
    const row = { orgId: t.orgId, flatId, leaseId: l.id, occupantId: l.occupantId, ownerPart: sql.json(await ownerPart(sql, t, l.propertyId, r)), createdBy: t.userId };
    const [a] = await sql`insert into rent_agreements ${sql({ ...row, ownerSeenAt: new Date() })} returning id`;
    await tell(sql, a.id, "Rent agreement: please add your details",
      "Your owner started the rent agreement. Open Rent agreement, add your details and documents, and submit.");
    return a.id;
  }).catch((e) => refused(e, "rent_agreements_open_uq") ? alreadyOpen() : Promise.reject(e));
const lock = async (sql: Sql, orgId: string, agreementId: string) =>
  found((await sql`select ${COLS} from rent_agreements a where a.id = ${agreementId} and a.org_id = ${orgId} for update`)[0], "Rent agreement");
/** Changes the terms (and copies the saved owner details again) while waiting for the tenant, or after a rejection for the owner. */
const update = (t: Tenant, agreementId: string, r: Change) =>
  tx(t.userId, async (sql) => {
    checkTerms(r);
    const a = await lock(sql, t.orgId, agreementId), fixing = a.status === "REJECTED" && a.fixBy === "OWNER";
    if (a.status !== "WAITING_TENANT" && !fixing) fail(409, "LOCKED", "The tenant has submitted it; it can no longer be changed");
    const [f] = await sql`select property_id from flats where id = ${a.flatId}`, now = new Date();
    const back = fixing ? { status: "SUBMITTED", submittedAt: now, rejectReason: null, fixBy: null } : {};
    await sql`update rent_agreements set ${sql({ ownerPart: sql.json(await ownerPart(sql, t, f.propertyId, r)), ownerSeenAt: now, ...back })} where id = ${a.id}`;
  });
const cancel = (t: Tenant, agreementId: string) =>
  tx(t.userId, async (sql) => {
    const a = await lock(sql, t.orgId, agreementId);
    if (a.status !== "WAITING_TENANT") fail(409, "LOCKED", "Only a request still waiting for the tenant can be cancelled");
    await sql`update rent_agreements set status = 'CANCELLED', owner_seen_at = now() where id = ${a.id}`;
    await tell(sql, a.id, "Rent agreement cancelled", "Your owner cancelled the rent agreement request.");
  });

// --- resident ----------------------------------------------------------------------------------------------------------
const main = (sql: Sql, t: Tenant, flatId: string) => primaryOccupant(sql, t, flatId, "fill the rent agreement");
/** The tenant can read the owner's typed details, not their documents. */
function withoutOwnerFiles(part: Record<string, any>) {
  const { property: _, ...shown } = part;
  for (const who of ["owner", "witness"]) {
    if (shown[who]) shown[who] = Object.fromEntries(Object.entries(shown[who]).filter(([k]) => !k.endsWith("Key")));
  }
  return shown;
}
async function forResident(t: Tenant, flatId: string) {
  const occupant = await main(db, t, flatId);
  const [a] = await db`select ${COLS} from rent_agreements a where a.occupant_id = ${occupant} and a.org_id = ${t.orgId} and a.status <> 'CANCELLED'
    order by a.sent_at desc limit 1`;
  const [h] = await db`select ${FLAT} as flat, ${ADDRESS} as property_address, o.name, o.phone, o.email, o.date_of_birth, o.occupation, o.permanent_address
    from occupants o join flats f on f.id = o.flat_id ${PLACE} where o.id = ${occupant} and o.org_id = ${t.orgId}`;
  const { flat, propertyAddress, ...prefill } = h;
  return { agreement: a ? { ...a, ownerPart: withoutOwnerFiles(a.ownerPart) } : null, flat, propertyAddress, prefill };
}
const submit = (t: Tenant, agreementId: string, part: { tenant: Out<typeof PERSON>; witness: Out<typeof WITNESS> }) =>
  tx(t.userId, async (sql) => {
    const a = await lock(sql, t.orgId, agreementId), p = part.tenant;
    if (a.occupantId !== await main(sql, t, a.flatId)) notFound("Rent agreement");
    if (a.status !== "WAITING_TENANT" && !(a.status === "REJECTED" && a.fixBy === "TENANT")) {
      fail(409, "ALREADY_SUBMITTED", "Your part is already with the agreement team");
    }
    if (!p.addressProofKey?.trim()) invalid("Upload a permanent address proof", "tenant.addressProofKey");
    requireKeys(t.orgId, "tenant", p.aadhaarKey, p.panKey, p.photoKey, p.addressProofKey);
    requireWitnessKeys(t.orgId, part.witness);
    const change = { tenantPart: sql.json(part), status: "SUBMITTED", submittedAt: new Date(), rejectReason: null, fixBy: null, ownerSeenAt: null };
    await sql`update rent_agreements set ${sql(change)} where id = ${a.id}`;
  });

// --- operator -------------------------------------------------------------------------------------------------------------
const orgOf = async (agreementId: string): Promise<string> =>
  found((await db`select org_id from rent_agreements where id = ${agreementId}`)[0], "Rent agreement").orgId;
async function detail(agreementId: string) {
  const orgId = await orgOf(agreementId);
  const [agreement] = await db`select ${COLS} from rent_agreements a where a.id = ${agreementId}`;
  const [h] = await db`select g.name as org_name, ${FLAT} as flat, ${ADDRESS} as property_address, f.area_sqft, o.name as tenant_name, o.phone as tenant_phone
    from rent_agreements a join organizations g on g.id = a.org_id join occupants o on o.id = a.occupant_id join flats f on f.id = a.flat_id ${PLACE}
    where a.id = ${agreementId}`;
  return { agreement, ...h, areaSqft: area(h.areaSqft), owners: await ownersOf(orgId) };
}
/** Every Storage key in a part of the agreement. */
const keysIn = (x: unknown): string[] =>
  x && typeof x === "object" ? Object.entries(x).flatMap(([k, v]) => typeof v === "string" ? (k.endsWith("Key") ? [v] : []) : keysIn(v)) : [];
async function fileUrl(agreementId: string, key: string) {
  const orgId = await orgOf(agreementId), [a] = await db`select ${COLS} from rent_agreements a where a.id = ${agreementId}`;
  return [...keysIn(a.ownerPart), ...keysIn(a.tenantPart), a.agreementKey].includes(key) ? await downloadUrl(orgId, key) : notFound("File");
}
type Step = { from: string[]; op: string; reason?: string; title: string; body: string };
/** Only from a step that allows it; the main tenant is told and the decision is logged. */
async function decide(sql: Sql, operator: string, agreementId: string, change: Record<string, unknown>, s: Step) {
  const [a] = await sql`update rent_agreements set ${sql({ ...change, ownerSeenAt: null, reviewedBy: operator, reviewedAt: new Date() })}
    where id = ${agreementId} and status in ${sql(s.from)} returning org_id`;
  if (!a) fail(409, "NOT_WAITING", "This agreement is not waiting for this step");
  await tell(sql, agreementId, s.title, s.body);
  await audit(sql, a.orgId, operator, "rent_agreements", agreementId, s.op, s.reason);
}
/** The main tenant's login, if they have one yet. */
const tell = (sql: Sql, agreementId: string, title: string, text: string) =>
  sql`insert into notifications (org_id, user_id, type, title, body, data)
    select a.org_id, u.user_id, 'AGREEMENT', ${title}, ${text}, jsonb_build_object('rent_agreement_id', a.id)
    from rent_agreements a join user_flats u on u.occupant_id = a.occupant_id and u.relation = 'PRIMARY' where a.id = ${agreementId}`;

export function agreementRoutes(app: Hono<Env>) {
  app.get("/rent-agreements/profile", async (c) => c.json(await profileOf(db, admin(c).orgId)));
  app.put("/rent-agreements/profile", async (c) => {
    const t = admin(c);
    await saveProfile(t, await body(c, obj({ owner: PERSON, witness: WITNESS })));
    return none(c);
  });
  app.put("/rent-agreements/profile/properties/:id", async (c) => {
    const t = admin(c);
    await savePropertyDocs(t, id(c), await body(c, PROPERTY_DOCS));
    return none(c);
  });
  app.get("/rent-agreements/prefill", async (c) => {
    const t = admin(c);
    return c.json(await prefill(t, flatIdOf(c)));
  });
  app.post("/rent-agreements", async (c) => {
    const t = admin(c), r = await body(c, obj({ flatId: need(uuid), terms: TERMS, witness: maybe(WITNESS) }));
    return c.json({ id: await create(t, r.flatId, r) }, 201);
  });
  app.put("/rent-agreements/:id", async (c) => {
    const t = admin(c);
    await update(t, id(c), await body(c, CHANGE));
    return none(c);
  });
  app.post("/rent-agreements/:id/cancel", async (c) => {
    const t = admin(c);
    await cancel(t, id(c));
    return none(c);
  });
  app.post("/rent-agreements/:id/seen", async (c) => {
    const t = admin(c);
    const r = await db`update rent_agreements set owner_seen_at = coalesce(owner_seen_at, now()) where id = ${id(c)} and org_id = ${t.orgId}`;
    return r.count ? none(c) : notFound("Rent agreement");
  });

  app.get("/resident/rent-agreement", async (c) => {
    const t = resident(c);
    return c.json(await forResident(t, flatIdOf(c)));
  });
  app.post("/resident/rent-agreement/:id", async (c) => {
    const t = resident(c);
    await submit(t, id(c), await body(c, obj({ tenant: PERSON, witness: WITNESS })));
    return none(c);
  });

  app.get("/ops/rent-agreements", async (c) => {
    superAdmin(c);
    const status = c.req.query("status")?.trim() || null;
    return c.json(await db`select a.id, g.name as org_name, ${FLAT} as flat, a.owner_part->'owner'->>'name' as owner_name, o.name as tenant_name, a.status,
        a.sent_at, a.submitted_at
      from rent_agreements a join organizations g on g.id = a.org_id join occupants o on o.id = a.occupant_id join flats f on f.id = a.flat_id ${PLACE}
      where a.status not in ('WAITING_TENANT', 'CANCELLED') and (${status}::text is null or a.status = ${status})
      order by (a.status = 'SUBMITTED') desc, a.submitted_at desc limit 300`);
  });
  app.get("/ops/rent-agreements/waiting", async (c) => {
    superAdmin(c);
    return c.json((await db`select count(*) as count from rent_agreements where status = 'SUBMITTED'`)[0]);
  });
  app.get("/ops/rent-agreements/:id", async (c) => {
    superAdmin(c);
    return c.json(await detail(id(c)));
  });
  app.get("/ops/rent-agreements/:id/file", async (c) => {
    superAdmin(c);
    return c.json({ url: await fileUrl(id(c), c.req.query("key") ?? "") });
  });
  app.post("/ops/rent-agreements/:id/agreement-url", async (c) => {
    superAdmin(c);
    const r = await body(c, UPLOAD);
    return c.json(await uploadUrl(await orgOf(id(c)), "agreements", r.contentType, r.size));
  });
  app.post("/ops/rent-agreements/:id/in-process", async (c) => {
    const op = superAdmin(c);
    await orgOf(id(c));
    await tx(op, (sql) =>
      decide(sql, op, id(c), { status: "IN_PROCESS" }, {
        from: ["SUBMITTED"],
        op: "IN_PROCESS",
        title: "Rent agreement is being registered",
        body: "The agreement team is registering your rent agreement.",
      }));
    return none(c);
  });
  app.post("/ops/rent-agreements/:id/register", async (c) => {
    const op = superAdmin(c), { agreementKey } = await body(c, obj({ agreementKey: text() }));
    if (!isKey(await orgOf(id(c)), "agreements", agreementKey)) invalid("Upload the registered agreement", "agreementKey");
    await tx(op, async (sql) => {
      await decide(sql, op, id(c), { status: "REGISTERED", agreementKey, registeredAt: new Date() }, {
        from: ["SUBMITTED", "IN_PROCESS"],
        op: "REGISTER",
        title: "Rent agreement registered",
        body: "Your registered rent agreement is ready. Open Rent agreement to download it.",
      });
      // also the tenant's AGREEMENT document: the existing "Rent agreement" button and documents list show it
      await sql`insert into occupant_documents (org_id, occupant_id, doc_type, file_key, file_name, status, uploaded_by)
        select org_id, occupant_id, 'AGREEMENT', agreement_key, 'Registered rent agreement', 'APPROVED', ${op} from rent_agreements where id = ${id(c)}`;
    });
    return none(c);
  });
  app.post("/ops/rent-agreements/:id/reject", async (c) => {
    const op = superAdmin(c), r = await body(c, obj({ reason: text({ max: 300 }), fixBy: need(oneOf("OWNER|TENANT")) })), reason = r.reason.trim();
    await orgOf(id(c));
    await tx(op, (sql) =>
      decide(sql, op, id(c), { status: "REJECTED", rejectReason: reason, fixBy: r.fixBy }, {
        from: ["SUBMITTED", "IN_PROCESS"],
        op: "REJECT",
        reason,
        title: "Rent agreement needs changes: " + reason,
        body: r.fixBy === "OWNER" ? "Your owner will fix it and send it again." : "Open Rent agreement, fix your part and submit again.",
      }));
    return none(c);
  });
}
