// Light bills (P3-OPR-06, ADR-049): a sticker beside each electricity meter, a photo of both, then units × price becomes the tenant's bill.
import { randomInt } from "node:crypto";
import type { Hono } from "npm:hono@4.13.27";
import qrcode from "npm:qrcode-generator@1.4.4";
import { aiReady, readPhoto } from "./ai.ts";
import { cancelRow, invoice, save as saveInvoice } from "./billing.ts";
import { manualLine, plain } from "./calc.ts";
import { addDays, dmy, monthOf, today } from "./dates.ts";
import { db, type Sql, tx } from "./db.ts";
import { isKey } from "./files.ts";
import { admin, body, type Env, env, fail, found, id, invalid, isUuid, none, pdfResponse, type Tenant } from "./http.ts";
import { paise, rupees } from "./money.ts";
import { allow } from "./notify.ts";
import { activeLease } from "./occupant.ts";
import { buildPdf } from "./pdf.ts";
import { flatInfo, requireProperty } from "./property.ts";
import { bool, date, dec, need, obj, type Out, str, uuid } from "./valid.ts";

// --- the sticker's number: 5 digits + a Luhn check digit ---------------------------------------------------------
const check = (d: string) => [...d].reverse().reduce((s, c, i) => s + (i % 2 ? +c : +c * 2 > 9 ? +c * 2 - 9 : +c * 2), 0) * 9 % 10;
export const withCheck = (five: string) => five + check(five);
export const isCode = (c: unknown): c is string => typeof c === "string" && /^\d{6}$/.test(c) && withCheck(c.slice(0, 5)) === c;
const QR = "FLATMETER:";

/** Stickers of a property's flats (or of one flat); a flat without a number gets one that never changes. */
async function stickers(t: Tenant, propertyId: string, flatId: string | null): Promise<Uint8Array> {
  const rows = await tx(t.userId, async (sql) => {
    await requireProperty(t.orgId, propertyId, sql);
    const flats = await sql`select f.id, f.number, f.meter_code, b.name as block, p.name as property from flats f join properties p on p.id = f.property_id
      left join blocks b on b.id = f.block_id where f.org_id = ${t.orgId} and f.property_id = ${propertyId} and f.deleted_at is null
      ${flatId ? sql`and f.id = ${flatId}` : sql``} order by b.name nulls first, f.floor, f.number for update of f`;
    if (!flats.length) fail(404, "NOT_FOUND", "Add flats to this property first");
    const used = new Set((await sql`select meter_code from flats where org_id = ${t.orgId} and meter_code is not null`).map((f) => f.meterCode));
    const fresh: { id: string; code: string }[] = [];
    for (const f of flats) {
      while (!f.meterCode) {
        const c = withCheck(String(randomInt(10_000, 100_000)));
        if (used.has(c)) continue;
        used.add(f.meterCode = c);
        fresh.push({ id: f.id, code: c });
      }
    }
    if (fresh.length) {
      await sql`update flats f set meter_code = x.code from unnest(${fresh.map((f) => f.id)}::uuid[], ${fresh.map((f) => f.code)}::text[]) as x(id, code) where f.id = x.id`;
    }
    return flats;
  });
  return await buildPdf((p) =>
    p.stickers(rows.map((f) => {
      const q = qrcode(0, "M");
      q.addData(QR + f.meterCode);
      q.make();
      return { title: f.block ? `${f.block}-${f.number}` : f.number, top: f.property, code: f.meterCode, size: q.getModuleCount(), dark: (r, c) => q.isDark(r, c) };
    })), null);
}

// --- reading a photo ------------------------------------------------------------------------------------------------
const PROMPT = "This photo shows an electricity meter in India and usually a paper sticker beside it. Return only what is clearly visible; use null when unsure. " +
  "code: the 6-digit number after the word METER on the paper sticker (digits only), never a number printed on the meter itself. " +
  "reading: the total energy reading in kWh on the meter's display or number wheels, as a number. Ignore leading zeros, the serial number, the year, the rating and the meter constant. " +
  "When the last wheel is red or after a decimal point it is a decimal digit. " +
  "unit: KWH when the number is the total kWh (or the meter has plain number wheels), OTHER when the display shows something else such as kVA, kVAh, voltage, date or time, UNKNOWN when there is no readable meter. " +
  "sure: true only when every digit of the reading is sharp and readable.";
