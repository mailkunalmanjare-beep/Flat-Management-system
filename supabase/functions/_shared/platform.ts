// Port of platform/: organizations, settings, plans and plan gating (PRD §9).
import type { Hono } from "npm:hono@4.13.27";
import { db, type Sql, tx } from "./db.ts";
import { addDays, today } from "./dates.ts";
import { downloadUrl, isKey, readFile } from "./files.ts";
import { body, type Env, fail, forget, found, id, invalid, none, notFound, owner, superAdmin, trim } from "./http.ts";
import { LANGS } from "./messages.ts";
import { documentNumber, financialYear, num, paise, rupees } from "./money.ts";
import { bool, date, dec, int, list, map, need, obj, oneOf, type Out, str, text } from "./valid.ts";

export const FEATURES = ["AUTO_INVOICE", "RAZORPAY_LINKS", "REMINDERS", "REPORTS", "RESIDENT_APP", "GUARD_APP", "SUB_ADMINS", "STAFF",
  "VENDORS", "PARKING", "METER_BILLING", "AUTOPAY", "ESIGN", "CHECKLISTS", "AMENITIES"];
const TRIAL_DAYS = 14;
const PREFIX = text({ max: 10, re: /^[A-Z0-9-]+$/, msg: "Use capital letters, digits or -" });
const UPI = str({ max: 100, re: /^$|^[\w.-]+@\w+$/, msg: "Enter a UPI ID like name@bank" });

export const INVOICE_DETAILS = obj({ dueDay: need(int(1, 28)), invoicePrefix: PREFIX, receiptPrefix: PREFIX, upiId: UPI });
export type InvoiceDetails = Out<typeof INVOICE_DETAILS>;
export const DEFAULTS: InvoiceDetails = { dueDay: 5, invoicePrefix: "INV", receiptPrefix: "RCP", upiId: null };

/** New organization on a 14-day Pro trial, with its settings; part of the caller's transaction. */
export async function createOrganization(sql: Sql, name: string, d: InvoiceDetails): Promise<string> {
  const org = { name: name.trim(), planCode: "PRO", planValidTill: addDays(today(), TRIAL_DAYS), status: "ACTIVE" };
  const [o] = await sql`insert into organizations ${sql(org)} returning id`;
  await sql`insert into org_settings ${
    sql({ orgId: o.id, dueDay: d.dueDay, invoicePrefix: d.invoicePrefix, receiptPrefix: d.receiptPrefix, upiId: trim(d.upiId) })
  }`;
  return o.id;
}
export async function setPlan(sql: Sql, orgId: string, planCode: string, validTill: string | null) {
  if (!(await sql`select 1 from plans where code = ${planCode}`).length) invalid("Unknown plan", "planCode");
  const till = planCode === "FREE" ? null : validTill;
  const r = await sql`update organizations set plan_code = ${planCode}, plan_valid_till = ${till} where id = ${orgId}`;
  if (!r.count) notFound("Organization");
}
/** P1-OPS-02: suspend / reactivate; other instances follow within 60 s. */
export async function setOrgStatus(sql: Sql, orgId: string, status: string) {
  const r = await sql`update organizations set status = ${status} where id = ${orgId}`;
  if (!r.count) notFound("Organization");
  forget();
}

export type Settings = {
  orgId: string;
  dueDay: number;
  leadDays: number;
  graceDays: number;
  lateFeeType: string;
  lateFeeValue: number;
  reminderOffsets: number[];
  remindersEnabled: boolean;
  allowPartialPayments: boolean;
  invoicePrefix: string;
  receiptPrefix: string;
  upiId: string | null;
  bankDetails: Record<string, string> | null;
  logoKey: string | null;
};
export async function settings(orgId: string, sql: Sql = db): Promise<Settings> {
  const [s] = await sql`select org_id, due_day, lead_days, grace_days, late_fee_type, late_fee_value, reminder_offsets, reminders_enabled,
    allow_partial_payments, invoice_prefix, receipt_prefix, upi_id, bank_details, logo_key from org_settings where org_id = ${orgId}`;
  found(s, "Settings");
  return { ...s, lateFeeValue: Number(s.lateFeeValue) } as Settings;
}
export async function hasFeature(orgId: string, feature: string, sql: Sql = db): Promise<boolean> {
  return (await sql`select 1 from organizations o join plan_features f on f.plan_code = o.plan_code
    where o.id = ${orgId} and f.feature = ${feature}`).length > 0;
}
export async function requireFeature(orgId: string, feature: string, what: string) {
  if (!await hasFeature(orgId, feature)) fail(403, "PLAN_FEATURE", what + " is not in your plan. Upgrade your plan to use it.");
}
export const activeOrgsWithFeature = async (feature: string): Promise<string[]> =>
  (await db`select o.id from organizations o join plan_features f on f.plan_code = o.plan_code
    where o.status = 'ACTIVE' and f.feature = ${feature} order by o.id`).map((r) => r.id);

/** "INV/2026-27/0001". Inside the caller's transaction: the counter row stays locked, and a rollback gives the number back. */
export async function nextNumber(sql: Sql, orgId: string, type: "INVOICE" | "RECEIPT", day: string): Promise<string> {
  const fy = financialYear(day);
  const [r] = await sql`select public.next_number(${orgId}, ${type}, ${fy}) as n, invoice_prefix, receipt_prefix
    from org_settings where org_id = ${orgId}`;
  return documentNumber(type === "INVOICE" ? r.invoicePrefix : r.receiptPrefix, fy, r.n);
}

