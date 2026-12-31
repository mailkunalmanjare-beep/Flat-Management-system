// Port of common/ (ApiError, ApiException, ApiExceptionHandler, Tenant) and config/ (SecurityConfig, WebConfig).
import { timingSafeEqual } from "node:crypto";
import { type Context, Hono } from "npm:hono@4.13.27";
import { createLocalJWKSet, type JSONWebKeySet, jwtVerify } from "npm:jose@5.10.0";
import { db } from "./db.ts";

export const env = (k: string, or = "") => Deno.env.get(k)?.trim() || or;
export const supabaseUrl = () => env("SUPABASE_URL").replace(/\/+$/, "");

export class ApiException extends Error {
  constructor(public status: number, public code: string, message: string, public field: string | null = null) {
    super(message);
  }
}
export const fail = (status: number, code: string, message: string, field?: string): never => {
  throw new ApiException(status, code, message, field ?? null);
};
export const notFound = (what: string): never => fail(404, "NOT_FOUND", what + " not found");
export const invalid = (message: string, field?: string): never => fail(400, "VALIDATION_FAILED", message, field);
/** The row, or 404. */
export const found = <T>(row: T | undefined | null, what: string): T => row ?? notFound(what);

// --- who is calling ------------------------------------------------------------------------------
export type Claims = { sub: string; email: string | null; phone: string | null };
export type Tenant = { orgId: string; userId: string; role: string };
type Account = { orgId: string | null; role: string; disabled: boolean; suspended: boolean };
export type Env = { Variables: { claims: Claims; account: Account | null } };
export type C = Context<Env>;

let jwks: { at: number; keys: ReturnType<typeof createLocalJWKSet> } | null = null;
async function keys(fresh = false) {
  if (!jwks || Date.now() - jwks.at > 600_000 || (fresh && Date.now() - jwks.at > 10_000)) {
    const r = await fetch(supabaseUrl() + "/auth/v1/.well-known/jwks.json");
    if (!r.ok) throw new Error("JWKS " + r.status);
    jwks = { at: Date.now(), keys: createLocalJWKSet(await r.json() as JSONWebKeySet) };
  }
  return jwks.keys;
}
async function verify(token: string): Promise<Claims> {
  const opts = { algorithms: ["ES256"], issuer: supabaseUrl() + "/auth/v1", audience: "authenticated", clockTolerance: 60 };
  const payload = (await jwtVerify(token, await keys(), opts).catch(async (e) => {
    if (e?.code !== "ERR_JWKS_NO_MATCHING_KEY") throw e;
    return await jwtVerify(token, await keys(true), opts); // the project's signing key was rotated
  })).payload;
  if (!payload.sub) throw new Error("no sub");
  return { sub: payload.sub, email: (payload.email as string) || null, phone: (payload.phone as string) || null };
}

const accounts = new Map<string, { until: number; a: Account }>();
/** Role and organization always come from the users row, never from the token, so a change works at once (≤ 60 s elsewhere). */
async function account(userId: string): Promise<Account | null> {
  const hit = accounts.get(userId);
  if (hit && hit.until > Date.now()) return hit.a;
  const [u] = await db`
    select u.org_id, u.role, (not u.active or u.deleted_at is not null) as disabled, coalesce(o.status <> 'ACTIVE', false) as suspended
    from users u left join organizations o on o.id = u.org_id where u.id = ${userId}`;
  if (!u) return null; // not onboarded yet
  const a = u as Account;
  if (a.disabled || a.suspended) accounts.delete(userId);
  else accounts.set(userId, { until: Date.now() + 60_000, a });
  return a;
}
/** Drop remembered accounts after a change to one login (or to a whole organization: no argument). */
export const forget = (userId?: string) => userId ? void accounts.delete(userId) : accounts.clear();

const DENIED = "You do not have access to this action";
/** Any onboarded user of an organization. */
export function member(c: C): Tenant {
  const a = c.get("account");
  if (!a?.orgId) return fail(403, "NOT_ONBOARDED", "Finish setting up your account first");
  return { orgId: a.orgId, userId: c.get("claims").sub, role: a.role };
}
const withRole = (roles: string[], message = DENIED) => (c: C): Tenant => {
  const t = member(c);
  return roles.includes(t.role) ? t : fail(403, "FORBIDDEN", message);
};
export const owner = withRole(["OWNER_ADMIN"], "Only the owner can do this");
export const admin = withRole(["OWNER_ADMIN", "SUB_ADMIN"]);
export const resident = withRole(["RESIDENT"]);
export const caretaker = withRole(["CARETAKER"]);
/** Operator: has no organization. Returns the operator's user id. */
export const superAdmin = (c: C): string => c.get("account")?.role === "SUPER_ADMIN" ? c.get("claims").sub : fail(403, "FORBIDDEN", DENIED);

