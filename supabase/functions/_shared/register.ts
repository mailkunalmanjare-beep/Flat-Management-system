// P1-OCC-09: an owner's old register (a photo of a page, or an Excel sheet) becomes tenants. The AI only proposes rows;
// the owner checks every row on the screen, then "Add all" saves each row on its own.
import type { Hono } from "npm:hono@4.13.27";
import { aiReady, image, readThis } from "./ai.ts";
import { billNewLease } from "./billing.ts";
import { isDate, today } from "./dates.ts";
import { db, tx } from "./db.ts";
import { admin, ApiException, body, type Env, env, fail, invalid } from "./http.ts";
import { allow } from "./notify.ts";
import { createLease, createOccupant, lockFlat, oneLease } from "./occupant.ts";
import { dec, list, need, obj, str, text, uuid, PHONE_MSG, PHONE_OR_BLANK, date } from "./valid.ts";
import { readXlsx } from "./xlsx.ts";

const PROMPT = "This is a page of an Indian landlord's rent register (a photo of a notebook or of a printout), or the text of their Excel sheet. " +
  "Return one row per tenant or flat that has a person written against it, in the order written. Copy only what is written; use null when a value is missing or unreadable. " +
  "flat: the flat or room number as written (e.g. 'B-301', 'Room 4'). name: the tenant's full name. phone: the tenant's mobile number, digits only. " +
  "rent: monthly rent in rupees as a number. deposit: security deposit in rupees. startDate: the date the tenant moved in or the agreement started, as YYYY-MM-DD, null when unsure. " +
  "family: the other people living with the tenant (name, mobile if written, relation if written). notes: anything else written for that row, short. " +
  "Skip headings, totals and empty lines. Hindi or Marathi names: write them in English letters.";
const S = { type: ["string", "null"] }, N = { type: ["number", "null"] };
const FIELDS = {
  rows: {
    type: "array",
    items: {
      type: "object", additionalProperties: false,
      required: ["flat", "name", "phone", "rent", "deposit", "startDate", "family", "notes"],
      properties: {
        flat: S, name: S, phone: S, rent: N, deposit: N, startDate: S, notes: S,
        family: { type: "array", items: { type: "object", additionalProperties: false, required: ["name", "phone", "relation"], properties: { name: { type: "string" }, phone: S, relation: S } } },
      },
    },
  },
};
type Row = { flat: string | null; name: string | null; phone: string | null; rent: number | null; deposit: number | null; startDate: string | null; family: { name: string; phone: string | null; relation: string | null }[]; notes: string | null };

const key = (s: string) => s.toUpperCase().replace(/[^A-Z0-9]/g, "");
const words = (s: string | null) => s?.trim().replace(/\s+/g, " ") || null;
/** A 10-digit Indian mobile becomes +91…; anything else is kept for the owner to fix. */
const mobile = (s: string | null) => {
  const d = (s ?? "").replace(/\D/g, "");
  return /^(91)?[6-9]\d{9}$/.test(d) ? "+91" + d.slice(-10) : d || null;
};
const money = (n: number | null) => typeof n === "number" && n >= 0 && n < 1e8 ? Math.round(n * 100) / 100 : null;

