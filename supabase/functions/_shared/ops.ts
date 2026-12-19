// Port of ops/ (ADR-041, 042, P1-OPS-01..09) and queue/OpsJobsController. Reads are counts, totals and owner contacts, never tenants' names,
// bills or documents. Every change is written to audit_logs with only {op, reason}.
import type { Hono } from "npm:hono@4.13.27";
import { addDays, clock, istInstant, monthOf, today } from "./dates.ts";
import { db, refused, type Sql, tx } from "./db.ts";
import { admin, body, type Env, env, fail, forget, found, id, invalid, none, notFound, superAdmin, trim } from "./http.ts";
import { removeAccount } from "./invite.ts";
import { num, paise } from "./money.ts";
import { setOrgStatus } from "./platform.ts";
import { deadJobs, retryJob } from "./queue.ts";
import { audit } from "./review.ts";
import { emailOwnerInvite, setBanned } from "./supabase_auth.ts";
import { date, email, need, obj, oneOf, PHONE, PHONE_MSG, str, text, type V } from "./valid.ts";

const monthStart = () => istInstant(monthOf(today()) + "-01");
const LAST_ACTIVITY = db`(select max(a.at) from audit_logs a where a.org_id = o.id) as last_activity`;
const FLATS = db`(select count(*) from flats f where f.org_id = o.id and f.deleted_at is null) as flats`;

async function dashboard() {
  const [t] = await db`select (select count(*) from organizations) as organizations,
      (select count(*) from organizations where status = 'SUSPENDED') as suspended,
      (select count(*) from flats where deleted_at is null) as flats,
      (select count(*) from occupants where status = 'ACTIVE' and deleted_at is null) as tenants,
      (select count(*) from users where role = 'RESIDENT' and deleted_at is null) as resident_logins,
      (select coalesce(sum(case when type = 'REVERSAL' then -amount else amount end), 0) from payments
        where type in ('INVOICE', 'REVERSAL') and paid_at >= ${monthStart()}) as collected`;
  const { collected, ...counts } = t;
  const plans = await db`select plan_code, count(*) as n from organizations group by plan_code order by plan_code`;
  const newOrganizations = await db`select to_char(m, 'YYYY-MM') as month,
      (select count(*) from organizations o where date_trunc('month', o.created_at at time zone 'Asia/Kolkata') = m) as count
    from generate_series(date_trunc('month', ${today()}::date::timestamp) - interval '11 months', date_trunc('month', ${today()}::date::timestamp), interval '1 month') m`;
  const expiringSoon = await db`select id, name, plan_code, plan_valid_till from organizations
    where plan_valid_till between ${today()} and ${addDays(today(), 7)} and status = 'ACTIVE' order by plan_valid_till`;
  return {
    ...counts,
    byPlan: Object.fromEntries(plans.map((p) => [p.planCode, p.n])),
    collectedThisMonth: num(paise(collected)),
    newOrganizations,
    expiringSoon,
    failedJobs: await deadJobs().then((j) => j.length, () => -1), // queues not reachable: the dashboard still shows
  };
}
/** Search: name, owner's email or phone; filters by plan and status. */
function organizations(q: string | null, plan: string | null, status: string | null) {
  const like = q && `%${q.toLowerCase()}%`;
  return db`select o.id, o.name, o.plan_code, o.plan_valid_till, o.status, ${FLATS}, ${LAST_ACTIVITY}, ow.email as owner_email, ow.phone as owner_phone
    from organizations o left join lateral (select u.email, u.phone from users u where u.org_id = o.id and u.role = 'OWNER_ADMIN'
      and u.deleted_at is null order by u.created_at limit 1) ow on true
    where (${like}::text is null or lower(o.name) like ${like} or lower(coalesce(ow.email, '')) like ${like} or coalesce(ow.phone, '') like ${like})
      and (${plan}::text is null or o.plan_code = ${plan}) and (${status}::text is null or o.status = ${status})
    order by o.created_at desc limit 500`;
}
async function organization(orgId: string) {
  const admins = await db`select id, name, email, phone, role, active from users
    where org_id = ${orgId} and role in ('OWNER_ADMIN', 'SUB_ADMIN') and deleted_at is null order by created_at`;
  const [o] = await db`select o.id, o.name, o.plan_code, o.plan_valid_till, o.status, o.status_reason, o.created_at, ${LAST_ACTIVITY}, ${FLATS}, p.max_flats,
      (select count(*) from properties x where x.org_id = o.id and x.deleted_at is null) as properties,
      (select count(*) from occupants x where x.org_id = o.id and x.status = 'ACTIVE' and x.deleted_at is null) as tenants,
      (select count(*) from users x where x.org_id = o.id and x.role = 'RESIDENT' and x.deleted_at is null) as resident_logins,
      (select count(*) from message_logs m where m.org_id = o.id and m.channel in ('SMS', 'WHATSAPP') and m.created_at >= ${monthStart()}) as messages_this_month,
      p.monthly_messages
    from organizations o join plans p on p.code = o.plan_code where o.id = ${orgId}`;
  return { ...found(o, "Organization"), admins };
}
/** P1-OPS-07: digits search the phones of every account; words search owners and staff only. A resident shows without name and email. */
function users(q: string) {
  const digits = q.replace(/\D/g, ""), byPhone = digits.length >= 4 && digits.length * 2 >= q.replace(/[\s+()-]/g, "").length;
  if (q.length < 3) invalid("Type at least 3 characters", "q");
  const like = `%${q.toLowerCase()}%`;
  return db`select u.id, case when u.role <> 'RESIDENT' then u.name end as name, case when u.role <> 'RESIDENT' then u.email end as email, u.phone, u.role,
      u.org_id, o.name as org_name, u.active, u.deleted_at is not null as removed, u.created_at, au.last_sign_in_at as last_sign_in
    from users u left join organizations o on o.id = u.org_id left join auth.users au on au.id = u.id
    where ${byPhone ? db`u.phone like ${`%${digits}%`}` : db`u.role <> 'RESIDENT' and (lower(u.name) like ${like} or lower(coalesce(u.email, '')) like ${like})`}
    order by u.deleted_at nulls first, u.created_at desc limit 20`;
}

