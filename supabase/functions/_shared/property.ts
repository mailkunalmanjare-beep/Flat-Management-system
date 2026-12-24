// Port of property/: properties, blocks, flats (P1-PROP-01..05, 07, 09). Lists and details are read by the apps under RLS.
import type { Hono } from "npm:hono@4.13.27";
import { db, refused, type Sql, tx } from "./db.ts";
import { isKey } from "./files.ts";
import { admin, ApiException, body, type Env, fail, fileResponse, found, id, invalid, none, type Tenant, trim } from "./http.ts";
import { sortedDays } from "./platform.ts";
import { bool, dec, int, list, need, obj, oneOf, type Out, str, text, uuid } from "./valid.ts";
import { readXlsx, writeXlsx, XLSX } from "./xlsx.ts";

const PROPERTY = obj({
  name: text({ max: 120 }),
  address: str({ max: 300 }),
  city: str({ max: 80 }),
  state: str({ max: 80 }),
  pincode: str({ re: /^$|^[1-9][0-9]{5}$/, msg: "Enter a 6-digit pincode" }),
  photoKey: str({ max: 300 }),
});
const BLOCK = obj({ name: text({ max: 40 }) });
const NEW_FLAT = {
  number: text({ max: 20, re: /^[A-Za-z0-9/ -]+$/, msg: "Use letters, digits, space, / or -" }),
  floor: int(-5, 200),
  type: need(oneOf("ROOM|1RK|1BHK|2BHK|3BHK|4BHK|SHOP|OFFICE|OTHER")),
};
const AREA = dec(1, 1_000_000, "Area must be more than 0");
const FLAT = obj({ propertyId: need(uuid), blockId: uuid, ...NEW_FLAT, areaSqft: AREA, status: oneOf("VACANT|MAINTENANCE|OCCUPIED") });
const FLATS = obj({ blockId: uuid, newBlockName: str({ max: 40 }), flats: need(list(obj(NEW_FLAT), 1, 300)) });
const REMINDERS = obj({ enabled: bool, offsets: list(need(int(-30, 30)), 0, 8) });

// --- for other modules ---
export type FlatInfo = {
  id: string;
  propertyId: string;
  propertyName: string;
  number: string;
  areaSqft: string | null;
  status: string;
  remindersEnabled: boolean;
  reminderOffsets: number[] | null;
  /** "A-101 · Sunrise Towers" */
  label: string;
};
/** A live flat of the organization, else 404. */
export async function flatInfo(orgId: string, flatId: string | null, sql: Sql = db): Promise<FlatInfo> {
  const [f] = await sql`select f.id, f.property_id, p.name as property_name, f.number, f.area_sqft, f.status, f.reminders_enabled, f.reminder_offsets
    from flats f join properties p on p.id = f.property_id where f.id = ${flatId} and f.org_id = ${orgId} and f.deleted_at is null`;
  found(f, "Flat");
  return { ...f, label: `${f.number} · ${f.propertyName}` } as FlatInfo;
}
export async function requireProperty(orgId: string, propertyId: string, sql: Sql = db) {
  found((await sql`select 1 from properties where id = ${propertyId} and org_id = ${orgId} and deleted_at is null`)[0], "Property");
}
/** P1-PROP-05: a lease sets OCCUPIED, ending it sets VACANT; part of the caller's transaction. */
export async function setOccupied(sql: Sql, orgId: string, flatId: string, occupied: boolean) {
  const [f] = await sql`select status from flats where id = ${flatId} and org_id = ${orgId} and deleted_at is null for update`;
  if (found(f, "Flat").status === "MAINTENANCE" && occupied) fail(409, "FLAT_UNDER_MAINTENANCE", "Set the flat to Vacant before adding a lease");
  await sql`update flats set status = ${occupied ? "OCCUPIED" : "VACANT"} where id = ${flatId}`;
}

// --- helpers ---
const live = async (sql: Sql, table: "properties" | "blocks" | "flats", orgId: string, rowId: string, what: string) =>
  found((await sql`select * from ${sql(table)} where id = ${rowId} and org_id = ${orgId} and deleted_at is null for update`)[0], what);
