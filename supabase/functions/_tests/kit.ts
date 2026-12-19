// Test world: a fresh copy of the migrated database, real signed tokens, and a fake outside world (fetch).
import { name, SECRET, SUPA, vars } from "./env.ts"; // first: the modules under test read it while loading
import postgres from "npm:postgres@3.4.11";
import { exportJWK, generateKeyPair, SignJWT } from "npm:jose@5.10.0";
import assert from "node:assert/strict";

const PG = vars.SUPABASE_DB_URL!.slice(0, -name.length);
export { SECRET, vars };

const root = postgres(PG + "postgres", { max: 1, onnotice: () => {} });
for (let i = 0;; i++) {
  try {
    await root.unsafe(`create database ${name} template fm_template`);
    break;
  } catch (e) { // another test file is copying the template
    if (i > 100) throw e;
    await new Promise((r) => setTimeout(r, 100));
  }
}
await root.end();

const good = await generateKeyPair("ES256");
const bad = await generateKeyPair("ES256");
const jwk = { ...(await exportJWK(good.publicKey)), kid: "k1", alg: "ES256", use: "sig" };

type Net = (url: string, req: Request) => Response | Promise<Response | undefined> | undefined;
/** Fake outside world; a test pushes handlers to the front. `sent` records every call. */
export const net: Net[] = [];
export const sent: { method: string; url: string; body: string; headers: Headers }[] = [];
export const json = (v: unknown, status = 200) => new Response(JSON.stringify(v), { status, headers: { "content-type": "application/json" } });
export const files = new Map<string, Uint8Array>();
globalThis.fetch = async (input: any, init?: any) => {
  const req = new Request(input, init);
  sent.push({ method: req.method, url: req.url, body: await req.clone().text().catch(() => ""), headers: req.headers });
  for (const h of net) {
    const r = await h(req.url, req.clone());
    if (r) return r;
  }
  const p = req.url.replace(SUPA, "");
  if (p === "/auth/v1/.well-known/jwks.json") return json({ keys: [jwk] });
  if (p.startsWith("/storage/v1/object/upload/sign/files/")) return json({ url: p.slice("/storage/v1".length) + "?token=up" });
  if (p.startsWith("/storage/v1/object/sign/files/")) return json({ signedURL: p.slice("/storage/v1".length) + "?token=down" });
  if (p.startsWith("/storage/v1/object/authenticated/files/")) {
    const f = files.get(p.slice("/storage/v1/object/authenticated/files/".length));
    return f ? new Response(f as any) : json({}, 400);
  }
  throw new Error("unexpected call " + req.method + " " + req.url);
};

const { app } = await import("../api/app.ts");
const { clock } = await import("../_shared/dates.ts");
export const { db } = await import("../_shared/db.ts");

/** Sets "today" (noon in India). The database's own now() is not changed. */
export const setToday = (d: string | null) => clock.now = d ? () => new Date(d + "T06:30:00Z") : () => new Date();

type Login = { sub: string; email?: string; phone?: string };
export function token(l: Login, over: Record<string, unknown> = {}, o: { key?: "good" | "bad"; exp?: string } = {}) {
  return new SignJWT({ role: "authenticated", email: l.email ?? "", phone: l.phone ?? "", ...over })
    .setProtectedHeader({ alg: "ES256", kid: "k1" }).setSubject(l.sub).setIssuer(SUPA + "/auth/v1").setAudience("authenticated")
    .setIssuedAt().setExpirationTime(o.exp ?? "1h").sign(o.key === "bad" ? bad.privateKey : good.privateKey);
}

export type Res = { status: number; body: any; headers: Headers; bytes: Uint8Array };
export async function call(method: string, path: string, body?: unknown, headers: Record<string, string> = {}): Promise<Res> {
  const form = body instanceof FormData;
  const r = await app.request("http://x/api/v1" + path, {
    method,
    headers: { ...(body === undefined || form ? {} : { "content-type": "application/json" }), ...headers },
    body: body === undefined ? undefined : form ? body : typeof body === "string" ? body : JSON.stringify(body),
  });
  const bytes = new Uint8Array(await r.arrayBuffer());
  let parsed: any = null;
  if (r.headers.get("content-type")?.includes("json")) parsed = JSON.parse(new TextDecoder().decode(bytes));
  return { status: r.status, body: parsed, headers: r.headers, bytes };
}

