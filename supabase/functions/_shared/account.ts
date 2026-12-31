// Port of auth/: onboarding (P1-AUTH-04), profile (P1-AUTH-05), owner invites (ADR-042, ADR-047).
import type { Hono } from "npm:hono@4.13.27";
import { db, refused, type Sql, tx } from "./db.ts";
import { body, type C, type Env, fail, forget, trim } from "./http.ts";
import { brand, createOrganization, DEFAULTS, INVOICE_DETAILS, logoUrl, setPlan } from "./platform.ts";
import { maybe, obj, PHONE, PHONE_MSG, str, text } from "./valid.ts";

/** "+919876543210" from "+91 98765-43210" or "919876543210" (Supabase sends no "+"); null when it is not a phone number. */
export function e164(phone: string | null | undefined): string | null {
  if (!phone) return null;
  const p = phone.replace(/[\s()-]/g, ""), q = p.startsWith("+") ? p : "+" + p;
  return /^\+[1-9]\d{7,14}$/.test(q) ? q : null;
}
/** The open invite for this login's own verified email or mobile, never for typed text. */
async function invite(sql: Sql, email: string | null, phone: string | null, lock: boolean) {
  const e = trim(email)?.toLowerCase() ?? null, p = e164(phone);
  if (!e && !p) return null;
  const [i] = await sql`select id, name, plan_code, plan_valid_till from owner_invites
    where accepted_at is null and revoked_at is null and (email = ${e} or phone = ${p})
    order by created_at limit 1 ${lock ? sql`for update` : sql``}`;
  return i ?? null;
}
const TAKEN = "This mobile number already has an account (for example as a tenant). Use a different number.";
const phoneTaken = async (sql: Sql, phone: string | null, except: string) =>
  phone !== null && (await sql`select 1 from users where phone = ${phone} and deleted_at is null and id <> ${except}`).length > 0;

async function me(c: C) {
  const { sub, email, phone } = c.get("claims");
  const [u] = await db`select id, org_id, role, name, email, phone from users where id = ${sub} and active`;
  if (!u) {
    const i = await invite(db, email, phone, false);
    const open = i && { name: i.name, planCode: i.planCode };
    return { userId: sub, email, onboarded: false, name: null, phone: null, role: null, organization: null, invite: open };
  }
  let organization = null;
  if (u.orgId) {
    const [b, [o]] = await Promise.all([brand(u.orgId), db`select plan_code from organizations where id = ${u.orgId}`]);
    organization = { id: u.orgId, name: b.orgName, plan: o.planCode, brand: b.name, logoUrl: await logoUrl(b, u.orgId) };
  }
  return { userId: u.id, email: u.email, onboarded: true, name: u.name, phone: u.phone, role: u.role, organization, invite: null };
}

/** P2-RES-02: the RESIDENT user of an invited tenant. A login of an owner, a guard or another organization is refused. */
export async function ensureResident(sql: Sql, userId: string, orgId: string, name: string, email: string | null, phone: string | null) {
  const [u] = await sql`select org_id, role, active from users where id = ${userId}`;
  if (u) {
    if (!u.active || u.role !== "RESIDENT" || u.orgId !== orgId) {
      fail(409, "OTHER_ACCOUNT", "This login already belongs to another account. Sign in with a different Google account or email.");
    }
    return;
  }
  const row = { id: userId, orgId, role: "RESIDENT", name, email, phone, authMethod: email ? "EMAIL" : "PHONE" };
  const r = await sql`insert into users ${sql(row)} on conflict do nothing`;
  if (!r.count) fail(409, "OTHER_ACCOUNT", "This email or phone is already used by another account");
  forget(userId);
}

const NAME = text({ max: 100 }), PHONE_FIELD = str({ re: PHONE, msg: PHONE_MSG });
const ONBOARDING = obj({ name: NAME, phone: PHONE_FIELD, organizationName: text({ max: 120 }), invoice: maybe(INVOICE_DETAILS) });
const PROFILE = obj({ name: NAME, phone: PHONE_FIELD });

export function accountRoutes(app: Hono<Env>) {
  app.post("/onboarding", async (c) => {
    const r = await body(c, ONBOARDING), { sub, email, phone: loginPhone } = c.get("claims");
    const already = () => fail(409, "ALREADY_ONBOARDED", "This account is already set up");
    const organizationId = await tx(sub, async (sql) => {
      if ((await sql`select 1 from users where id = ${sub}`).length) already();
      const i = await invite(sql, email, loginPhone, true);
      if (await phoneTaken(sql, r.phone, sub)) fail(409, "PHONE_TAKEN", TAKEN, "phone");
      const orgId = await createOrganization(sql, r.organizationName, r.invoice ?? DEFAULTS);
      if (i) await setPlan(sql, orgId, i.planCode, i.planValidTill);
      const row = { id: sub, orgId, role: "OWNER_ADMIN", name: r.name.trim(), email, phone: r.phone, authMethod: email ? "EMAIL" : "PHONE" };
      await sql`insert into users ${sql(row)}`;
      if (i) await sql`update owner_invites set accepted_at = now(), accepted_by = ${sub}, org_id = ${orgId} where id = ${i.id}`;
      return orgId;
    }).catch((e) => refused(e) ? already() : Promise.reject(e)); // double submit: nothing of the second one is kept
    forget(sub);
    return c.json({ organizationId }, 201);
  });
  app.get("/me", async (c) => c.json(await me(c)));
  app.put("/me", async (c) => {
    if (c.get("account")?.role === "CARETAKER") fail(403, "FORBIDDEN", "Ask the owner to change your name or number"); // the owner knows them by it
    const r = await body(c, PROFILE), sub = c.get("claims").sub;
    const taken = () => fail(409, "PHONE_TAKEN", TAKEN, "phone");
    await tx(sub, async (sql) => {
      if (!(await sql`select 1 from users where id = ${sub} and active for update`).length) {
        fail(404, "NOT_ONBOARDED", "Finish setting up your account first");
      }
      if (await phoneTaken(sql, r.phone, sub)) taken();
      await sql`update users set name = ${r.name.trim()}, phone = ${r.phone} where id = ${sub}`;
    }).catch((e) => refused(e, "phone") ? taken() : Promise.reject(e));
    return c.json(await me(c));
  });
}