/** Flats the plan still allows (null = no limit). The organization row is locked, so parallel requests cannot pass the limit together. */
async function room(sql: Sql, orgId: string): Promise<{ max: number | null; left: number }> {
  await sql`select 1 from organizations where id = ${orgId} for update`;
  const [r] = await sql`select p.max_flats, (select count(*) from flats where org_id = o.id and deleted_at is null) as n
    from organizations o join plans p on p.code = o.plan_code where o.id = ${orgId}`;
  return { max: r.maxFlats, left: r.maxFlats === null ? Infinity : r.maxFlats - r.n };
}
const limitText = (max: number | null) => `Your plan allows ${max} flats. Upgrade your plan to add more.`;
async function requireRoom(sql: Sql, orgId: string, adding: number) {
  const r = await room(sql, orgId);
  if (adding > r.left) fail(403, "PLAN_FLAT_LIMIT", limitText(r.max));
}
const blockTaken = () => fail(409, "BLOCK_NAME_TAKEN", "This property already has a block with that name", "name");
async function createBlock(sql: Sql, orgId: string, propertyId: string, name: string): Promise<string> {
  const [b] = await sql`insert into blocks ${sql({ orgId, propertyId, name: name.trim() })} on conflict do nothing returning id`;
  return b ? b.id : blockTaken();
}
async function blockIdFor(sql: Sql, orgId: string, propertyId: string, name: string): Promise<string> {
  const [b] = await sql`select id from blocks where property_id = ${propertyId} and name = ${name} and deleted_at is null`;
  return b ? b.id : await createBlock(sql, orgId, propertyId, name);
}
async function checkBlock(sql: Sql, orgId: string, propertyId: string, blockId: string | null) {
  if (
    blockId &&
    !(await sql`select 1 from blocks where id = ${blockId} and property_id = ${propertyId} and org_id = ${orgId} and deleted_at is null`).length
  ) fail(400, "BLOCK_NOT_IN_PROPERTY", "Choose a block of this property", "blockId");
}
/** The fields of a flat request, after the block and number checks. */
async function flatFields(sql: Sql, orgId: string, r: Out<typeof FLAT>, self: string | null) {
  await checkBlock(sql, orgId, r.propertyId, r.blockId);
  const number = r.number.trim().toUpperCase();
  const taken = await sql`select id from flats where property_id = ${r.propertyId} and block_id is not distinct from ${r.blockId}
    and number = ${number} and deleted_at is null`;
  if (taken.some((f) => f.id !== self)) fail(409, "FLAT_NUMBER_TAKEN", `Flat ${number} already exists here`, "number");
  return { blockId: r.blockId, number, floor: r.floor, type: r.type, areaSqft: r.areaSqft };
}
/** Unique indexes are the real guard; a race past the check becomes the same 409. */
const unique = <T>(work: Promise<T>, code: string, field: string) =>
  work.catch((e) => refused(e) ? fail(409, code, "This value is already used", field) : Promise.reject(e));
/** A photo that is not sent stays; "" removes it. */
function photoField(orgId: string, key: string | null) {
  if (key && !isKey(orgId, "properties", key)) fail(400, "INVALID_FILE_KEY", "Upload the photo again", "photoKey");
  return key === null ? {} : { photoKey: key || null };
}
const propertyFields = (orgId: string, r: Out<typeof PROPERTY>) => ({
  ...photoField(orgId, r.photoKey),
  name: r.name.trim(),
  address: trim(r.address),
  city: trim(r.city),
  state: trim(r.state),
  pincode: trim(r.pincode),
});

