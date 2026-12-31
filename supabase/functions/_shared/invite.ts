// Port of resident/InviteService (P2-RES-01..05, P2-ADM-01, ADR-033, 034, 039): the owner invites a tenant with name and mobile number;
// the tenant signs in with that number and the password made here (ADR-050). Invites last until revoked or move-out.
import { randomBytes, randomInt, scryptSync } from "node:crypto";
import { ensureResident } from "./account.ts";
import { db, type Sql, tx } from "./db.ts";
import { env, fail, forget, found, notFound, same, type Tenant, trim } from "./http.ts";
import { speaks } from "./messages.ts";
import { sendAuto } from "./notify.ts";
import { linkUser, occupantInfo } from "./occupant.ts";
import { flatInfo } from "./property.ts";
import { createLogin, requireLoginSetup, signIn } from "./supabase_auth.ts";

/** "  Rahul   Sharma " → "Rahul Sharma": spaces don't matter, capitals do. */
export const normalizeName = (name: string | null | undefined) => (name ?? "").trim().replace(/\s+/g, " ");
const samePerson = (a: string, b: string) => normalizeName(a).toLowerCase() === normalizeName(b).toLowerCase();

// --- ADR-039: one mobile number is one person's account ---------------------------------------------------
type PhoneUser = { id?: string; role: string; orgId: string | null; names: string[] };
type Conflict = { code: "OWNER_NUMBER" | "OTHER_OWNER" | "SAME_NUMBER_OTHER_PERSON"; otherName: string | null };
const mayUse = (u: PhoneUser, name: string) => u.names.some((n) => samePerson(n, name));
/** Why this name + number can't be invited; null = it can. `openNames`: other open invites with the number in this organization. */
export function phoneConflict(u: PhoneUser | null, orgId: string, name: string, openNames: string[]): Conflict | null {
  if (u && u.role !== "RESIDENT") return { code: "OWNER_NUMBER", otherName: null };
  if (u && u.orgId !== orgId) return { code: "OTHER_OWNER", otherName: null };
  if (u && !mayUse(u, name)) return { code: "SAME_NUMBER_OTHER_PERSON", otherName: u.names[0] ?? null };
  const other = openNames.find((n) => !samePerson(n, name));
  return other ? { code: "SAME_NUMBER_OTHER_PERSON", otherName: other } : null;
}
/** The live account with this number and the invite names it signed in with (a later change of the profile name doesn't count). */
async function phoneUser(phone: string, sql: Sql = db): Promise<PhoneUser | null> {
  const [u] = await sql`select id, role, org_id, name, (select coalesce(array_agg(i.name order by i.created_at), '{}') from resident_invites i where i.accepted_by = u.id) as names
    from users u where phone = ${phone} and deleted_at is null`;
  return u ? { id: u.id, role: u.role, orgId: u.orgId, names: u.names.length ? u.names : u.name ? [u.name] : [] } : null;
}
/** 409 when the number belongs to someone else. `occupantId`: inviting this tenant again. */
export async function requireFreeNumber(orgId: string, occupantId: string | null, name: string, phone: string, sql: Sql = db) {
  const open = await sql`select i.name from resident_invites i join occupants o on o.id = i.occupant_id
    where i.org_id = ${orgId} and i.phone = ${phone} and i.revoked_at is null and o.status = 'ACTIVE' and o.deleted_at is null
      and not (i.relation = 'PRIMARY' and i.occupant_id is not distinct from ${occupantId}::uuid)`;
  const c = phoneConflict(await phoneUser(phone, sql), orgId, name, open.map((i) => i.name));
  if (!c) return;
  fail(409, "PHONE_IN_USE", c.code === "OWNER_NUMBER" ? "This mobile number belongs to an owner/admin account. Use the tenant's own number."
    : c.code === "OTHER_OWNER"
    ? "This mobile number already has a resident account with another owner. One number can have only one account. Ask the tenant for another number."
    : `This mobile number is already used by ${c.otherName ?? "another person"} in your properties. Each person needs their own number.`, "phone");
}