/** What tenants and staff see instead of "FlatDesk". */
export type Brand = { orgName: string; name: string; logoKey: string | null };
export async function brand(orgId: string): Promise<Brand> {
  const [b] = await db`select o.name as org_name, coalesce(s.brand_name, o.name) as name, s.logo_key
    from organizations o left join org_settings s on s.org_id = o.id where o.id = ${orgId}`;
  return found(b, "Organization") as Brand;
}
/** Null when there is no logo or storage is down: the apps show their own mark. */
export const logoUrl = async (b: Brand, orgId: string) => b.logoKey ? await downloadUrl(orgId, b.logoKey).catch(() => null) : null;
export const logoBytes = async (b: Brand, orgId: string) => b.logoKey ? await readFile(orgId, b.logoKey).catch(() => null) : null;

const SETTINGS = obj({
  dueDay: need(int(1, 28)),
  leadDays: need(int(0, 20)),
  graceDays: need(int(0, 30)),
  lateFeeType: need(oneOf("NONE|FIXED|PERCENT")),
  lateFeeValue: need(dec(0, 100000)),
  reminderOffsets: need(list(need(int(-30, 30)), 0, 8)),
  remindersEnabled: bool,
  allowPartialPayments: bool,
  invoicePrefix: PREFIX,
  receiptPrefix: PREFIX,
  upiId: UPI,
  bankDetails: map(/^(accountName|accountNumber|ifsc|bankName|branch)$/, str({ max: 100 }), 6),
});
const ORGANIZATION = obj({ name: text({ max: 120 }), brandName: str({ max: 60 }), logoKey: str({ max: 300 }) });
const ORG_PLAN = obj({ planCode: need(oneOf("FREE|BASIC|PRO|PREMIUM")), validTill: date() });
const PLAN = obj({
  name: text({ max: 40 }),
  pricePerFlat: need(dec(0, 10000)),
  maxFlats: int(1),
  monthlyMessages: need(int(0)),
  features: need(list(text(), 0, 50)),
});
export const sortedDays = (a: number[]) => [...new Set(a)].sort((x, y) => x - y);

export function platformRoutes(app: Hono<Env>) {
  app.put("/settings/message-language", async (c) => {
    const t = owner(c), r = await body(c, obj({ language: need(oneOf(LANGS)) }));
    await tx(t.userId, (sql) => sql`update org_settings set message_language = ${r.language} where org_id = ${t.orgId}`);
    return none(c);
  });
  app.put("/settings", async (c) => {
    const t = owner(c), r = await body(c, SETTINGS);
    if (r.lateFeeType === "PERCENT" && Number(r.lateFeeValue) > 100) invalid("A percentage late fee must be 100 or less", "lateFeeValue");
    const bank = r.bankDetails && Object.keys(r.bankDetails).length ? r.bankDetails : null;
    return c.json(await tx(t.userId, async (sql) => {
      await sql`update org_settings set ${
        sql({
          ...r,
          lateFeeValue: r.lateFeeType === "NONE" ? "0" : rupees(paise(r.lateFeeValue)),
          reminderOffsets: sortedDays(r.reminderOffsets),
          upiId: trim(r.upiId),
          bankDetails: bank && sql.json(bank),
        })
      } where org_id = ${t.orgId}`;
      return await settings(t.orgId, sql);
    }));
  });
  app.put("/organization", async (c) => {
    const t = owner(c), r = await body(c, ORGANIZATION), logo = trim(r.logoKey);
    if (logo && !isKey(t.orgId, "logos", logo)) fail(400, "INVALID_FILE_KEY", "Upload the logo again", "logoKey");
    await tx(t.userId, async (sql) => {
      await sql`update organizations set name = ${r.name.trim()} where id = ${t.orgId}`;
      await sql`update org_settings set brand_name = ${trim(r.brandName)}, logo_key = ${logo} where org_id = ${t.orgId}`;
    });
    return none(c);
  });

  // --- operator (P1-OPS-01..03) ---
  app.put("/ops/organizations/:id/plan", async (c) => {
    const op = superAdmin(c), r = await body(c, ORG_PLAN);
    await tx(op, (sql) => setPlan(sql, id(c), r.planCode, r.validTill));
    return none(c);
  });
  app.get("/ops/plans", async (c) => {
    superAdmin(c);
    const rows = await db`select p.code, p.name, p.price_per_flat, p.max_flats, p.monthly_messages,
      coalesce((select array_agg(f.feature order by f.feature) from plan_features f where f.plan_code = p.code), '{}') as features
      from plans p order by p.price_per_flat, p.code`;
    return c.json(rows.map((p) => ({ ...p, pricePerFlat: num(paise(p.pricePerFlat)) })));
  });
  app.put("/ops/plans/:code", async (c) => {
    const op = superAdmin(c), r = await body(c, PLAN), code = c.req.param("code");
    const features = [...new Set(r.features)];
    await tx(op, async (sql) => {
      const u = await sql`update plans set ${
        sql({ name: r.name.trim(), pricePerFlat: rupees(paise(r.pricePerFlat)), maxFlats: r.maxFlats, monthlyMessages: r.monthlyMessages })
      } where code = ${code}`;
      if (!u.count) notFound("Plan");
      if (features.some((f) => !FEATURES.includes(f))) invalid("Unknown feature", "features");
      await sql`delete from plan_features where plan_code = ${code}`;
      if (features.length) await sql`insert into plan_features ${sql(features.map((feature) => ({ planCode: code, feature })))}`;
    });
    return none(c);
  });
}
