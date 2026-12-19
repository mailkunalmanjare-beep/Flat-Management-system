// Port of notification/: SMS (SMS Gateway for Android, ADR-031) and WhatsApp with a message log and a monthly quota
// (P1-NOT-02, 05, 06). A send = a QUEUED message_logs row + a `notify` queue message; the worker calls deliver().
import { e164 } from "./account.ts";
import { clock, istInstant, monthOf, today } from "./dates.ts";
import { db, refused, type Sql, tx } from "./db.ts";
import { env, fail } from "./http.ts";
import { inr } from "./money.ts";

export type Message = { channel: string; recipient: string; template: string; body: string; relatedType: string; relatedId: string };
/** "Rs 1,25,000.00": SMS text without the ₹ sign. */
export const smsRs = (p: number) => inr(p).replace("₹", "Rs ");

/** Messages left this month on the plan. SMS and WhatsApp count; a message refused before the first try does not. */
async function quotaLeft(sql: Sql, orgId: string): Promise<number> {
  const since = istInstant(monthOf(today()) + "-01");
  const [r] = await sql`select p.monthly_messages, (select count(*) from message_logs where org_id = ${orgId} and channel in ('SMS','WHATSAPP')
      and created_at >= ${since} and not (status = 'FAILED' and attempts = 0)) as used
    from organizations o join plans p on p.code = o.plan_code where o.id = ${orgId}`;
  return Math.max(0, r.monthlyMessages - r.used);
}
async function enqueue(sql: Sql, orgId: string, messages: Message[]) {
  for (let i = 0; i < messages.length; i += 1000) {
    const rows = await sql`insert into message_logs ${sql(messages.slice(i, i + 1000).map((m) => ({ orgId, ...m })))} returning id`;
    await sql`select pgmq.send('notify', jsonb_build_object('type', 'SEND_MESSAGE', 'id', l.id)) from message_logs l where l.id in ${sql(rows.map((r) => r.id))}`;
  }
}
/** A batch an admin asked for (notice, payment link), in the caller's transaction: over the quota nothing is sent or saved. */
export async function sendAll(sql: Sql, orgId: string, messages: Message[]) {
  if (!messages.length) return;
  const left = await quotaLeft(sql, orgId);
  if (messages.length > left) {
    fail(403, "MESSAGE_QUOTA_EXCEEDED",
      `This needs ${messages.length} messages but only ${left} are left this month on your plan. Upgrade your plan or buy a message pack.`);
  }
  await enqueue(sql, orgId, messages);
}
/** An automatic message (reminder, receipt, invite), after the caller's commit. Over quota is logged, a repeated reminder is skipped. */
export const sendAuto = (orgId: string, m: Message): Promise<boolean> =>
  tx(null, async (sql) => {
    if (await quotaLeft(sql, orgId) > 0) {
      await enqueue(sql, orgId, [m]);
      return true;
    }
    await sql`insert into message_logs ${sql({ orgId, ...m, status: "FAILED", error: "Monthly message quota used up" })}`;
    return false;
  }).catch((e) => refused(e, "message_logs_reminder_uq") ? false : Promise.reject(e));

/** Why a send failed. `retry`: trying again may help. The text is safe to log: no secrets, no SMS text. */
export class SendFailed extends Error {
  constructor(message: string, public retry: boolean) {
    super(message);
  }
}
/** Worker: one attempt. Returns an error when it must be tried again (5 attempts in all). */
export async function deliver(logId: string): Promise<string | null> {
  const [l] = await db`select channel, recipient, body, attempts from message_logs where id = ${logId} and status = 'QUEUED'`;
  if (!l) return null;
  const attempts = l.attempts + 1;
  let providerMsgId: string | null;
  try {
    providerMsgId = l.channel === "SMS" ? await sendSms(l.recipient, l.body) : await sendWhatsApp(l.channel, l.recipient, l.body);
  } catch (e) {
    const error = e instanceof Error ? e.message : String(e), again = attempts < 5 && !(e instanceof SendFailed && !e.retry);
    await db`update message_logs set status = ${again ? "QUEUED" : "FAILED"}, error = ${error}, attempts = ${attempts} where id = ${logId}`;
    if (!again) console.warn(`Message ${logId} failed: ${error}`);
    return again ? error : null;
  }
  await db`update message_logs set status = 'SENT', error = null, attempts = ${attempts}, provider_msg_id = ${providerMsgId} where id = ${logId}`;
  return null;
}