// --- inviting -------------------------------------------------------------------------------------------------
const appUrl = () => env("RESIDENT_APP_URL", "http://localhost:5001");
// Letters and digits that cannot be mistaken for each other, e.g. "KMPT4827". Capitals do not matter when typing it.
const LETTERS = "ABCDEFGHJKMNPQRSTUVWXYZ", DIGITS = "23456789";
const newPassword = () => Array.from({ length: 8 }, (_, i) => i < 4 ? LETTERS[randomInt(LETTERS.length)] : DIGITS[randomInt(DIGITS.length)]).join("");
const typed = (p: string) => p.replace(/\s/g, "").toUpperCase();
const hash = (p: string, salt: string) => scryptSync(typed(p), salt, 32).toString("hex");
export const matches = (p: string, saved: string | null) => !!saved && same(saved.split(":")[1], hash(p, saved.split(":")[0]));
/** A new password and the hash to keep. */
export function makePassword() {
  const password = newPassword(), salt = randomBytes(16).toString("hex");
  return { password, pinHash: `${salt}:${hash(password, salt)}` };
}
/** Only a hash is kept, where no app user can read it, so the password is shown once and a lost one is replaced. */
async function givePassword(sql: Sql, orgId: string, inviteId: string): Promise<string> {
  const { password, pinHash } = makePassword();
  await sql`insert into resident_invite_pins ${sql({ inviteId, orgId, pinHash })} on conflict (invite_id) do update set pin_hash = excluded.pin_hash, created_at = now()`;
  return password;
}
type Details = { id: string; appUrl: string; loginId: string; password: string };
const details = (r: { id: string; phone: string; password: string }): Details => ({ id: r.id, appUrl: appUrl(), loginId: r.phone.replace("+91", ""), password: r.password });
/** The sign-in details and, after the commit, an SMS. The password is not in the SMS: messages are kept in the log. */
async function invited(t: Tenant, r: { id: string; occupantId: string; flatId: string; name: string; phone: string; password: string }) {
  const d = details(r);
  const body = (await speaks(t.orgId, r.occupantId)).invite(r.name, (await flatInfo(t.orgId, r.flatId)).label, d.appUrl, d.loginId);
  await sendAuto(t.orgId, { channel: "SMS", recipient: r.phone, template: "RESIDENT_INVITE", body, relatedType: "INVITE", relatedId: r.id })
    .catch((e) => console.error("Invite SMS", e)); // the invite itself is saved; the owner can share it
  return d;
}
/** The owner forgot to share it or the tenant lost it: a new password for the same invite; flats and account stay. */
export const resetPassword = (t: Tenant, inviteId: string) =>
  tx(t.userId, async (sql) => {
    const [i] = await sql`update resident_invites set failed_logins = 0, locked_until = null where id = ${inviteId} and org_id = ${t.orgId} and revoked_at is null returning id, phone`;
    return details({ id: found(i, "Invite").id, phone: i.phone, password: await givePassword(sql, t.orgId, inviteId) });
  });
/** P2-RES-01: one live invite per tenant; a new one replaces the old one and its access. */
export async function invite(t: Tenant, occupantId: string, givenName: string | null, givenPhone: string | null) {
  return await invited(t, await tx(t.userId, async (sql) => {
    const o = await occupantInfo(t.orgId, occupantId, sql);
    if (o.status !== "ACTIVE") fail(409, "OCCUPANT_MOVED_OUT", "This tenant has moved out");
    const name = normalizeName(trim(givenName) ?? o.name);
    const phone = trim(givenPhone ?? o.phone) ?? fail(400, "CONTACT_REQUIRED", "Add the tenant's mobile number", "phone");
    await requireFreeNumber(t.orgId, occupantId, name, phone, sql);
    await sql`update resident_invites set revoked_at = now() where org_id = ${t.orgId} and occupant_id = ${occupantId} and relation = 'PRIMARY' and revoked_at is null`;
    await sql`delete from user_flats where occupant_id = ${occupantId} and org_id = ${t.orgId} and relation = 'PRIMARY'`;
    const row = { orgId: t.orgId, occupantId, flatId: o.flatId, relation: "PRIMARY", name, phone, createdBy: t.userId };
    const id: string = (await sql`insert into resident_invites ${sql(row)} returning id`)[0].id;
    return { ...row, id, password: await givePassword(sql, t.orgId, id) };
  }));
}
/** Cancels an open invite, or takes away the access an accepted one gave. */
export async function revoke(sql: Sql, orgId: string, inviteId: string) {
  const r = await sql`update resident_invites set revoked_at = now() where id = ${inviteId} and org_id = ${orgId} and revoked_at is null`;
  if (!r.count) notFound("Invite");
  await sql`delete from user_flats where invite_id = ${inviteId} and org_id = ${orgId}`;
}
async function primaryOccupant(sql: Sql, t: Tenant, flatId: string): Promise<string> {
  const [f] = await sql`select occupant_id from user_flats where user_id = ${t.userId} and flat_id = ${flatId} and org_id = ${t.orgId} and relation = 'PRIMARY'`;
  return f?.occupantId ?? fail(403, "PRIMARY_ONLY", "Only the main tenant can manage family members");
}
/** P2-RES-04: the main tenant adds a family member, who signs in the same way with their own number and password. */
export async function addFamily(t: Tenant, r: { flatId: string; name: string; relation: string | null; phone: string }) {
  return await invited(t, await tx(t.userId, async (sql) => {
    const occupantId = await primaryOccupant(sql, t, r.flatId), name = normalizeName(r.name);
    await requireFreeNumber(t.orgId, null, name, r.phone, sql);
    const row = { orgId: t.orgId, occupantId, flatId: r.flatId, relation: "FAMILY", name, phone: r.phone, createdBy: t.userId };
    const id: string = (await sql`insert into resident_invites ${sql({ ...row, familyRelation: trim(r.relation) })} returning id`)[0].id;
    return { ...row, id, password: await givePassword(sql, t.orgId, id) };
  }));
}
export const removeFamily = (t: Tenant, inviteId: string) =>
  tx(t.userId, async (sql) => {
    const [i] = await sql`select flat_id from resident_invites where id = ${inviteId} and org_id = ${t.orgId} and relation = 'FAMILY'`;
    await primaryOccupant(sql, t, found(i, "Family member").flatId);
    await revoke(sql, t.orgId, inviteId);
  });