const FIELDS = {
  code: { type: ["string", "null"] },
  reading: { type: ["number", "null"] },
  unit: { type: "string", enum: ["KWH", "OTHER", "UNKNOWN"] },
  sure: { type: "boolean" },
};
export type Scan = { flatId: string | null; reading: number | null; problem: "NOT_READ" | "NOT_KWH" | "NOT_SURE" | null };
/** The flat (the app's own QR reading wins) and the number on the meter. The owner checks both before saving. */
async function scan(t: Tenant, fileKey: string, qr: string | null): Promise<Scan> {
  const may = aiReady() && await allow("meter:" + t.userId, 300), a = may ? await readPhoto(t.orgId, fileKey, { name: "electricity_meter", model: env("OPENAI_METER_MODEL", "gpt-4o"), prompt: PROMPT, fields: FIELDS }) : null;
  const n = a?.reading, reading = a?.unit !== "UNKNOWN" && typeof n === "number" && n >= 0 && n < 1e8 ? Number(rupees(paise(n))) : null;
  const seen = typeof a?.code === "string" ? a.code.replace(/\D/g, "") : null;
  const code = [qr?.startsWith(QR) ? qr.slice(QR.length) : null, seen].find(isCode);
  const [f] = code ? await db`select id from flats where org_id = ${t.orgId} and meter_code = ${code} and deleted_at is null` : [];
  return { flatId: f?.id ?? null, reading, problem: reading === null ? "NOT_READ" : a!.unit === "OTHER" ? "NOT_KWH" : a!.sure === true ? null : "NOT_SURE" };
}

// --- saving a reading ------------------------------------------------------------------------------------------------
const PHOTO = str({ max: 200 });
const READING = obj({
  flatId: need(uuid),
  reading: need(dec(0, 99_999_999)),
  readOn: need(date()),
  rate: dec(0, 9_999),
  dueDate: date(),
  bill: bool,
  newMeter: bool,
  photoKey: PHOTO,
  aiReading: dec(0, 99_999_999),
});
const lastOf = async (sql: Sql, orgId: string, flatId: string) =>
  (await sql`select * from meter_readings where org_id = ${orgId} and flat_id = ${flatId} and deleted_at is null order by created_at desc, id limit 1`)[0];
const show = (n: number) => plain(rupees(n));

/** One transaction per flat (its row is locked): the same reading sent twice uses 0 units the second time, so it never bills twice. */
const saveReading = (t: Tenant, r: Out<typeof READING>) =>
  tx(t.userId, async (sql) => {
    await flatInfo(t.orgId, r.flatId, sql);
    await sql`select 1 from flats where id = ${r.flatId} for update`;
    if (r.readOn > today()) invalid("The reading date cannot be in the future", "readOn");
    if (r.photoKey && !isKey(t.orgId, "meters", r.photoKey)) invalid("Take the photo again", "photoKey");
    const last = await lastOf(sql, t.orgId, r.flatId), now = paise(r.reading), before = last && !r.newMeter ? paise(last.reading) : null; // hundredths, like money
    if (last && r.readOn < last.readOn) invalid(`The last reading was on ${dmy(last.readOn)}. Choose that day or later.`, "readOn");
    if (before !== null && now < before) {
      fail(400, "READING_TOO_LOW", `The last reading was ${show(before)}. Check the number, or tick "New meter" if the meter was changed.`, "reading");
    }
    const units = before === null ? null : now - before, lease = await activeLease(t.orgId, r.flatId, sql);
    const charge = r.bill && lease !== null && units !== null && units > 0;
    if (charge && !(Number(r.rate) > 0)) invalid("Enter the price of one unit", "rate");
    const rate = r.rate === null ? null : rupees(paise(r.rate));
    const line = charge ? manualLine("ELECTRICITY", `Light bill ${show(before!)} to ${show(now)}`, rupees(units), rate!) : null;
    let invoiceId: string | null = null;
    if (line && line.amount > 0) {
      const due = r.dueDate ?? addDays(today(), 7);
      if (due < today()) invalid("Due date cannot be in the past", "dueDate");
      invoiceId = await saveInvoice(sql, t.orgId, r.flatId, lease, "ADHOC", monthOf(r.readOn), due, [line], t.userId);
    }
    if (rate) await sql`update org_settings set electricity_rate = ${rate} where org_id = ${t.orgId} and electricity_rate is null`; // the first price becomes the usual one
    const row = {
      orgId: t.orgId,
      flatId: r.flatId,
      occupantId: lease?.occupantId ?? null,
      readOn: r.readOn,
      reading: rupees(now),
      previous: before === null ? null : rupees(before),
      units: units === null ? null : rupees(units),
      rate: line && rate,
      amount: line && rupees(line.amount),
      photoKey: r.photoKey || null,
      aiReading: r.aiReading && rupees(paise(r.aiReading)),
      invoiceId,
      createdBy: t.userId,
    };
    const [m] = await sql`insert into meter_readings ${sql(row)} returning id`;
    return { id: m.id as string, invoiceId, units: row.units && Number(row.units), amount: row.amount && Number(row.amount) };
  });