/** POST with a time limit; network problems become a SendFailed without the address. */
async function post(who: string, url: string, headers: Record<string, string>, body: unknown, timeoutMs: number): Promise<Response> {
  try {
    const h = { ...headers, "Content-Type": "application/json" };
    return await fetch(url, { method: "POST", headers: h, body: JSON.stringify(body), signal: AbortSignal.timeout(timeoutMs) });
  } catch (e) {
    const name = e instanceof Error ? e.name : "Error";
    throw new SendFailed(name === "TimeoutError" ? who + " timed out" : `${who} unreachable (${name})`, true);
  }
}
/** Accepted by the gateway (not yet delivered): its message id. Credentials go only over HTTPS. */
export async function sendSms(phone: string, text: string): Promise<string | null> {
  const url = env("SMS_GATEWAY_URL"), user = env("SMS_GATEWAY_USERNAME"), password = env("SMS_GATEWAY_PASSWORD");
  const missing = !url ? "SMS_GATEWAY_URL" : !user ? "SMS_GATEWAY_USERNAME" : !password ? "SMS_GATEWAY_PASSWORD"
    : url.startsWith("https://") ? null : "an https:// SMS_GATEWAY_URL";
  if (missing) throw new SendFailed(`SMS gateway is not configured: ${missing} is missing`, false);
  const to = e164(phone);
  if (!to) throw new SendFailed("Phone number is not in E.164 format", false);
  const auth = "Basic " + btoa(String.fromCharCode(...new TextEncoder().encode(user + ":" + password)));
  const timeout = Number(env("SMS_GATEWAY_TIMEOUT_MS", "10000"));
  const r = await post("SMS gateway", url, { Authorization: auth }, { phoneNumbers: [to], textMessage: { text } }, timeout);
  if (r.status === 401 || r.status === 403) throw new SendFailed(`SMS gateway rejected the credentials (HTTP ${r.status})`, false);
  if (!r.ok) throw new SendFailed("SMS gateway answered HTTP " + r.status, r.status >= 500 || r.status === 429); // body not logged: it may echo the text
  const a = await r.json().catch(() => null); // accepted, but maybe no JSON body
  return a?.id ?? null;
}
/** ponytail: one Meta-approved utility template with {{1}} = the text; add one per message type when Meta asks. */
async function sendWhatsApp(channel: string, to: string, body: string): Promise<string | null> {
  const token = env("WA_TOKEN"), phoneId = env("WA_PHONE_ID");
  if (channel !== "WHATSAPP" || !token || !phoneId) throw new SendFailed(channel + " provider is not set up", false);
  const r = await post("WhatsApp", `https://graph.facebook.com/v21.0/${phoneId}/messages`, { Authorization: "Bearer " + token }, {
    messaging_product: "whatsapp",
    to: to.replace("+", ""),
    type: "template",
    template: {
      name: env("WA_TEMPLATE", "flatapp_message"),
      language: { code: "en" },
      components: [{ type: "body", parameters: [{ type: "text", text: body }] }],
    },
  }, 20_000);
  if (!r.ok) throw new Error(`WhatsApp ${r.status}: ${await r.text()}`);
  return (await r.json()).messages?.[0]?.id ?? null;
}

/** In-app notification (P2-RNT-03). */
export type NoteType = "BILL" | "PAYMENT" | "REMINDER" | "NOTICE" | "COMPLAINT" | "LEASE" | "DOCUMENT" | "AGREEMENT";
export async function notifyUser(sql: Sql, orgId: string, userId: string, type: NoteType, title: string, body: string | null) {
  await sql`insert into notifications ${sql({ orgId, userId, type, title, body })}`;
}

/** True when `key` had fewer than `max` hits in the last hour and none in the last `cooldown` seconds; counts this one. */
export const allow = (key: string, max: number, cooldown = 0): Promise<boolean> =>
  tx(null, async (sql) => {
    await sql`select pg_advisory_xact_lock(hashtextextended(${key}, 0))`;
    const now = clock.now();
    const [r] = await sql`select count(*) as n, max(at) as last from rate_hits where key = ${key} and at > ${new Date(now.getTime() - 3600_000)}`;
    if (r.n >= max || (r.last && r.last.getTime() + cooldown * 1000 > now.getTime())) return false;
    await sql`delete from rate_hits where at < ${new Date(now.getTime() - 86_400_000)}`;
    await sql`insert into rate_hits ${sql({ key, at: now })}`;
    return true;
  });
