// P1-CTK-01 (ADR-054): the caretaker's own small set of answers. They take cash for due bills, read meters and see open complaints.
// The database shows this role nothing and every other endpoint refuses it, so rent, profit, expenses and deposits cannot reach them.
import type { Hono } from "npm:hono@4.13.27";
import { openInvoices } from "./billing.ts";
import { monthOf, today } from "./dates.ts";
import { db, refused, type Sql, tx } from "./db.ts";
import { downloadUrl, isKey } from "./files.ts";
import { ApiException, body, type C, caretaker, type Env, fail, forget, found, id, invalid, isUuid, none, notFound, owner, pdfResponse, type Tenant } from "./http.ts";
import { makePassword, matches, normalizeName } from "./invite.ts";
import { saveReading, scan } from "./meter.ts";
import { inr, num, paise } from "./money.ts";
import { receiptSms } from "./notice.ts";
import { activeLease, lease } from "./occupant.ts";
import { idemKey, idempotent, payAdvance, payInvoice, receiptPdf, told } from "./payment.ts";
import { flatInfo } from "./property.ts";
import { createLogin, requireLoginSetup, setBanned, signIn } from "./supabase_auth.ts";
import { dec, list, need, obj, PHONE, PHONE_MSG, str, text, uuid } from "./valid.ts";

const MOBILE = text({ re: PHONE, msg: PHONE_MSG }), PLACES = list(need(uuid), 1, 200);
/** Cash they took themselves and that was not reversed. Bills paid from a tenant's advance are not cash. */
const CASH = (sql: Sql) => sql`p.mode = 'CASH' and p.type in ('INVOICE','ADVANCE') and not exists (select 1 from payments r where r.reverses_payment_id = p.id)`;

// --- the owner's side ---------------------------------------------------------------------------------------------
const inUse = () => fail(409, "PHONE_IN_USE", "This mobile number is already used by another person in the app. Use the caretaker's own number.", "phone");
async function requirePlaces(sql: Sql, orgId: string, ids: string[] | null) {
  if (!ids) return;
  const [n] = await sql`select count(*)::int as n from properties where org_id = ${orgId} and deleted_at is null and id = any(${ids}::uuid[])`;
  if (n.n !== new Set(ids).size) notFound("Property");
}
async function hire(t: Tenant, r: { name: string; phone: string; propertyIds: string[] | null }) {
  requireLoginSetup();
  await requirePlaces(db, t.orgId, r.propertyIds);
  if ((await db`select 1 from users where phone = ${r.phone} and deleted_at is null
    union all select 1 from resident_invites i join occupants o on o.id = i.occupant_id where i.phone = ${r.phone} and i.revoked_at is null and o.status = 'ACTIVE' and o.deleted_at is null`).length) inUse();
  const userId = await createLogin(), { password, pinHash } = makePassword();
  await tx(t.userId, async (sql) => {
    await sql`insert into users ${sql({ id: userId, orgId: t.orgId, role: "CARETAKER", name: normalizeName(r.name), phone: r.phone, authMethod: "PHONE" })}`;
    await sql`insert into caretakers ${sql({ userId, orgId: t.orgId, propertyIds: r.propertyIds, pinHash, createdBy: t.userId })}`;
  }).catch((e) => refused(e, "phone") ? inUse() : Promise.reject(e));
  return { id: userId, password };
}
/** The payments keep their name; the number can be used again. */
async function dismiss(t: Tenant, userId: string) {
  await tx(t.userId, async (sql) => {
    if (!(await sql`delete from caretakers where user_id = ${userId} and org_id = ${t.orgId}`).count) notFound("Caretaker");
    await sql`update users set active = false, deleted_at = now() where id = ${userId}`;
  });
  forget(userId);
  await setBanned(userId, true).catch((e) => console.error("Ban caretaker", e)); // the server refuses them already
}