/** ADR-039: a moved-out tenant's invites close with the move-out (the database trigger already unlinked the flats). */
export async function closeInvites(sql: Sql, orgId: string, occupantIds: string[]) {
  if (occupantIds.length) {
    await sql`update resident_invites set revoked_at = now() where org_id = ${orgId} and occupant_id in ${sql(occupantIds)} and revoked_at is null`;
  }
}
/** ADR-041 operator support: frees the mobile number. Flats unlinked, invites closed, the user row kept as deleted. */
export async function removeAccount(sql: Sql, userId: string, reason: string) {
  const r = await sql`update users set deleted_at = now(), active = false, status_reason = ${reason}
    where id = ${userId} and role = 'RESIDENT' and deleted_at is null`;
  if (!r.count) fail(409, "NOT_A_RESIDENT", "Only a resident's account can be removed");
  await sql`delete from user_flats where user_id = ${userId}`;
  await sql`update occupants set user_id = null where user_id = ${userId}`;
  await sql`update resident_invites set revoked_at = now() where accepted_by = ${userId} and revoked_at is null`;
  forget(userId);
}

// --- signing in (ADR-050) ---------------------------------------------------------------------------------------
const wrong = () => fail(401, "WRONG_LOGIN", "Login ID or password is not right. Ask your owner for a new password if you lost it.");
/** Counts a wrong try on every invite of the number; every 5th in a row locks it for 15 minutes. Saved although the call fails. */
async function wrongTry(phone: string) {
  await db`update resident_invites set failed_logins = failed_logins + 1,
    locked_until = case when (failed_logins + 1) % 5 = 0 then now() + interval '15 minutes' else locked_until end where phone = ${phone} and revoked_at is null`;
}
/** Every wrong answer gets the same message. The first sign-in creates the account; each one links the invite's flats. */
export async function residentLogin(phone: string, password: string) {
  requireLoginSetup();
  const all = await db`select i.id, i.org_id, i.occupant_id, i.flat_id, i.relation, i.name, p.pin_hash, coalesce(i.locked_until > now(), false) as locked
    from resident_invites i join occupants o on o.id = i.occupant_id left join resident_invite_pins p on p.invite_id = i.id
    where i.phone = ${phone} and i.revoked_at is null and o.status = 'ACTIVE' and o.deleted_at is null order by i.created_at`;
  if (all.some((i) => i.locked)) fail(429, "TOO_MANY_TRIES", "Too many wrong tries. Try again in 15 minutes.");
  const hit = all.find((i) => matches(password, i.pinHash));
  if (!hit) {
    if (all.length) await wrongTry(phone);
    return wrong();
  }
  // the same person's other flats with this owner open with any of their passwords
  const orgId = hit.orgId as string, name = normalizeName(hit.name), mine = all.filter((i) => i.orgId === orgId && samePerson(i.name, name)), u = await phoneUser(phone);
  if (u && (u.role !== "RESIDENT" || u.orgId !== orgId)) {
    fail(409, "OTHER_ACCOUNT", "This mobile number is already used by another account. Ask your owner to check the number they saved for you.");
  }
  // the account belongs to the person who signed in with it first; another name invited with the same number never gets it
  if (u && !mayUse(u, name)) {
    await wrongTry(phone);
    wrong();
  }
  const userId = u?.id ?? await createLogin();
  await tx(userId, async (sql) => {
    await ensureResident(sql, userId, orgId, name, null, phone);
    for (const i of mine) {
      const row = { userId, flatId: i.flatId, orgId, occupantId: i.occupantId, relation: i.relation, inviteId: i.id };
      await sql`insert into user_flats ${sql(row)} on conflict (user_id, flat_id) do nothing`;
      await sql`update resident_invites set accepted_at = coalesce(accepted_at, now()), accepted_by = ${userId} where id = ${i.id}`;
      if (i.relation === "PRIMARY") await linkUser(sql, orgId, i.occupantId, userId);
    }
    await sql`update resident_invites set failed_logins = 0, locked_until = null where phone = ${phone} and failed_logins > 0`;
  });
  return await signIn(userId);
}