export type Client = Awaited<ReturnType<typeof client>>;
export async function client(l: Login) {
  const auth = { authorization: "Bearer " + await token(l) };
  const go = (m: string) => (p: string, b?: unknown, h: Record<string, string> = {}) => call(m, p, b, { ...auth, ...h });
  return { id: l.sub, login: l, get: go("GET"), post: go("POST"), put: go("PUT"), del: go("DELETE"), patch: go("PATCH") };
}

let n = 0;
export const phone = () => "+9198" + String(10000000 + ++n);
export async function login(l: Partial<Login> = {}): Promise<Login> {
  const sub = l.sub ?? crypto.randomUUID();
  const full = { email: `u${++n}@test.local`, ...l, sub };
  await db`insert into auth.users ${db({ id: sub, email: full.email ?? null, phone: full.phone ?? null })}`;
  return full;
}

/** A signed-up owner with their organization. */
export async function owner(orgName = "Sunrise Rentals") {
  const c = await client(await login());
  const r = await c.post("/onboarding", { name: "Asha Patil", phone: phone(), organizationName: orgName });
  ok(r, 201);
  return { ...c, org: r.body.organizationId as string };
}
export type Owner = Awaited<ReturnType<typeof owner>>;
export async function operator() {
  const l = await login();
  await db`insert into users (id, org_id, role, name, email, auth_method) values (${l.sub}, null, 'SUPER_ADMIN', 'Op', ${l.email!}, 'EMAIL')`;
  return client(l);
}

export function ok(r: Res, status = 200) {
  assert.equal(r.status, status, `HTTP ${r.status} ${JSON.stringify(r.body)}`);
  return r.body;
}
export function fails(r: Res, status: number, code: string, field?: string) {
  assert.equal(r.status, status, `HTTP ${r.status} ${JSON.stringify(r.body)}`);
  assert.equal(r.body.code, code, JSON.stringify(r.body));
  if (field !== undefined) assert.equal(r.body.field, field);
  return r.body;
}
export const test = (nme: string, fn: () => unknown) =>
  Deno.test({ name: nme, sanitizeOps: false, sanitizeResources: false, fn: async () => void await fn() });
export { assert };

/** A vacant flat in a new property. */
export async function flat(o: Owner, over: Record<string, unknown> = {}) {
  const propertyId = over.propertyId as string ?? ok(await o.post("/properties", { name: "Tower" }), 201).id;
  const r = await o.post("/flats", { propertyId, number: "A-" + ++n, floor: 1, type: "2BHK", areaSqft: 955, ...over });
  return { propertyId, id: ok(r, 201).id as string };
}
export const TENANT = { name: "Ravi Kumar", phone: "+919812300001", email: "ravi@test.local", startDate: "2026-12-01", endDate: null, monthlyRent: 15000, depositAmount: 30000, dueDay: 5, graceDays: 3 };
/** A flat with a tenant on an active lease. */
export async function home(o: Owner, over: Record<string, unknown> = {}) {
  const f = await flat(o);
  const r = ok(await o.post("/occupants/onboard", { flatId: f.id, ...TENANT, ...over }), 201);
  return { flat: f.id, propertyId: f.propertyId, occupant: r.occupantId as string, lease: r.leaseId as string };
}
export const row = async (q: Promise<any> | any): Promise<any> => {
  const r = await q;
  assert.equal(r.length, 1, `expected one row, got ${r.length}`);
  return { ...r[0] };
};

/** The home's tenant, signed in to the resident app. */
export async function resident(o: Owner, h: { flat: string; occupant: string }, relation = "PRIMARY") {
  const l = await login();
  await db`insert into users ${db({ id: l.sub, orgId: o.org, role: "RESIDENT", name: "Ravi Kumar", email: l.email!, authMethod: "EMAIL" })}`;
  await db`insert into user_flats ${db({ userId: l.sub, flatId: h.flat, orgId: o.org, occupantId: h.occupant, relation })}`;
  if (relation === "PRIMARY") await db`update occupants set user_id = ${l.sub} where id = ${h.occupant}`;
  return client(l);
}
/** Messages waiting in a queue for one organization's message logs. */
export const logs = (org: string) => db`select channel, recipient, template, body, status, error, attempts, id from message_logs where org_id = ${org} order by created_at, id`;
/** The first bill of a home. */
export const bill = async (flatId: string) => (await db`select id, invoice_no from invoices where flat_id = ${flatId} order by invoice_no limit 1`)[0] as { id: string; invoiceNo: string };