/** A mistake: only the newest reading of a flat, and its unpaid bill is cancelled with it. */
const removeReading = (t: Tenant, readingId: string) =>
  tx(t.userId, async (sql) => {
    const [m] = await sql`select flat_id from meter_readings where id = ${readingId} and org_id = ${t.orgId} and deleted_at is null`;
    await sql`select 1 from flats where id = ${found(m, "Reading").flatId} for update`;
    const last = await lastOf(sql, t.orgId, m.flatId);
    if (last?.id !== readingId) fail(409, "NOT_LAST_READING", "Only the newest reading of a flat can be deleted");
    if (last.invoiceId) {
      const i = await invoice(t.orgId, last.invoiceId, sql, true);
      if (i.amountPaid > 0 && i.status !== "CANCELLED") fail(409, "INVOICE_HAS_PAYMENTS", "This light bill has a payment. Reverse the payment first.");
      if (i.status !== "CANCELLED") await cancelRow(sql, i.id, "Meter reading deleted");
    }
    await sql`update meter_readings set deleted_at = now() where id = ${readingId}`;
  });

// --- the owner's main meter (one per property, switched on in Settings): main − tenants = what the owner used ---
const MAIN = obj({ propertyId: need(uuid), reading: need(dec(0, 99_999_999)), readOn: need(date()), newMeter: bool });
const saveMain = (t: Tenant, r: Out<typeof MAIN>) =>
  tx(t.userId, async (sql) => {
    const [p] = await sql`select id, main_meter from properties where id = ${r.propertyId} and org_id = ${t.orgId} and deleted_at is null for update`;
    if (!found(p, "Property").mainMeter) fail(409, "NO_MAIN_METER", "Turn on the main meter of this property in Settings first");
    if (r.readOn > today()) invalid("The reading date cannot be in the future", "readOn");
    const [last] = await sql`select reading, read_on from main_meter_readings where property_id = ${p.id} and deleted_at is null order by created_at desc, id limit 1`;
    if (last && r.readOn < last.readOn) invalid(`The last reading was on ${dmy(last.readOn)}. Choose that day or later.`, "readOn");
    const now = paise(r.reading), before = last && !r.newMeter ? paise(last.reading) : null;
    if (before !== null && now < before) fail(400, "READING_TOO_LOW", `The last reading was ${show(before)}. Check the number, or tick "The meter was changed".`, "reading");
    const units = before === null ? null : rupees(now - before);
    const row = { orgId: t.orgId, propertyId: p.id, readOn: r.readOn, reading: rupees(now), previous: before === null ? null : rupees(before), units, createdBy: t.userId };
    const [m] = await sql`insert into main_meter_readings ${sql(row)} returning id`;
    return { id: m.id as string, units: units && Number(units) };
  });
const removeMain = (t: Tenant, readingId: string) =>
  tx(t.userId, async (sql) => {
    const [m] = await sql`select property_id from main_meter_readings where id = ${readingId} and org_id = ${t.orgId} and deleted_at is null`;
    await sql`select 1 from properties where id = ${found(m, "Reading").propertyId} for update`;
    const [last] = await sql`select id from main_meter_readings where property_id = ${m.propertyId} and deleted_at is null order by created_at desc, id limit 1`;
    if (last.id !== readingId) fail(409, "NOT_LAST_READING", "Only the newest reading can be deleted");
    await sql`update main_meter_readings set deleted_at = now() where id = ${readingId}`;
  });

export function meterRoutes(app: Hono<Env>) {
  app.put("/properties/:id/main-meter", async (c) => {
    const t = admin(c), r = await body(c, obj({ on: bool }));
    await tx(t.userId, async (sql) => {
      await requireProperty(t.orgId, id(c), sql);
      await sql`update properties set main_meter = ${r.on} where id = ${id(c)} and org_id = ${t.orgId}`;
    });
    return none(c);
  });
  app.post("/main-meter-readings", async (c) => {
    const t = admin(c);
    return c.json(await saveMain(t, await body(c, MAIN)), 201);
  });
  app.delete("/main-meter-readings/:id", async (c) => {
    await removeMain(admin(c), id(c));
    return none(c);
  });
  app.get("/meters/stickers", async (c) => {
    const t = admin(c), p = c.req.query("propertyId"), f = c.req.query("flatId") || null;
    if (!isUuid(p) || (f && !isUuid(f))) return fail(400, "BAD_REQUEST", "Choose a property");
    return pdfResponse(await stickers(t, p, f), "meter-stickers");
  });
  app.post("/meter-readings/scan", async (c) => {
    const t = admin(c), r = await body(c, obj({ fileKey: need(PHOTO), qr: str({ max: 300 }) }));
    if (!isKey(t.orgId, "meters", r.fileKey)) invalid("Take the photo again", "fileKey");
    return c.json(await scan(t, r.fileKey, r.qr));
  });
  app.post("/meter-readings", async (c) => {
    const t = admin(c);
    return c.json(await saveReading(t, await body(c, READING)), 201);
  });
  app.delete("/meter-readings/:id", async (c) => {
    await removeReading(admin(c), id(c));
    return none(c);
  });
  app.put("/settings/electricity-rate", async (c) => {
    const t = admin(c), r = await body(c, obj({ rate: need(dec(0.01, 9_999, "Enter the price of one unit")) }));
    await tx(t.userId, (sql) => sql`update org_settings set electricity_rate = ${rupees(paise(r.rate))} where org_id = ${t.orgId}`);
    return none(c);
  });
}