// --- import (P1-PROP-07) ---
const COLUMNS = ["Block", "Flat number", "Floor", "Type", "Area (sq ft)"], MAX_ROWS = 1000;
const LABEL: Record<string, string> = {
  number: "Flat number",
  type: "Type (use Single room, 1RK, 1BHK, 2BHK, 3BHK, 4BHK, SHOP, OFFICE or OTHER)",
  areaSqft: "Area",
  floor: "Floor",
};
const IMPORT_ROW = obj({ ...NEW_FLAT, areaSqft: AREA });
class RowError extends Error {}
const toNumber = (s: string, what: string, re: RegExp) => {
  const v = s.replaceAll(",", "");
  if (v && !re.test(v)) throw new RowError(what + " must be a number");
  return v || null;
};
async function importFlats(t: Tenant, propertyId: string, bytes: Uint8Array) {
  await requireProperty(t.orgId, propertyId);
  let rows: string[][];
  try {
    rows = readXlsx(bytes);
  } catch {
    return fail(400, "INVALID_FILE", "Upload the .xlsx template filled in", "file");
  }
  if (rows.length > MAX_ROWS + 1) fail(400, "TOO_MANY_ROWS", `Import at most ${MAX_ROWS} flats at a time`, "file");
  // One transaction that reads the property's blocks and numbers once: 1,000 rows must fit in the function's 2 s of CPU.
  return await unique(tx(t.userId, async (sql) => {
    const space = await room(sql, t.orgId);
    const blocks = new Map<string, string>(
      (await sql`select id, name from blocks where property_id = ${propertyId} and deleted_at is null`).map((b) => [b.name, b.id]),
    );
    const taken = new Set((await sql`select block_id, number from flats where property_id = ${propertyId} and deleted_at is null`)
      .map((f) => f.blockId + "|" + f.number));
    const good: Record<string, unknown>[] = [], errors: { row: number; number: string; message: string }[] = [];
    for (let i = 1; i < rows.length; i++) {
      const [block, number, floor, type, area] = COLUMNS.map((_, k) => rows[i][k] ?? "");
      if (!(block + number + floor + type + area)) continue;
      try {
        const raw = {
          number,
          floor: toNumber(floor, "Floor", /^-?\d{1,9}$/),
          type: type.toUpperCase().replace(/\s/g, "").replace(/^SINGLE(ROOM)?$/, "ROOM"),
          areaSqft: toNumber(area, "Area", /^-?\d{1,9}(\.\d{1,9})?$/),
        };
        const f = IMPORT_ROW(raw, ""), no = f.number.trim().toUpperCase();
        if (block.length > 40) throw new RowError("Block: use at most 40 letters");
        if (good.length >= space.left) throw new RowError(limitText(space.max));
        if (block && !blocks.has(block)) blocks.set(block, await createBlock(sql, t.orgId, propertyId, block));
        const blockId = blocks.get(block) ?? null;
        if (taken.has(blockId + "|" + no)) throw new RowError(`Flat ${no} already exists here`);
        taken.add(blockId + "|" + no);
        good.push({ orgId: t.orgId, propertyId, blockId, number: no, floor: f.floor, type: f.type, areaSqft: f.areaSqft, createdBy: t.userId });
      } catch (e) {
        if (e instanceof RowError) errors.push({ row: i + 1, number, message: e.message });
        else if (e instanceof ApiException) errors.push({ row: i + 1, number, message: `${LABEL[e.field ?? ""] ?? "Row"}: ${e.message}` });
        else throw e; // a database problem, not a row problem
      }
    }
    for (let i = 0; i < good.length; i += 500) await sql`insert into flats ${sql(good.slice(i, i + 500))}`;
    return { created: good.length, errors };
  }), "FLAT_NUMBER_TAKEN", "file");
}

