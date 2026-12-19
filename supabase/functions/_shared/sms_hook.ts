// Port of auth/SmsHook (P2-RES-02, ADR-031). Supabase Auth makes the sign-in code and its "Send SMS" hook asks us to deliver it. Trusted only
// with a valid Standard Webhooks signature, at most 5 minutes old. The code is never logged or returned.
import { createHmac } from "node:crypto";
import { e164 } from "./account.ts";
import { clock } from "./dates.ts";
import { env, same } from "./http.ts";
import { allow, sendSms } from "./notify.ts";

/** "v1,whsec_<base64>" (as Supabase shows it) → key bytes; null when missing or malformed. */
function secret(): Uint8Array | null {
  try {
    const key = Uint8Array.from(atob(env("SMS_HOOK_SECRET").replace(/^v1,/, "").replace(/^whsec_/, "")), (c) => c.charCodeAt(0));
    return key.length ? key : null;
  } catch {
    return null;
  }
}
/** base64(HMAC-SHA256(key, id.timestamp.body)) among the space-separated "v1,<signature>" values. */
function valid(key: Uint8Array, h: Headers, body: string): boolean {
  const id = h.get("webhook-id"), ts = h.get("webhook-timestamp") ?? "", given = h.get("webhook-signature") ?? "";
  if (!id || !/^\d{1,12}$/.test(ts) || Math.abs(clock.now().getTime() / 1000 - Number(ts)) > 300) return false;
  const want = createHmac("sha256", key).update(`${id}.${ts}.${body}`).digest("base64");
  return given.trim().split(" ").some((s) => s.startsWith("v1,") && same(want, s.slice(3)));
}
const mask = (p: string) => p.slice(0, 5) + "*".repeat(p.length - 7) + p.slice(-2);

async function send(h: Headers, body: string): Promise<[number, string] | null> {
  const key = secret();
  if (!key) {
    console.error("Send-SMS hook called but SMS_HOOK_SECRET is not set");
    return [503, "Sign-in by SMS is not available right now."];
  }
  if (!valid(key, h, body)) return [401, "Invalid signature"];
  const p = JSON.parse(body), phone = e164(p.user?.phone), code = String(p.sms?.otp ?? "");
  if (!phone || !/^\d{4,10}$/.test(code)) return [400, "Enter a valid mobile number with country code."];
  // on top of Supabase's own limits
  if (!await allow("otp:" + phone, Number(env("OTP_MAX_REQUESTS_PER_HOUR", "5")), Number(env("OTP_RESEND_COOLDOWN_SECONDS", "60")))) {
    return [429, "Too many codes requested. Wait a minute and try again."];
  }
  try {
    await sendSms(phone, `Your ${env("SMS_APP_NAME", "FlatDesk")} verification code is ${code}. Do not share it with anyone.`);
    return null;
  } catch (e) {
    console.error(`Send-SMS hook: code not sent to ${mask(phone)}: ${e instanceof Error ? e.message : "error"}`);
    return [502, "We could not send the code. Try again in a few minutes."];
  }
}
/** Supabase expects 200 {} or {"error":{"http_code","message"}}; the message may reach the app. */
export async function smsHook(h: Headers, body: string): Promise<Response> {
  const e = await send(h, body);
  return Response.json(e ? { error: { http_code: e[0], message: e[1] } } : {}, { status: e?.[0] ?? 200 });
}
