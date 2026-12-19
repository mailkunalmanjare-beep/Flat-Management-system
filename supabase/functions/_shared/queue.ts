// Port of queue/ (ADR-013): Supabase Queues (pgmq). Cron calls the worker every few seconds while something waits. Success deletes the message,
// a failure tries again after 60 s, and after 5 reads it moves to <queue>_dlq, where the operator sees it and can send it again (P1-OPS-04).
import { generateFor, orgsToBill } from "./billing.ts";
import { db, tx } from "./db.ts";
import { fail, notFound } from "./http.ts";
import { orgsToRemind, remindFor } from "./notice.ts";
import { deliver } from "./notify.ts";
import { reconcile } from "./razorpay.ts";

const QUEUES = ["jobs", "notify"], MAX_READS = 5;
/** Hidden for longer than a function may live (150 s), so a slow job never runs twice at the same time. */
const HIDE_SECONDS = 160, RETRY_SECONDS = 60;

/** A function call has little CPU time, so one nightly message becomes one message per organization. */
async function eachOrg(type: string, orgs: string[]) {
  if (orgs.length) await db`select pgmq.send('jobs', jsonb_build_object('type', ${type}::text, 'orgId', o)) from unnest(${orgs}::uuid[]) o`;
}
const HANDLERS: Record<string, (m: any) => Promise<unknown>> = {
  GENERATE_INVOICES: async (m) => m.orgId ? await generateFor(m.orgId) : await eachOrg(m.type, await orgsToBill()),
  SEND_REMINDERS: async (m) => m.orgId ? await remindFor(m.orgId) : await eachOrg(m.type, await orgsToRemind()),
  RECONCILE_RAZORPAY: () => reconcile(),
  SEND_MESSAGE: async (m) => {
    const error = await deliver(m.id);
    if (error) throw new Error(error);
  },
};
async function handle(queue: string, m: { msgId: number; readCt: number; message: any }) {
  const type = String(m.message?.type ?? "");
  try {
    // read too often without an answer: the function was stopped in the middle each time
    if (m.readCt > MAX_READS) throw new Error("Stopped before it finished");
    const run = Object.hasOwn(HANDLERS, type) ? HANDLERS[type] : null;
    if (!run) throw new Error(`No handler for type '${type}'`);
    await run(m.message);
    await db`select pgmq.delete(${queue}::text, ${m.msgId}::bigint)`;
  } catch (e) {
    const error = e instanceof Error ? e.message : String(e);
    console.error(`Job ${type} #${m.msgId} failed (read ${m.readCt}/${MAX_READS}): ${error}`);
    if (m.readCt < MAX_READS) return void await db`select pgmq.set_vt(${queue}::text, ${m.msgId}::bigint, ${RETRY_SECONDS}::int)`;
    await tx(null, async (sql) => {
      await sql`select pgmq.send(${queue + "_dlq"}::text, ${sql.json({ error, type, original: m.message })})`;
      await sql`select pgmq.archive(${queue}::text, ${m.msgId}::bigint)`;
    });
  }
}
/** One worker call: up to 5 jobs one after another, then 20 messages, 4 at a time. The next call takes the rest. */
export async function work() {
  for (const [queue, take, together] of [["jobs", 5, 1], ["notify", 20, 4]] as const) {
    const msgs = await db`select msg_id, read_ct, message from pgmq.read(${queue}::text, ${HIDE_SECONDS}::int, ${take}::int)`;
    for (let i = 0; i < msgs.length; i += together) await Promise.all(msgs.slice(i, i + together).map((m) => handle(queue, m as any)));
  }
}

export async function deadJobs() {
  const all = [];
  for (const queue of QUEUES) {
    const rows = await db`select msg_id as id, enqueued_at, message from ${db("pgmq.q_" + queue + "_dlq")} order by msg_id desc limit 200`;
    all.push(...rows.map((r) => ({ queue, ...r })));
  }
  return all;
}
/** Puts a failed job back on its queue. */
export async function retryJob(queue: string, jobId: string) {
  if (!QUEUES.includes(queue)) notFound("Queue");
  if (!/^\d{1,15}$/.test(jobId)) fail(400, "BAD_REQUEST", "Invalid id");
  await tx(null, async (sql) => {
    const [j] = await sql`select message from ${sql("pgmq.q_" + queue + "_dlq")} where msg_id = ${jobId}::bigint for update`;
    if (!j) notFound("Job");
    if (!j.message?.original) fail(409, "NOT_RETRYABLE", "This job cannot be retried");
    await sql`select pgmq.send(${queue}::text, ${sql.json(j.message.original)})`;
    await sql`select pgmq.delete(${queue + "_dlq"}::text, ${jobId}::bigint)`;
  });
}
