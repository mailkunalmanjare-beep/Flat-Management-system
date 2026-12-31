// Port of file/: Supabase Storage signed URLs (ADR-024). One private bucket; the key "{kind}/{org}/{uuid}.{ext}" proves who may read it.
import type { Hono } from "npm:hono@4.13.27";
import { admin, ApiException, body, type Env, env, fail, invalid, member, notFound, supabaseUrl } from "./http.ts";
import { int, need, obj, text } from "./valid.ts";

export const KINDS = ["documents", "complaints", "expenses", "profiles", "logos", "proofs", "qr", "police", "agreements", "meters", "properties", "notices", "rooms"];
/** Voice notes (P1-VOICE-01): what phones and browsers record; only complaints and notices take them. */
export const AUDIO: Record<string, string> = { "audio/webm": "webm", "audio/mp4": "m4a", "audio/ogg": "ogg", "audio/mpeg": "mp3" };
const TYPES: Record<string, string> = { "application/pdf": "pdf", "image/jpeg": "jpg", "image/png": "png", ...AUDIO };
const VOICE_KINDS = ["complaints", "notices"];
const MB = 1024 * 1024, BUCKET = "files";

/** The project's secret key: built into Edge Functions, never in the repo or an app. */
export function secretKey(): string {
  const named = env("SUPABASE_SECRET_KEYS");
  return (named && (JSON.parse(named) as Record<string, string>).default) || env("SUPABASE_SERVICE_ROLE_KEY");
}
export const secretHeaders = () => ({ apikey: secretKey(), Authorization: "Bearer " + secretKey() });

async function storage(path: string, init: RequestInit): Promise<Response> {
  if (!secretKey()) fail(503, "FILES_NOT_CONFIGURED", "File storage is not set up yet. Ask the operator to add the Supabase secret key.");
  try {
    const r = await fetch(supabaseUrl() + "/storage/v1" + path, {
      ...init,
      headers: { ...secretHeaders(), ...init.headers },
      signal: AbortSignal.timeout(20_000),
    });
    if (r.status === 404 || (init.method === "GET" && !r.ok)) return notFound("File");
    if (!r.ok) throw new Error("Storage " + r.status + ": " + await r.text());
    return r;
  } catch (e) {
    if (e instanceof ApiException) throw e;
    console.error("storage", e);
    return fail(502, "STORAGE_ERROR", "File storage did not respond. Try again.");
  }
}
const post = async (path: string, b: unknown) =>
  await (await storage(path, { method: "POST", body: JSON.stringify(b), headers: { "Content-Type": "application/json" } })).json();

export function belongsTo(orgId: string, key: string | null | undefined): key is string {
  if (!key || key.includes("..")) return false;
  const p = key.split("/");
  return p.length === 3 && KINDS.includes(p[0]) && p[1] === orgId && /^[\w.-]+$/.test(p[2]);
}
/** True for a key of this kind issued to this organization. */
export const isKey = (orgId: string, kind: string, key: string | null | undefined): key is string =>
  belongsTo(orgId, key) && key.startsWith(kind + "/");

/** Signed upload link (2 h, one use). PDF ≤ 10 MB, image ≤ 5 MB; the bucket enforces 10 MB and the types on the real upload. */
export async function uploadUrl(orgId: string, kind: string, contentType: string, size: number) {
  if (!KINDS.includes(kind)) invalid("Unknown file kind", "kind");
  const ext = TYPES[contentType] ?? fail(400, "FILE_TYPE_NOT_ALLOWED", "Upload a PDF, JPG or PNG file", "contentType");
  if (contentType in AUDIO && !VOICE_KINDS.includes(kind)) fail(400, "FILE_TYPE_NOT_ALLOWED", "Upload a PDF, JPG or PNG file", "contentType");
  if (size > (ext === "pdf" ? 10 : 5) * MB) {
    fail(400, "FILE_TOO_LARGE", "The file is too large. PDFs can be up to 10 MB, images up to 5 MB.", "size");
  }
  const key = `${kind}/${orgId}/${crypto.randomUUID()}.${ext}`;
  const { url } = await post(`/object/upload/sign/${BUCKET}/${key}`, {});
  return { key, url: supabaseUrl() + "/storage/v1" + url, headers: { "Content-Type": contentType } };
}
/** 15-minute signed link; a key outside the organization is a 404. */
export async function downloadUrl(orgId: string, key: string | null): Promise<string> {
  if (!belongsTo(orgId, key)) return notFound("File");
  return supabaseUrl() + "/storage/v1" + (await post(`/object/sign/${BUCKET}/${key}`, { expiresIn: 900 })).signedURL;
}
export async function readFile(orgId: string, key: string | null): Promise<Uint8Array> {
  if (!belongsTo(orgId, key)) return notFound("File");
  return new Uint8Array(await (await storage(`/object/authenticated/${BUCKET}/${key}`, { method: "GET" })).arrayBuffer());
}

const UPLOAD = obj({ kind: text(), contentType: text(), size: need(int(1)) });
export function fileRoutes(app: Hono<Env>) {
  app.post("/files/upload-url", async (c) => {
    const t = member(c), r = await body(c, UPLOAD);
    return c.json(await uploadUrl(t.orgId, r.kind, r.contentType, r.size));
  });
  app.get("/files/download-url", async (c) => c.json({ url: await downloadUrl(admin(c).orgId, c.req.query("key") ?? null) }));
}