// --- logins ---------------------------------------------------------------------------------------------------------
async function target(sql: Sql, operator: string, userId: string) {
  if (operator === userId) fail(409, "OWN_ACCOUNT", "You can't change your own login here");
  const u = found((await sql`select role, org_id from users where id = ${userId} and deleted_at is null`)[0], "User");
  return u.role === "SUPER_ADMIN" ? fail(409, "OPERATOR_ACCOUNT", "Operator logins are managed in Supabase") : u;
}
/** Best effort: the API already refuses the login; a failed ban only means its old session refreshes until it fails. */
const ban = (userId: string, banned: boolean) => setBanned(userId, banned).catch((e) => console.error(`Ban=${banned} failed for user ${userId}: ${e.message}`));
async function setUserActive(operator: string, userId: string, active: boolean, reason: string) {
  await tx(operator, async (sql) => {
    const u = await target(sql, operator, userId);
    await sql`update users set ${sql({ active, statusReason: active ? null : reason })} where id = ${userId}`;
    await audit(sql, u.orgId, operator, "users", userId, active ? "ENABLE" : "DISABLE", reason);
  });
  forget(userId);
  await ban(userId, !active);
}
/** Frees a resident's mobile number; owners are disabled, never removed. */
async function removeResident(operator: string, userId: string, reason: string) {
  await tx(operator, async (sql) => {
    const u = await target(sql, operator, userId);
    if (u.role !== "RESIDENT") fail(409, "NOT_A_RESIDENT", "Only a resident's account can be removed. Disable an owner's login instead.");
    await removeAccount(sql, userId, reason);
    await audit(sql, u.orgId, operator, "users", userId, "REMOVE", reason);
  });
  await ban(userId, true);
}

