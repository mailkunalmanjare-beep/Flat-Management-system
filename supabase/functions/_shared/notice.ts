// Port of notice/: notices (P1-NOT-01/02), due reminders (P1-NOT-03/04) and the SMS receipt after a payment.
import type { Hono } from "npm:hono@4.13.27";
import { invoice } from "./billing.ts";
import { addDays, clock, dmy, today } from "./dates.ts";
import { db, tx } from "./db.ts";
import { admin, body, type Env, id, invalid, none, notFound, type Tenant } from "./http.ts";
import { paise } from "./money.ts";
import { type Message, sendAll, sendAuto, smsRs } from "./notify.ts";
import { occupantInfo } from "./occupant.ts";
import type { PaymentInfo } from "./payment.ts";
import { activeOrgsWithFeature, brand, hasFeature, settings } from "./platform.ts";
import { requireProperty } from "./property.ts";
import { list, need, obj, oneOf, type Out, str, text, uuid } from "./valid.ts";
import { isKey } from "./files.ts";

const NOTICE = obj({
  title: text({ max: 120 }),
  body: str({ max: 1000 }),
  voiceKey: str({ max: 300 }),
  audience: need(oneOf("ALL|PROPERTY|FLATS")),
  propertyId: uuid,
  flatIds: list(need(uuid), 0, 2000),
  channels: need(list(need(oneOf("SMS|WHATSAPP|PUSH")), 0, 10)),
});
/** Saves and publishes; SMS/WhatsApp go to every current occupant with a phone. Residents also see it in the app (database trigger). */
const publish = (t: Tenant, r: Out<typeof NOTICE>) =>
  tx(t.userId, async (sql) => {
    const one = r.audience === "PROPERTY", some = r.audience === "FLATS", want = [...new Set(r.flatIds ?? [])];
    if (one) await requireProperty(t.orgId, r.propertyId ?? invalid("Choose a property", "propertyId"), sql);
    if (some && !want.length) invalid("Choose at least one flat", "flatIds");
    const flats = (await sql`select id from flats where org_id = ${t.orgId} and deleted_at is null
      ${one ? sql`and property_id = ${r.propertyId}` : some ? sql`and id in ${sql(want)}` : sql``}`).map((f) => f.id as string);
    if (some && flats.length < want.length) notFound("Flat");
    const title = r.title.trim(), text = (r.body ?? "").trim(), voiceKey = r.voiceKey || null, channels = [...new Set(r.channels)];
    if (!text && !voiceKey) invalid("Write the message or record it", "body");
    if (voiceKey && !isKey(t.orgId, "notices", voiceKey)) invalid("Record the message again", "voiceKey");
    const row = { orgId: t.orgId, createdBy: t.userId, title, body: text, voiceKey, audience: r.audience, propertyId: one ? r.propertyId : null, channels };
    const [n] = await sql`insert into notices ${sql({ ...row, publishedAt: clock.now() })} returning id`;
    if (flats.length) {
      await sql`insert into notice_targets (notice_id, flat_id, org_id) select ${n.id}, f.id, f.org_id from flats f where f.id in ${sql(flats)}`;
      const to = await sql`select phone from occupants where org_id = ${t.orgId} and flat_id in ${sql(flats)} and status = 'ACTIVE'
        and deleted_at is null and phone is not null order by created_at`;
      await sendAll(sql, t.orgId, channels.filter((ch) => ch !== "PUSH").flatMap((channel) =>
        to.map((o): Message => ({ channel, recipient: o.phone, template: "NOTICE", body: title + ": " + (text || "Voice message. Open the app to listen."), relatedType: "NOTICE", relatedId: n.id }))));
    }
    return n.id as string;
  });

/** Organizations for the daily 09:00 job; each is one queue message. */
export const orgsToRemind = () => activeOrgsWithFeature("REMINDERS");
/**
 * One SMS per unpaid bill for which today is one of the flat's own reminder days (else the organization's): -3 = 3 days before the due date.
 * Unique per bill and day, so a second run sends nothing. Returns how many were queued.
 */
export async function remindFor(orgId: string): Promise<number> {
  const s = await settings(orgId);
  if (!s.remindersEnabled) return 0;
  const org = (await brand(orgId)).orgName, now = today();
  const rows = await db`select i.id, i.invoice_no, i.due_date, i.total, i.amount_paid, f.number, f.reminder_offsets, o.phone, ${now}::date - i.due_date as day
    from invoices i join flats f on f.id = i.flat_id join occupants o on o.id = i.occupant_id
    where i.org_id = ${orgId} and i.status in ('UNPAID','PARTIAL','OVERDUE') and i.due_date between ${addDays(now, -30)} and ${addDays(now, 30)}
      and f.deleted_at is null and f.reminders_enabled and o.deleted_at is null and o.status = 'ACTIVE' and o.phone is not null order by i.due_date, i.invoice_no`;
  let sent = 0;
  for (const i of rows) {
    if (!(i.reminderOffsets?.length ? i.reminderOffsets : s.reminderOffsets).includes(i.day)) continue;
    const when = i.day < 0 ? "is due on " + dmy(i.dueDate) : i.day === 0 ? "is due today" : "was due on " + dmy(i.dueDate);
    const text = `${org}: ${smsRs(paise(i.total) - paise(i.amountPaid))} for flat ${i.number} (${i.invoiceNo}) ${when}. Please pay to avoid a late fee.`;
    const m = { channel: "SMS", recipient: i.phone, template: "REMINDER_" + i.day, body: text, relatedType: "INVOICE", relatedId: i.id };
    if (await sendAuto(orgId, m)) sent++;
  }
  return sent;
}

/** After a rent payment commits. Best effort: it never fails the payment. */
export async function receiptSms(orgId: string, p: PaymentInfo) {
  if (p.type !== "INVOICE" || !p.invoiceId) return;
  try {
    if (!await hasFeature(orgId, "REMINDERS")) return;
    const i = await invoice(orgId, p.invoiceId), o = i.occupantId ? await occupantInfo(orgId, i.occupantId) : null;
    if (!o?.phone) return;
    const org = (await brand(orgId)).orgName;
    const text = `${org}: received ${smsRs(paise(p.amount))} for ${i.invoiceNo}. Receipt ${p.receiptNo}. Balance ${smsRs(i.balance)}.`;
    await sendAuto(orgId, { channel: "SMS", recipient: o.phone, template: "RECEIPT", body: text, relatedType: "PAYMENT", relatedId: p.id });
  } catch (e) {
    console.warn(`Receipt SMS skipped for payment ${p.id}: ${e instanceof Error ? e.message : e}`);
  }
}

export function noticeRoutes(app: Hono<Env>) {
  app.post("/notices", async (c) => {
    const t = admin(c);
    return c.json({ id: await publish(t, await body(c, NOTICE)) }, 201);
  });
  app.delete("/notices/:id", async (c) => {
    const t = admin(c);
    const r = await tx(t.userId, (sql) => sql`update notices set deleted_at = now() where id = ${id(c)} and org_id = ${t.orgId} and deleted_at is null`);
    if (!r.count) notFound("Notice");
    return none(c);
  });
}