// --- signing in: mobile number + the password the owner shared -----------------------------------------------------
async function login(phone: string, password: string) {
  requireLoginSetup();
  const [k] = await db`select k.user_id, k.pin_hash, coalesce(k.locked_until > now(), false) as locked from caretakers k join users u on u.id = k.user_id
    where u.phone = ${phone} and u.active and u.deleted_at is null`;
  if (k?.locked) fail(429, "TOO_MANY_TRIES", "Too many wrong tries. Try again in 15 minutes.");
  if (!k || !matches(password, k.pinHash)) {
    if (k) {
      await db`update caretakers set failed_logins = failed_logins + 1,
        locked_until = case when (failed_logins + 1) % 5 = 0 then now() + interval '15 minutes' else locked_until end where user_id = ${k.userId}`;
    }
    fail(401, "WRONG_LOGIN", "Mobile number or password is not right. Ask the owner for a new password if you lost it.");
  }
  await db`update caretakers set failed_logins = 0, locked_until = null, last_login_at = now() where user_id = ${k.userId}`;
  return await signIn(k.userId);
}

// --- the caretaker's side ------------------------------------------------------------------------------------------
/** Reads the row each time, so a removed caretaker or a changed building works at once. */
async function me(c: C) {
  const t = caretaker(c), [k] = await db`select property_ids from caretakers where user_id = ${t.userId} and org_id = ${t.orgId}`;
  if (!k) fail(403, "ACCOUNT_DISABLED", "This login is disabled. Contact the owner.");
  return { ...t, places: k.propertyIds as string[] | null };
}
type Me = Awaited<ReturnType<typeof me>>;
const here = (t: Me, sql: Sql, column = "f.property_id") => sql`(${t.places}::uuid[] is null or ${sql(column)} = any(${t.places}::uuid[]))`;
async function requireFlat(t: Me, flatId: string) {
  const f = await flatInfo(t.orgId, flatId);
  if (t.places && !t.places.includes(f.propertyId)) notFound("Flat");
}
async function home(t: Me) {
  const [flats, bills, readings, complaints, payments, [set], [sum]] = await Promise.all([
    db`select f.id, f.number, b.name as block, p.name as property, o.name as tenant, o.phone, o.id as occupant_id, coalesce(o.message_language, (select message_language from org_settings where org_id = f.org_id)) as language
      from flats f join properties p on p.id = f.property_id left join blocks b on b.id = f.block_id
      left join leases l on l.flat_id = f.id and l.status = 'ACTIVE' and l.deleted_at is null left join occupants o on o.id = l.occupant_id
      where f.org_id = ${t.orgId} and f.deleted_at is null and p.deleted_at is null and ${here(t, db)} order by p.name, b.name nulls first, f.floor, f.number`,
    db`select i.flat_id, i.occupant_id, i.invoice_no, i.kind, i.period, i.due_date, i.total - i.amount_paid as balance from invoices i join flats f on f.id = i.flat_id
      where i.org_id = ${t.orgId} and i.status in ('UNPAID','PARTIAL','OVERDUE') and ${here(t, db)} order by i.due_date, i.invoice_no`,
    db`select distinct on (m.flat_id) m.flat_id, m.reading, m.units, m.read_on from meter_readings m join flats f on f.id = m.flat_id
      where m.org_id = ${t.orgId} and m.deleted_at is null and ${here(t, db)} order by m.flat_id, m.created_at desc, m.id`,
    db`select c.id, c.title, c.description, c.category, c.priority, c.status, c.preferred_visit, c.created_at, f.number, b.name as block, p.name as property, o.name as tenant, o.phone,
        (select coalesce(array_agg(a.file_key order by a.file_key), '{}') from complaint_attachments a where a.complaint_id = c.id) as file_keys
      from complaints c join properties p on p.id = c.property_id left join flats f on f.id = c.flat_id left join blocks b on b.id = f.block_id
      left join leases l on l.flat_id = f.id and l.status = 'ACTIVE' and l.deleted_at is null left join occupants o on o.id = l.occupant_id
      where c.org_id = ${t.orgId} and c.deleted_at is null and c.status in ('OPEN','IN_PROGRESS','REOPENED') and ${here(t, db, "c.property_id")} order by c.created_at desc`,
    db`select p.id, p.amount, p.receipt_no, p.paid_at, f.number, b.name as block, o.name as tenant from payments p join flats f on f.id = p.flat_id left join blocks b on b.id = f.block_id
      left join occupants o on o.id = p.occupant_id where p.org_id = ${t.orgId} and p.created_by = ${t.userId} and ${CASH(db)} order by p.paid_at desc limit 50`,
    db`select electricity_rate from org_settings where org_id = ${t.orgId}`,
    db`select coalesce(sum(p.amount), 0) as amount, count(*)::int as count from payments p where p.org_id = ${t.orgId} and p.created_by = ${t.userId} and ${CASH(db)}
      and (p.paid_at at time zone 'Asia/Kolkata')::date = ${today()}::date`,
  ]);
  const label = (x: any) => x.number ? (x.block ? `${x.block}-${x.number}` : x.number) : null, rs = (v: unknown) => num(paise(v as string)), last = new Map(readings.map((m) => [m.flatId, m]));
  return {
    rate: set?.electricityRate == null ? null : Number(set.electricityRate),
    today: { amount: rs(sum.amount), count: sum.count },
    flats: flats.map((f) => {
      const own = bills.filter((b) => b.flatId === f.id && b.occupantId === f.occupantId), m = last.get(f.id);
      return {
        id: f.id,
        label: label(f),
        property: f.property,
        tenant: f.tenant,
        phone: f.phone,
        language: f.language,
        due: num(own.reduce((s, b) => s + paise(b.balance), 0)),
        bills: own.map((b) => ({ no: b.invoiceNo, kind: b.kind, period: b.period, dueDate: b.dueDate, balance: rs(b.balance) })),
        lastReading: m ? Number(m.reading) : null,
        lastUnits: m?.units == null ? null : Number(m.units),
        lastReadOn: m?.readOn ?? null,
        readThisMonth: !!m && monthOf(m.readOn) === monthOf(today()),
      };
    }),
    complaints: complaints.map(({ number, block, ...c }) => ({ ...c, flat: label({ number, block }) })),
    payments: payments.map(({ number, block, ...p }) => ({ ...p, amount: rs(p.amount), flat: label({ number, block }) })),
  };
}
/** Cash for the open bills, oldest first, on one receipt. Never more than is due: advance rent is recorded by the owner. */
async function takeCash(t: Me, r: { flatId: string; amount: string }, key: string | null) {
  await requireFlat(t, r.flatId);
  const pay = { invoiceId: null, amount: r.amount, mode: "CASH", reference: null, paidOn: null, note: null, advance: false };
  const { paid, fresh } = await idempotent(t, key, async (sql) => {
    const l = await activeLease(t.orgId, r.flatId, sql) ?? fail(409, "LEASE_NOT_ACTIVE", "Nobody is living in this flat");
    await lease(t.orgId, l.id, sql, true); // one payment of a tenant at a time, so the check below stays true
    const open = (await openInvoices(t.orgId, r.flatId, sql)).filter((i) => i.occupantId === l.occupantId), due = open.reduce((s, i) => s + i.balance, 0), amount = paise(r.amount);
    if (amount > due) fail(400, "AMOUNT_EXCEEDS_DUE", due ? `Only ${inr(due)} is due. Ask the owner to record advance rent.` : "Nothing is due. Ask the owner to record advance rent.", "amount");
    return amount <= open[0].balance ? await payInvoice(sql, t, { ...pay, invoiceId: open[0].id }, key) : await payAdvance(sql, t, l.id, pay, key);
  });
  if (fresh) await receiptSms(t.orgId, paid);
  const [b] = await db`select coalesce(sum(i.total - i.amount_paid), 0) as due from invoices i join payments p on p.id = ${paid.id} and p.occupant_id = i.occupant_id
    where i.org_id = ${t.orgId} and i.flat_id = ${r.flatId} and i.status in ('UNPAID','PARTIAL','OVERDUE')`;
  return { ...await told(paid), left: num(paise(b.due)) };
}
const READING = obj({ flatId: need(uuid), reading: need(dec(0, 99_999_999)), photoKey: str({ max: 200 }), aiReading: dec(0, 99_999_999) });
/** Today's number at the owner's price. What only the owner can solve is said in words the caretaker can pass on. */
async function read(t: Me, r: { flatId: string; reading: string; photoKey: string | null; aiReading: string | null }) {
  await requireFlat(t, r.flatId);
  const [s] = await db`select electricity_rate from org_settings where org_id = ${t.orgId}`;
  try {
    return await saveReading(t, { ...r, readOn: today(), rate: s?.electricityRate ?? null, dueDate: null, bill: true, newMeter: false });
  } catch (e) {
    if (e instanceof ApiException && e.field === "rate") fail(409, "NO_RATE", "The price of one unit is not set. Ask the owner to set it in Light bills.");
    if (e instanceof ApiException && e.code === "READING_TOO_LOW") fail(400, e.code, "This is lower than the last number. Look again. If the meter was changed, tell the owner.", "reading");
    throw e;
  }
}