// --- the app -------------------------------------------------------------------------------------
function originAllowed(origin: string): boolean {
  return env("CORS_ALLOWED_ORIGINS", "http://localhost:*").split(",").map((s) => s.trim())
    .some((p) => p === origin || (p.endsWith(":*") && origin.startsWith(p.slice(0, -1)) && /^\d+$/.test(origin.slice(p.length - 1))));
}
export const errorJson = (c: Context, status: number, code: string, message: string, field: string | null = null) => {
  const traceId = crypto.randomUUID();
  if (status < 500) console.info(`${status} ${code} traceId=${traceId}`);
  return c.json({ code, message, field, traceId }, status as any);
};

/** `open` paths need no login. */
export function createApp(open: RegExp): Hono<Env> {
  const app = new Hono<Env>();
  app.use("*", async (c, next) => {
    const origin = c.req.header("origin");
    const allowed = origin && originAllowed(origin) ? origin : null;
    if (c.req.method === "OPTIONS") c.res = new Response(null, { status: allowed ? 204 : 403 });
    else await next();
    c.header("Vary", "Origin");
    if (!allowed) return;
    c.header("Access-Control-Allow-Origin", allowed);
    c.header("Access-Control-Allow-Methods", "GET,POST,PUT,PATCH,DELETE");
    c.header("Access-Control-Allow-Headers", "Authorization,Content-Type,Idempotency-Key,apikey,x-client-info");
    c.header("Access-Control-Expose-Headers", "Content-Disposition");
    c.header("Access-Control-Max-Age", "7200");
  });
  app.use("*", async (c, next) => {
    if (open.test(c.req.path)) return await next();
    const token = /^Bearer (\S+)$/i.exec(c.req.header("authorization") ?? "")?.[1];
    const claims = token ? await verify(token).catch((e) => {
      if (String(e?.message).startsWith("JWKS")) throw e; // our side is down, not a bad login
      return null;
    }) : null;
    if (!claims) return errorJson(c, 401, "UNAUTHORIZED", "Sign in again");
    const a = await account(claims.sub);
    if (a?.disabled) return errorJson(c, 403, "ACCOUNT_DISABLED", "This login is disabled. Contact support.");
    if (a?.suspended && !c.req.path.endsWith("/v1/me")) {
      return errorJson(c, 403, "ORG_SUSPENDED", "This account is suspended. Contact support to reactivate it.");
    }
    c.set("claims", claims);
    c.set("account", a);
    await next();
  });
  app.notFound((c) => errorJson(c, 404, "NOT_FOUND", "Not found"));
  app.onError((e, c) => {
    if (e instanceof ApiException) return errorJson(c, e.status, e.code, e.message, e.field);
    const traceId = crypto.randomUUID();
    console.error("Unhandled error traceId=" + traceId, e); // never sent to the client
    return c.json({ code: "INTERNAL_ERROR", message: "Something went wrong. Please try again.", field: null, traceId }, 500);
  });
  return app;
}

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
export const isUuid = (s: unknown): s is string => typeof s === "string" && UUID.test(s);
export function id(c: C, name = "id"): string {
  const v = c.req.param(name);
  return isUuid(v) ? v.toLowerCase() : fail(400, "BAD_REQUEST", `Invalid ${name}`);
}
export async function body<T>(c: C, v: (x: unknown, path: string) => T): Promise<T> {
  let x: unknown;
  try {
    x = await c.req.json();
  } catch {
    return fail(400, "BAD_REQUEST", "Failed to read request");
  }
  return v(x, "");
}
export const none = (c: C) => c.body(null, 204);
export const fileResponse = (bytes: Uint8Array, type: string, name: string, how: "inline" | "attachment" = "inline") =>
  new Response(bytes as any, { headers: { "Content-Type": type, "Content-Disposition": `${how}; filename="${name.replaceAll("/", "-")}"` } });
export const pdfResponse = (bytes: Uint8Array, name: string) => fileResponse(bytes, "application/pdf", name + ".pdf");
/** Compares secrets in constant time; an empty one never matches. */
export function same(a: string, b: string | null | undefined): boolean {
  const x = new TextEncoder().encode(a), y = new TextEncoder().encode(b ?? "");
  return x.length > 0 && x.length === y.length && timingSafeEqual(x, y);
}
export const trim = (s: string | null | undefined): string | null => s?.trim() || null;