// --- owner invites (P1-OPS-09, ADR-042) --------------------------------------------------------------------------------
type Sent = { id: string; emailSent: boolean; emailError: string | null };
/** The invite exists either way; without an email the operator copies the message. */
async function emailInvite(inviteId: string, address: string | null, name: string): Promise<Sent> {
  if (!address) return { id: inviteId, emailSent: false, emailError: "No email address: copy the message and send it yourself." };
  try {
    await emailOwnerInvite(address, name, env("ADMIN_SITE_URL", "https://flatapp-admin-three.vercel.app").replace(/\/+$/, "") + "/");
  } catch {
    return { id: inviteId, emailSent: false, emailError: "The email could not be sent. Copy the message and send it yourself." };
  }
  await db`update owner_invites set email_sent_at = now() where id = ${inviteId}`;
  return { id: inviteId, emailSent: true, emailError: null };
}
const INVITE = obj({
  name: text({ max: 120 }),
  email: email(254),
  phone: str({ re: PHONE, msg: PHONE_MSG }),
  planCode: text({ max: 20 }),
  validTill: date(),
});
async function inviteOwner(operator: string, r: ReturnType<typeof INVITE>): Promise<Sent> {
  const mail = trim(r.email)?.toLowerCase() ?? null, field = mail ? "email" : "phone", name = r.name.trim();
  if (!mail && !r.phone) fail(400, "CONTACT_REQUIRED", "Add an email or a mobile number", "email");
  if (!(await db`select 1 from plans where code = ${r.planCode}`).length) invalid("Unknown plan", "planCode");
  if ((await db`select 1 from users where deleted_at is null and (lower(email) = ${mail} or phone = ${r.phone})`).length) {
    fail(409, "ALREADY_HAS_ACCOUNT", "This email or mobile number already has an account", field);
  }
  const row = { name, email: mail, phone: r.phone, planCode: r.planCode, planValidTill: r.planCode === "FREE" ? null : r.validTill, invitedBy: operator };
  const inviteId: string = await tx(operator, async (sql) => {
    const [i] = await sql`insert into owner_invites ${sql(row)} returning id`;
    await audit(sql, null, operator, "owner_invites", i.id, "INVITE");
    return i.id;
  }).catch((e) => e?.code === "23505" ? fail(409, "INVITE_EXISTS", "There is already an open invite for this email or mobile number", field) : Promise.reject(e));
  return await emailInvite(inviteId, mail, name); // saved first: a failed email still leaves an invite to share
}

// --- announcements ---------------------------------------------------------------------------------------------------------
const instant: V<Date | null> = (x, p) => {
  if (x == null || x === "") return null;
  const d = typeof x === "string" && /^\d{4}-\d\d-\d\dT.+(Z|[+-]\d\d:\d\d)$/.test(x) ? new Date(x) : null;
  return d && !isNaN(d.getTime()) ? d : invalid("This value is not valid", p);
};
const ANNOUNCEMENT = obj({ message: text({ max: 500 }), planCode: str({ max: 20 }), startsAt: instant, endsAt: need(instant) });
function announcement(r: ReturnType<typeof ANNOUNCEMENT>) {
  const startsAt = r.startsAt ?? clock.now();
  if (r.endsAt <= startsAt) invalid("The end must be after the start", "endsAt");
  return { message: r.message.trim(), planCode: trim(r.planCode), startsAt, endsAt: r.endsAt };
}
const unknownPlan = (e: unknown) => refused(e, "plan_code") ? invalid("Unknown plan", "planCode") : Promise.reject(e);
const REASON = obj({ reason: text({ max: 300 }) });