export function propertyRoutes(app: Hono<Env>) {
  app.post("/properties", async (c) => {
    const t = admin(c), r = await body(c, PROPERTY), row = { orgId: t.orgId, createdBy: t.userId, ...propertyFields(t.orgId, r) };
    const [p] = await tx(t.userId, (sql) => sql`insert into properties ${sql(row)} returning id`);
    return c.json({ id: p.id }, 201);
  });
  app.put("/properties/:id", async (c) => {
    const t = admin(c), r = await body(c, PROPERTY);
    await tx(t.userId, async (sql) => {
      const p = await live(sql, "properties", t.orgId, id(c), "Property");
      await sql`update properties set ${sql(propertyFields(t.orgId, r))} where id = ${p.id}`;
    });
    return none(c);
  });
  app.delete("/properties/:id", async (c) => {
    const t = admin(c);
    await tx(t.userId, async (sql) => {
      const p = await live(sql, "properties", t.orgId, id(c), "Property");
      if ((await sql`select 1 from flats where property_id = ${p.id} and deleted_at is null limit 1`).length) {
        fail(409, "PROPERTY_HAS_FLATS", "Archive this property's flats first");
      }
      await sql`update properties set deleted_at = now() where id = ${p.id}`;
    });
    return none(c);
  });

  app.post("/properties/:id/blocks", async (c) => {
    const t = admin(c), r = await body(c, BLOCK), propertyId = id(c);
    const blockId = await tx(t.userId, async (sql) => {
      await requireProperty(t.orgId, propertyId, sql);
      return await createBlock(sql, t.orgId, propertyId, r.name);
    });
    return c.json({ id: blockId }, 201);
  });
  app.put("/blocks/:id", async (c) => {
    const t = admin(c), r = await body(c, BLOCK);
    await tx(t.userId, async (sql) => {
      const b = await live(sql, "blocks", t.orgId, id(c), "Block");
      await sql`update blocks set name = ${r.name.trim()} where id = ${b.id}`;
    }).catch((e) => refused(e, "blocks_uq") ? blockTaken() : Promise.reject(e));
    return none(c);
  });
  app.delete("/blocks/:id", async (c) => {
    const t = admin(c);
    await tx(t.userId, async (sql) => {
      const b = await live(sql, "blocks", t.orgId, id(c), "Block");
      const inside = await sql`select number, status from flats where block_id = ${b.id} and deleted_at is null order by number for update`;
      const occupied = inside.filter((f) => f.status === "OCCUPIED").map((f) => f.number);
      if (occupied.length) fail(409, "BLOCK_HAS_TENANTS", "End the leases of these flats first: " + occupied.join(", "));
      await sql`update flats set deleted_at = now() where block_id = ${b.id} and deleted_at is null`;
      await sql`update blocks set deleted_at = now() where id = ${b.id}`;
    });
    return none(c);
  });

  app.post("/flats", async (c) => {
    const t = admin(c), r = await body(c, FLAT);
    const flatId = await unique(
      tx(t.userId, async (sql) => {
        await requireProperty(t.orgId, r.propertyId, sql);
        await requireRoom(sql, t.orgId, 1);
        const row = { orgId: t.orgId, propertyId: r.propertyId, createdBy: t.userId, ...await flatFields(sql, t.orgId, r, null) };
        return (await sql`insert into flats ${sql(row)} returning id`)[0].id;
      }),
      "FLAT_NUMBER_TAKEN",
      "number",
    );
    return c.json({ id: flatId }, 201);
  });
  app.post("/properties/:id/flats/bulk", async (c) => {
    const t = admin(c), r = await body(c, FLATS), propertyId = id(c), newBlock = trim(r.newBlockName);
    const created = await unique(
      tx(t.userId, async (sql) => {
        await requireProperty(t.orgId, propertyId, sql);
        if (newBlock && r.blockId) fail(400, "BLOCK_AMBIGUOUS", "Choose a block or name a new one, not both", "newBlockName");
        await checkBlock(sql, t.orgId, propertyId, r.blockId);
        await requireRoom(sql, t.orgId, r.flats.length);
        const blockId = newBlock ? await blockIdFor(sql, t.orgId, propertyId, newBlock) : r.blockId;
        const numbers = r.flats.map((f) => f.number.trim().toUpperCase());
        const used = await sql`select number from flats where property_id = ${propertyId} and block_id is not distinct from ${blockId}
          and number in ${sql(numbers)} and deleted_at is null`;
        const clashes = [...new Set([...used.map((f) => f.number), ...numbers.filter((n, i) => numbers.indexOf(n) !== i)])].sort();
        if (clashes.length) fail(409, "FLAT_NUMBER_TAKEN", "These flat numbers are already used here: " + clashes.join(", "), "flats");
        const rows = r.flats.map((f, i) => ({ orgId: t.orgId, propertyId, blockId, number: numbers[i], floor: f.floor, type: f.type, createdBy: t.userId }));
        await sql`insert into flats ${sql(rows)}`;
        return rows.length;
      }),
      "FLAT_NUMBER_TAKEN",
      "flats",
    );
    return c.json({ created }, 201);
  });
  app.put("/flats/:id", async (c) => {
    const t = admin(c), r = await body(c, FLAT);
    await unique(
      tx(t.userId, async (sql) => {
        const f = await live(sql, "flats", t.orgId, id(c), "Flat");
        if (f.propertyId !== r.propertyId) fail(400, "PROPERTY_CHANGE_NOT_ALLOWED", "A flat cannot move to another property", "propertyId");
        const fields = await flatFields(sql, t.orgId, r, f.id), status = r.status ?? f.status;
        if (status !== f.status && (status === "OCCUPIED" || f.status === "OCCUPIED")) {
          fail(409, "STATUS_SET_BY_LEASE", "Occupied is set by an active lease and cannot be changed here", "status");
        }
        await sql`update flats set ${sql({ ...fields, status })} where id = ${f.id}`;
      }),
      "FLAT_NUMBER_TAKEN",
      "number",
    );
    return none(c);
  });
  app.delete("/flats/:id", async (c) => {
    const t = admin(c);
    await tx(t.userId, async (sql) => {
      const f = await live(sql, "flats", t.orgId, id(c), "Flat");
      if (f.status === "OCCUPIED") fail(409, "FLAT_HAS_ACTIVE_LEASE", "End the lease before archiving this flat");
      await sql`update flats set deleted_at = now() where id = ${f.id}`;
    });
    return none(c);
  });
  /** P1-NOT-04: the flat's own reminder days; null = the organization's. */
  app.put("/flats/:id/reminders", async (c) => {
    const t = admin(c), r = await body(c, REMINDERS), offsets = r.offsets?.length ? sortedDays(r.offsets) : null;
    await tx(t.userId, async (sql) => {
      const f = await live(sql, "flats", t.orgId, id(c), "Flat");
      await sql`update flats set reminders_enabled = ${r.enabled}, reminder_offsets = ${offsets} where id = ${f.id}`;
    });
    return none(c);
  });
  app.post("/properties/:id/flats/import", async (c) => {
    const t = admin(c), f = (await c.req.parseBody())["file"];
    if (!(f instanceof File) || f.size > 2_000_000) return invalid("Upload the .xlsx template filled in", "file");
    return c.json(await importFlats(t, id(c), new Uint8Array(await f.arrayBuffer())));
  });
  app.get("/flats/import-template", () =>
    fileResponse(writeXlsx("Flats", [COLUMNS, ["A", "A-101", 1, "2BHK", 950]]), XLSX, "flats-import-template.xlsx", "attachment"));
}