export function caretakerRoutes(app: Hono<Env>) {
  app.get("/caretakers", async (c) => {
    const t = owner(c);
    const all = await db`select u.id, u.name, u.phone, k.property_ids, k.last_login_at, k.created_at,
        (select coalesce(sum(p.amount), 0) from payments p where p.org_id = k.org_id and p.created_by = u.id and ${CASH(db)}
          and to_char(p.paid_at at time zone 'Asia/Kolkata', 'YYYY-MM') = ${monthOf(today())}) as collected
      from caretakers k join users u on u.id = k.user_id where k.org_id = ${t.orgId} order by u.name`;
    return c.json(all.map((k) => ({ ...k, collected: num(paise(k.collected)) })));
  });
  app.post("/caretakers", async (c) => {
    const t = owner(c), r = await body(c, obj({ name: text({ max: 100 }), phone: MOBILE, propertyIds: PLACES }));
    return c.json(await hire(t, r), 201);
  });
  app.put("/caretakers/:id", async (c) => {
    const t = owner(c), r = await body(c, obj({ name: text({ max: 100 }), propertyIds: PLACES }));
    await tx(t.userId, async (sql) => {
      await requirePlaces(sql, t.orgId, r.propertyIds);
      if (!(await sql`update caretakers set property_ids = ${r.propertyIds} where user_id = ${id(c)} and org_id = ${t.orgId}`).count) notFound("Caretaker");
      await sql`update users set name = ${normalizeName(r.name)} where id = ${id(c)}`;
    });
    return none(c);
  });
  app.post("/caretakers/:id/password", async (c) => {
    const t = owner(c), { password, pinHash } = makePassword();
    const r = await tx(t.userId, (sql) => sql`update caretakers set pin_hash = ${pinHash}, failed_logins = 0, locked_until = null where user_id = ${id(c)} and org_id = ${t.orgId}`);
    if (!r.count) notFound("Caretaker");
    return c.json({ id: id(c), password });
  });
  app.delete("/caretakers/:id", async (c) => {
    await dismiss(owner(c), id(c));
    return none(c);
  });

  app.post("/caretaker/login", async (c) => {
    const r = await body(c, obj({ phone: MOBILE, password: text({ max: 40 }) }));
    return c.json(await login(r.phone, r.password));
  });
  app.get("/caretaker/home", async (c) => c.json(await home(await me(c))));
  app.post("/caretaker/payments", async (c) => {
    const t = await me(c), r = await body(c, obj({ flatId: need(uuid), amount: need(dec(0.01, 100_000_000)) }));
    return c.json(await takeCash(t, r, idemKey(c)), 201);
  });
  app.get("/caretaker/payments/:id/receipt", async (c) => {
    const t = await me(c);
    found((await db`select 1 from payments where id = ${id(c)} and org_id = ${t.orgId} and created_by = ${t.userId}`)[0], "Payment");
    const r = await receiptPdf(t.orgId, id(c));
    return pdfResponse(r.bytes, r.name);
  });
  app.post("/caretaker/meter-readings/scan", async (c) => {
    const t = await me(c), r = await body(c, obj({ fileKey: text({ max: 200 }), qr: str({ max: 300 }) }));
    if (!isKey(t.orgId, "meters", r.fileKey)) invalid("Take the photo again", "fileKey");
    const s = await scan(t, r.fileKey, r.qr), ok = s.flatId && isUuid(s.flatId) && await requireFlat(t, s.flatId).then(() => true, () => false);
    return c.json({ ...s, flatId: ok ? s.flatId : null });
  });
  app.post("/caretaker/meter-readings", async (c) => {
    const t = await me(c);
    return c.json(await read(t, await body(c, READING)), 201);
  });
  /** Only the photos and voice notes of complaints they can see. */
  app.get("/caretaker/files", async (c) => {
    const t = await me(c), key = c.req.query("key") ?? "";
    const [a] = await db`select 1 from complaint_attachments a join complaints c on c.id = a.complaint_id where a.org_id = ${t.orgId} and a.file_key = ${key} and c.deleted_at is null and ${here(t, db, "c.property_id")}`;
    found(a, "File");
    return c.json({ url: await downloadUrl(t.orgId, key) });
  });
}