export function opsRoutes(app: Hono<Env>) {
  app.get("/ops/dashboard", async (c) => {
    superAdmin(c);
    return c.json(await dashboard());
  });
  app.get("/ops/organizations", async (c) => {
    superAdmin(c);
    return c.json(await organizations(trim(c.req.query("q")), trim(c.req.query("plan")), trim(c.req.query("status"))));
  });
  app.get("/ops/organizations/:id", async (c) => {
    superAdmin(c);
    return c.json(await organization(id(c)));
  });
  /** Who did what, when; never the old or new values (they hold tenants' data). */
  app.get("/ops/organizations/:id/activity", async (c) => {
    superAdmin(c);
    return c.json(await db`select a.entity, a.action, a.after ->> 'op' as op, coalesce(u.name, 'System') as who, a.at
      from audit_logs a left join users u on u.id = a.user_id where a.org_id = ${id(c)} order by a.at desc limit 50`);
  });
  app.put("/ops/organizations/:id/status", async (c) => {
    const op = superAdmin(c), r = await body(c, obj({ status: need(oneOf("ACTIVE|SUSPENDED")), reason: text({ max: 300 }) })), reason = r.reason.trim();
    await tx(op, async (sql) => {
      await setOrgStatus(sql, id(c), r.status);
      await sql`update organizations set status_reason = ${reason} where id = ${id(c)}`;
      await audit(sql, id(c), op, "organizations", id(c), r.status === "ACTIVE" ? "REACTIVATE" : "SUSPEND", reason);
    });
    forget(); // again after the commit: a request in between may have remembered the old status
    return none(c);
  });

  app.get("/ops/users", async (c) => {
    superAdmin(c);
    return c.json(await users((c.req.query("q") ?? "").trim()));
  });
  for (const [path, active] of [["disable", false], ["enable", true]] as const) {
    app.post("/ops/users/:id/" + path, async (c) => {
      const op = superAdmin(c), r = await body(c, REASON);
      await setUserActive(op, id(c), active, r.reason.trim());
      return none(c);
    });
  }
  app.post("/ops/users/:id/remove", async (c) => {
    const op = superAdmin(c), r = await body(c, REASON);
    await removeResident(op, id(c), r.reason.trim());
    return none(c);
  });

  app.get("/ops/announcements", async (c) => {
    superAdmin(c);
    return c.json(await db`select id, message, plan_code, starts_at, ends_at, created_at from announcements order by created_at desc limit 100`);
  });
  app.post("/ops/announcements", async (c) => {
    const op = superAdmin(c), a = announcement(await body(c, ANNOUNCEMENT));
    const [r] = await tx(op, (sql) => sql`insert into announcements ${sql({ ...a, createdBy: op })} returning id`).catch(unknownPlan);
    return c.json({ id: r.id }, 201);
  });
  app.put("/ops/announcements/:id", async (c) => {
    const op = superAdmin(c), a = announcement(await body(c, ANNOUNCEMENT));
    const r = await tx(op, (sql) => sql`update announcements set ${sql(a)} where id = ${id(c)}`).catch(unknownPlan);
    return r.count ? none(c) : notFound("Announcement");
  });
  app.delete("/ops/announcements/:id", async (c) => {
    const op = superAdmin(c);
    await tx(op, (sql) => sql`delete from announcements where id = ${id(c)}`);
    return none(c);
  });
  /** Owners and staff close a banner; it stays closed for them. */
  app.post("/announcements/:id/dismiss", async (c) => {
    const t = admin(c);
    await db`insert into announcement_dismissals (announcement_id, user_id) select id, ${t.userId} from announcements where id = ${id(c)} on conflict do nothing`;
    return none(c);
  });

  app.get("/ops/owner-invites", async (c) => {
    superAdmin(c);
    return c.json(await db`select i.id, i.name, i.email, i.phone, i.plan_code, i.plan_valid_till as valid_till,
        case when i.revoked_at is not null then 'REVOKED' when i.accepted_at is not null then 'ACCEPTED' else 'PENDING' end as status,
        i.org_id, o.name as org_name, i.created_at, i.email_sent_at
      from owner_invites i left join organizations o on o.id = i.org_id order by i.created_at desc limit 200`);
  });
  app.post("/ops/owner-invites", async (c) => {
    const op = superAdmin(c);
    return c.json(await inviteOwner(op, await body(c, INVITE)), 201);
  });
  app.post("/ops/owner-invites/:id/resend", async (c) => {
    superAdmin(c);
    const [i] = await db`select email, name from owner_invites where id = ${id(c)} and accepted_at is null and revoked_at is null`;
    found(i, "Open invite");
    return c.json(await emailInvite(id(c), i.email, i.name));
  });
  app.post("/ops/owner-invites/:id/revoke", async (c) => {
    const op = superAdmin(c), r = await body(c, REASON);
    await tx(op, async (sql) => {
      const u = await sql`update owner_invites set revoked_at = now() where id = ${id(c)} and accepted_at is null and revoked_at is null`;
      if (!u.count) notFound("Open invite");
      await audit(sql, null, op, "owner_invites", id(c), "REVOKE", r.reason.trim());
    });
    return none(c);
  });

  /** P1-OPS-04: failed background jobs. */
  app.get("/ops/jobs", async (c) => {
    superAdmin(c);
    return c.json(await deadJobs());
  });
  app.post("/ops/jobs/:queue/:id/retry", async (c) => {
    superAdmin(c);
    await retryJob(c.req.param("queue"), c.req.param("id"));
    return none(c);
  });
}