async function readRegister(orgId: string, userId: string, f: File) {
  const name = f.name.toLowerCase(), excel = name.endsWith(".xlsx"), photo = /^image\/(jpeg|png)$/.test(f.type) || /\.(jpe?g|png)$/.test(name);
  if ((!excel && !photo) || f.size > 8_000_000) invalid("Choose a photo (JPG or PNG) or an Excel file (.xlsx) up to 8 MB", "file");
  if (!aiReady()) fail(503, "AI_NOT_READY", "Reading registers is not set up yet. Ask the operator to add the OpenAI key.");
  if (!(await allow("register:" + userId, 60))) fail(429, "TOO_MANY", "Too many pages this hour. Try again later.");
  const bytes = new Uint8Array(await f.arrayBuffer());
  let what: { image: string } | { text: string };
  if (excel) {
    let rows: string[][];
    try {
      rows = readXlsx(bytes);
    } catch {
      return invalid("This Excel file could not be opened. Save it again as .xlsx", "file");
    }
    what = { text: rows.slice(0, 300).map((r) => r.join("\t")).join("\n").slice(0, 60_000) };
  } else what = { image: image(bytes, f.type === "image/png" || name.endsWith(".png")) };
  const a = await readThis({ name: "rent_register", model: env("OPENAI_REGISTER_MODEL", "gpt-4o"), prompt: PROMPT, fields: FIELDS, seconds: 90 }, what);
  if (!a || !Array.isArray(a.rows)) fail(502, "AI_NOT_READ", "The page could not be read. Take a clearer photo in good light, one page at a time.");
  // the owner's flats, to find each row's flat: "a 101", "A-101" and "B Wing 301" all match
  const flats = await db`select f.id, f.number, b.name as block from flats f left join blocks b on b.id = f.block_id where f.org_id = ${orgId} and f.deleted_at is null`;
  const index = new Map<string, string | null>();
  for (const x of flats) {
    for (const k of new Set([key(x.number), x.block && key(x.block + x.number), x.block && key(x.block[0] + x.number)].filter(Boolean) as string[])) {
      index.set(k, index.has(k) && index.get(k) !== x.id ? null : x.id); // the same number twice: let the owner choose
    }
  }
  return {
    rows: (a!.rows as Row[]).filter((r) => words(r.name) || r.phone).map((r) => ({
      flatId: r.flat ? index.get(key(r.flat)) ?? index.get(key(r.flat).replace(/^(ROOM|FLAT|NO)/, "")) ?? null : null,
      flat: r.flat, name: words(r.name), phone: mobile(r.phone), rent: money(r.rent), deposit: money(r.deposit),
      startDate: r.startDate && isDate(r.startDate) && r.startDate <= today() ? r.startDate : null,
      family: (r.family ?? []).filter((m) => words(m.name)).map((m) => ({ name: words(m.name)!, phone: mobile(m.phone), relation: words(m.relation) })),
      notes: words(r.notes),
    })),
  };
}

const PHONE = str({ re: PHONE_OR_BLANK, msg: PHONE_MSG });
const IMPORT = obj({
  rows: need(list(obj({
    flatId: need(uuid),
    name: text({ max: 100 }),
    phone: PHONE,
    rent: dec(0, 10_000_000),
    deposit: dec(0, 100_000_000),
    startDate: date(),
    family: list(obj({ name: text({ max: 100 }), phone: PHONE }), 0, 20),
  }), 1, 200)),
});

export function registerRoutes(app: Hono<Env>) {
  app.post("/register/read", async (c) => {
    const t = admin(c), f = (await c.req.parseBody())["file"];
    if (!(f instanceof File)) return invalid("Choose a photo or an Excel file", "file");
    return c.json(await readRegister(t.orgId, t.userId, f));
  });
  /** Every row in its own transaction: one wrong row is reported, the others are saved. */
  app.post("/register/import", async (c) => {
    const t = admin(c), r = await body(c, IMPORT), results = [];
    for (const x of r.rows!) {
      try {
        const leaseId = await oneLease(tx(t.userId, async (sql) => {
          await lockFlat(sql, t.orgId, x.flatId);
          const occupantId = await createOccupant(sql, t, x.flatId, { name: x.name.trim(), phone: x.phone || null, kind: "TENANT" });
          for (const m of x.family ?? []) await createOccupant(sql, t, x.flatId, { name: m.name.trim(), phone: m.phone || null, kind: "FAMILY" });
          if (!(Number(x.rent) > 0)) return null;
          return await createLease(sql, t, {
            flatId: x.flatId, occupantId, startDate: x.startDate ?? today(), endDate: null, monthlyRent: x.rent!, depositAmount: x.deposit,
            rentIncreasePct: null, dueDay: null, graceDays: null, meterReading: null, meterReadOn: null,
          });
        }));
        if (leaseId) await billNewLease(t.orgId, leaseId, t.userId); // this month only, never old months
        results.push({ ok: true });
      } catch (e) {
        if (!(e instanceof ApiException)) throw e;
        results.push({ ok: false, code: e.code, message: e.message });
      }
    }
    return c.json({ results });
  });
}
