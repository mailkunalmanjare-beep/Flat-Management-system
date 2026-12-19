// Port of resident/ResidentLogin (ADR-033, ADR-041): calls to Supabase Auth that only the server may make. A resident's login has an internal
// email and a password = HMAC(RESIDENT_LOGIN_SECRET, user id): never stored, never sent to the app. The app gets the session.
import { createHmac } from "node:crypto";
import { secretHeaders, secretKey } from "./files.ts";
import { env, fail, supabaseUrl } from "./http.ts";

const DOMAIN = "@residents.flatdesk.app";
const newEmail = () => "r-" + crypto.randomUUID() + DOMAIN;
export const password = (userId: string) => createHmac("sha256", env("RESIDENT_LOGIN_SECRET")).update(userId).digest("hex");

async function auth(method: string, path: string, data?: unknown): Promise<any> {
  try {
    const r = await fetch(supabaseUrl() + "/auth/v1" + path, {
      method,
      headers: { ...secretHeaders(), "Content-Type": "application/json" },
      body: data ? JSON.stringify(data) : undefined,
      signal: AbortSignal.timeout(15_000),
    });
    if (!r.ok) throw new Error(`Auth ${method} ${path.replace(/[0-9a-f-]{36}/, "{id}").split("?")[0]} -> ${r.status}: ${await r.text()}`);
    return await r.json();
  } catch (e) {
    console.error("Supabase Auth: " + (e instanceof Error ? e.message : e));
    return fail(502, "AUTH_ERROR", "Sign-in did not respond. Try again.");
  }
}
export function requireLoginSetup() {
  if (!secretKey() || !env("RESIDENT_LOGIN_SECRET")) {
    fail(503, "LOGIN_NOT_CONFIGURED", "Resident sign-in is not set up yet. Ask your owner to contact support.");
  }
}
/** A new login for a resident; signIn sets its real password. */
export const createLogin = async (): Promise<string> =>
  (await auth("POST", "/admin/users", { email: newEmail(), password: crypto.randomUUID(), email_confirm: true })).id;
/** Sets the password again (so a changed secret never locks anyone out), then signs in. An older Google or email login gets an internal email. */
export async function signIn(userId: string) {
  let email: string = (await auth("GET", "/admin/users/" + userId)).email ?? "";
  const change: Record<string, unknown> = { password: password(userId) };
  if (!email.endsWith(DOMAIN)) Object.assign(change, { email: email = newEmail(), email_confirm: true });
  await auth("PUT", "/admin/users/" + userId, change);
  const s = await auth("POST", "/token?grant_type=password", { email, password: password(userId) });
  return { accessToken: s.access_token as string, refreshToken: s.refresh_token as string };
}
/** ADR-041: a blocked login cannot refresh its session. Any role. */
export const setBanned = (userId: string, banned: boolean) => auth("PUT", "/admin/users/" + userId, { ban_duration: banned ? "876000h" : "none" });
/** P1-OPS-09: Supabase emails an invite that opens `redirectTo` signed in; a login that already exists gets a sign-in link. */
export async function emailOwnerInvite(email: string, name: string, redirectTo: string) {
  const q = "?redirect_to=" + encodeURIComponent(redirectTo);
  await auth("POST", "/invite" + q, { email, data: { full_name: name } }).catch(() => auth("POST", "/otp" + q, { email, create_user: false }));
}
