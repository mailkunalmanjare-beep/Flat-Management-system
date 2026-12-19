// Ported from OpsControllerTests and SmsHookTests; plus the rules of OpsService and QueueService.
import { createHmac } from "node:crypto";
import { assert, bill, call, client, db, fails, home, json, login, logs, net, ok, operator, owner, phone, resident, row, setToday, test } from "./kit.ts";
import { SUPA, vars } from "./env.ts";
const { app: hooks } = await import("../hooks/app.ts");
const { app: worker } = await import("../worker/app.ts");

setToday("2026-12-10");
const authCalls: string[] = [];
let mailFails = false;
net.push(async (u, r) => {
  if (!u.startsWith(SUPA + "/auth/v1/") || u.includes(".well-known")) return;
  authCalls.push(`${r.method} ${u.slice(SUPA.length + 8)} ${await r.text()}`);
  return mailFails && !u.includes("/admin/") ? json({}, 500) : json({});
});
const REASON = { reason: " Asked by the owner " };

test("every operator route refuses owners and residents; changes need a reason", async () => {
  const o = await owner(), r = await resident(o, await home(o)), op = await operator(), id = crypto.randomUUID();
  const gets = ["dashboard", "organizations", "organizations/" + id, `organizations/${id}/activity`, "users?q=98765", "announcements", "owner-invites", "jobs", "plans"];
  for (const c of [o, r]) {
    for (const g of gets) fails(await c.get("/ops/" + g), 403, "FORBIDDEN");
    for (const a of ["disable", "enable", "remove"]) fails(await c.post(`/ops/users/${id}/${a}`, REASON), 403, "FORBIDDEN");
    fails(await c.put(`/ops/organizations/${id}/status`, { status: "SUSPENDED", reason: "x" }), 403, "FORBIDDEN");
    fails(await c.post("/ops/owner-invites", { name: "A", phone: phone(), planCode: "PRO" }), 403, "FORBIDDEN");
    fails(await c.post("/ops/jobs/jobs/1/retry"), 403, "FORBIDDEN");
  }
  fails(await op.post(`/ops/users/${o.id}/remove`, { reason: " " }), 400, "VALIDATION_FAILED", "reason");
  fails(await op.put(`/ops/organizations/${o.org}/status`, { status: "SUSPENDED" }), 400, "VALIDATION_FAILED", "reason");
});
test("dashboard, organizations and activity: counts and owners only, never tenants' details", async () => {
  const op = await operator(), zero = ok(await op.get("/ops/dashboard"));
  const o = await owner("Quiet Villas"), h = await home(o), b = await bill(h.flat);
  await resident(o, h);
  const p = ok(await o.post("/payments", { invoiceId: b.id, amount: 5000, mode: "CASH" }), 201);
  ok(await o.post("/payments", { invoiceId: b.id, amount: 100, mode: "CASH" }), 201);
  ok(await o.post(`/payments/${p.id}/reverse`, { reason: "wrong" }), 201);
  await db`update organizations set plan_valid_till = '2026-12-17' where id = ${o.org}`;
  const d = ok(await op.get("/ops/dashboard"));
  assert.deepEqual([d.organizations - zero.organizations, d.flats - zero.flats, d.tenants - zero.tenants, d.residentLogins - zero.residentLogins, d.collectedThisMonth - zero.collectedThisMonth],
    [1, 1, 1, 1, 100]);
  assert.deepEqual([d.byPlan.PRO - (zero.byPlan.PRO ?? 0), d.newOrganizations.length, d.newOrganizations.at(-1).month, d.failedJobs >= 0], [1, 12, "2026-12", true]);
  assert.ok(d.expiringSoon.some((x: any) => x.id === o.org && x.planValidTill === "2026-12-17"));
  const find = async (q: string) => ok(await op.get("/ops/organizations?" + q)).map((x: any) => x.name);
  assert.deepEqual(await find("q=quiet%20v"), ["Quiet Villas"]);
  assert.deepEqual(await find("q=quiet&plan=FREE"), []);
  assert.deepEqual(await find("q=quiet&status=ACTIVE&plan=PRO"), ["Quiet Villas"]);
  const x = ok(await op.get("/ops/organizations/" + o.org));
  assert.deepEqual([x.flats, x.properties, x.tenants, x.residentLogins, x.admins.length, x.admins[0].role, x.messagesThisMonth], [1, 1, 1, 1, 1, "OWNER_ADMIN", 2]);
  fails(await op.get("/ops/organizations/" + crypto.randomUUID()), 404, "NOT_FOUND");
  const a = ok(await op.get(`/ops/organizations/${o.org}/activity`));
  assert.deepEqual(Object.keys(a[0]).sort(), ["action", "at", "entity", "op", "who"]);
  assert.ok(!JSON.stringify([x, a, d]).includes("Ravi"));
});
test("suspend and reactivate an organization, with the reason in the audit log", async () => {
  const op = await operator(), o = await owner();
  ok(await op.put(`/ops/organizations/${o.org}/status`, { status: "SUSPENDED", reason: " Unpaid " }), 204);
  assert.equal((await o.post("/properties", { name: "X" })).status, 403);
  assert.deepEqual([ok(await op.get("/ops/organizations/" + o.org)).statusReason], ["Unpaid"]);
  ok(await op.put(`/ops/organizations/${o.org}/status`, { status: "ACTIVE", reason: "Paid" }), 204);
  ok(await o.post("/properties", { name: "X" }), 201);
  assert.deepEqual((await db`select after from audit_logs where org_id = ${o.org} and entity = 'organizations' and after->>'op' in ('SUSPEND','REACTIVATE') order by at`).map((r) => r.after),
    [{ op: "SUSPEND", reason: "Unpaid" }, { op: "REACTIVATE", reason: "Paid" }]);
  fails(await op.put(`/ops/organizations/${crypto.randomUUID()}/status`, { status: "ACTIVE", reason: "x" }), 404, "NOT_FOUND");
});
test("find a login by phone or name; disable, enable, remove", async () => {
  const op = await operator(), o = await owner(), r = await resident(o, await home(o)), ph = phone();
  await db`update users set phone = ${ph} where id = ${r.id}`;
  fails(await op.get("/ops/users?q=ab"), 400, "VALIDATION_FAILED", "q");
  const found = ok(await op.get("/ops/users?q=" + ph.slice(-8)));
  assert.deepEqual(found.map((u: any) => [u.id, u.role, u.name, u.email, u.phone, u.active, u.removed]), [[r.id, "RESIDENT", null, null, ph, true, false]]);
  assert.ok(ok(await op.get("/ops/users?q=Ravi")).every((u: any) => u.role !== "RESIDENT"));
  assert.ok(ok(await op.get("/ops/users?q=" + o.login.email)).some((u: any) => u.id === o.id));

  ok(await op.post(`/ops/users/${o.id}/disable`, REASON), 204);
  fails(await o.post("/properties", { name: "X" }), 403, "ACCOUNT_DISABLED");
  assert.ok(authCalls.includes(`PUT /admin/users/${o.id} {"ban_duration":"876000h"}`));
  assert.equal((await row(db`select status_reason from users where id = ${o.id}`)).statusReason, "Asked by the owner");
  ok(await op.post(`/ops/users/${o.id}/enable`, REASON), 204);
  ok(await o.post("/properties", { name: "X" }), 201);
  assert.ok(authCalls.includes(`PUT /admin/users/${o.id} {"ban_duration":"none"}`));

  fails(await op.post(`/ops/users/${o.id}/remove`, REASON), 409, "NOT_A_RESIDENT");
  fails(await op.post(`/ops/users/${op.id}/disable`, REASON), 409, "OWN_ACCOUNT");
  fails(await op.post(`/ops/users/${(await operator()).id}/disable`, REASON), 409, "OPERATOR_ACCOUNT");
  ok(await op.post(`/ops/users/${r.id}/remove`, REASON), 204);
  fails(await r.get("/resident/owner"), 403, "ACCOUNT_DISABLED");
  fails(await op.post(`/ops/users/${r.id}/disable`, REASON), 404, "NOT_FOUND");
});
test("announcements: write, change, delete; an owner closes one", async () => {
  const op = await operator(), o = await owner(), A = { message: " Maintenance on Sunday ", planCode: "", startsAt: null, endsAt: "2099-01-01T00:00:00Z" };
  fails(await op.post("/ops/announcements", { ...A, endsAt: "2020-01-01T00:00:00Z" }), 400, "VALIDATION_FAILED", "endsAt");
  fails(await op.post("/ops/announcements", { ...A, endsAt: "soon" }), 400, "VALIDATION_FAILED", "endsAt");
  const id = ok(await op.post("/ops/announcements", A), 201).id;
  ok(await op.put("/ops/announcements/" + id, { ...A, planCode: "PRO", startsAt: "2026-12-11T10:00:00+05:30" }), 204);
  const x = ok(await op.get("/ops/announcements")).find((a: any) => a.id === id);
  assert.deepEqual([x.message, x.planCode, x.startsAt], ["Maintenance on Sunday", "PRO", "2026-12-11T04:30:00.000Z"]);
  for (let i = 0; i < 2; i++) ok(await o.post(`/announcements/${id}/dismiss`), 204);
  fails(await op.put("/ops/announcements/" + crypto.randomUUID(), A), 404, "NOT_FOUND");
  ok(await op.del("/ops/announcements/" + id), 204);
});
test("owner invites: email sent or not, resent, revoked, used", async () => {
  const op = await operator(), mail = `new${Date.now()}@test.local`, I = { name: " Nina ", email: mail.toUpperCase(), planCode: "PRO", validTill: "2027-12-31" };
  fails(await op.post("/ops/owner-invites", { name: "N", planCode: "PRO" }), 400, "CONTACT_REQUIRED", "email");
  fails(await op.post("/ops/owner-invites", { ...I, planCode: "GOLD" }), 400, "VALIDATION_FAILED", "planCode");
  const s = ok(await op.post("/ops/owner-invites", I), 201);
  assert.deepEqual([s.emailSent, s.emailError], [true, null]);
  assert.ok(authCalls.at(-1)!.startsWith("POST /invite?redirect_to=https%3A%2F%2Fflatapp-admin-three.vercel.app%2F"));
  fails(await op.post("/ops/owner-invites", I), 409, "INVITE_EXISTS", "email");
  mailFails = true;
  const again = ok(await op.post(`/ops/owner-invites/${s.id}/resend`));
  mailFails = false;
  assert.equal(again.emailSent, false);
  const ph = phone(), m = ok(await op.post("/ops/owner-invites", { name: "Om", phone: ph, planCode: "FREE", validTill: "2027-01-01" }), 201);
  assert.match(m.emailError, /No email address/);
  ok(await op.post(`/ops/owner-invites/${m.id}/revoke`, REASON), 204);
  fails(await op.post(`/ops/owner-invites/${m.id}/resend`), 404, "NOT_FOUND");
  const c = await client(await login({ email: mail }));
  ok(await c.post("/onboarding", { name: "Nina", phone: phone(), organizationName: "Nina Homes" }), 201);
  const list = ok(await op.get("/ops/owner-invites")), by = (id: string) => list.find((x: any) => x.id === id);
  assert.deepEqual([by(s.id).status, by(s.id).orgName, by(s.id).validTill, by(m.id).status, by(m.id).validTill], ["ACCEPTED", "Nina Homes", "2027-12-31", "REVOKED", null]);
  fails(await op.post("/ops/owner-invites", I), 409, "ALREADY_HAS_ACCOUNT", "email");
});

// --- worker: Supabase Queues ---
const work = (key: string | null = "wk") => worker.request("http://x/worker", { method: "POST", headers: key ? { "x-worker-key": key } : {} });
const waiting = async (q: string) => (await row(db`select count(*) as n from ${db("pgmq.q_" + q)}`)).n;
const due = (q: string) => db`update ${db("pgmq.q_" + q)} set vt = now() - interval '1 second'`;
const send = (q: string, m: Record<string, string>) => db`select pgmq.send(${q}, ${db.json(m)})`;
async function drain() {
  for (let i = 0; i < 60; i++) {
    if (!await waiting("jobs") && !await waiting("notify")) return;
    await due("jobs");
    await due("notify");
    assert.equal((await work()).status, 200);
  }
  throw new Error("queue never empty");
}
test("worker: only with its key", async () => {
  assert.equal((await work()).status, 401); // no key set on the server
  vars.WORKER_KEY = "wk";
  assert.equal((await work("no")).status, 401);
  assert.equal((await work(null)).status, 401);
  assert.equal((await work()).status, 200);
});
test("worker: nightly billing and reminders, one message per organization; messages are sent", async () => {
  vars.WORKER_KEY = "wk";
  Object.assign(vars, { SMS_GATEWAY_URL: "https://sms.test/send", SMS_GATEWAY_USERNAME: "u", SMS_GATEWAY_PASSWORD: "p" });
  net.push((u) => u === "https://sms.test/send" ? json({ id: "m1" }) : undefined);
  const a = await owner(), b = await owner(), ha = await home(a), hb = await home(b);
  setToday("2027-01-01");
  await send("jobs", { type: "GENERATE_INVOICES" });
  await drain();
  for (const h of [ha, hb]) assert.equal((await db`select 1 from invoices where flat_id = ${h.flat} and period = '2027-01'`).length, 1);
  await send("jobs", { type: "GENERATE_INVOICES" }); // a repeated run bills nobody twice
  await drain();
  assert.equal((await db`select 1 from invoices where flat_id = ${ha.flat}`).length, 2);
  setToday("2027-01-05");
  await send("jobs", { type: "SEND_REMINDERS" });
  await send("jobs", { type: "RECONCILE_RAZORPAY" });
  await drain();
  const l = (await logs(a.org)).filter((x) => x.template.includes("REMINDER"));
  assert.ok(l.length > 0 && l.every((x) => x.status === "SENT"), JSON.stringify(l));
  setToday("2026-12-10");
});
test("worker: a failing job waits, then lands in the failed list after 5 tries; the operator sends it again", async () => {
  vars.WORKER_KEY = "wk";
  const op = await operator();
  await drain();
  await send("jobs", { type: "NOPE" });
  for (let i = 0; i < 5; i++) {
    assert.equal(await waiting("jobs"), 1);
    const before = await row(db`select vt > now() as hidden, read_ct from pgmq.q_jobs`);
    if (i) assert.deepEqual([before.hidden, before.readCt], [true, i]);
    await due("jobs");
    await work();
  }
  assert.equal(await waiting("jobs"), 0);
  const [j] = ok(await op.get("/ops/jobs"));
  assert.deepEqual([j.queue, j.message.error, j.message.original], ["jobs", "No handler for type 'NOPE'", { type: "NOPE" }]);
  fails(await op.post(`/ops/jobs/other/${j.id}/retry`), 404, "NOT_FOUND");
  fails(await op.post("/ops/jobs/jobs/999999/retry"), 404, "NOT_FOUND");
  ok(await op.post(`/ops/jobs/jobs/${j.id}/retry`), 204);
  assert.deepEqual([await waiting("jobs"), ok(await op.get("/ops/jobs")).length], [1, 0]);
  await db`delete from pgmq.q_jobs`;
  // a job that kills the function every time (CPU limit) must not run for ever
  await send("jobs", { type: "NOPE" });
  await db`update pgmq.q_jobs set read_ct = 5`;
  await work();
  assert.deepEqual([await waiting("jobs"), ok(await op.get("/ops/jobs")).length], [0, 1]);
});

// --- hooks: called by Razorpay and Supabase Auth ---
const post = async (path: string, body: string, headers: Record<string, string> = {}) => {
  const r = await hooks.request("http://x/hooks/" + path, { method: "POST", body, headers });
  return { status: r.status, body: await r.text().then((t) => t ? JSON.parse(t) : null) };
};
test("hook: Razorpay's webhook needs the signature of the raw body", async () => {
  const r = await post("razorpay/" + crypto.randomUUID(), "{}", { "x-razorpay-signature": "00" });
  assert.deepEqual([r.status, r.body.code], [401, "BAD_SIGNATURE"]);
  const o = await owner();
  net.push((u) => u.startsWith("https://api.razorpay.com/v1/orders") ? json({}) : undefined);
  ok(await o.put("/settings/razorpay", { keyId: "rzp_test_a", keySecret: "ks", webhookSecret: "ws" }));
  const b = '{ "event":"other" }';
  assert.equal((await post("razorpay/" + o.org, b, { "x-razorpay-signature": createHmac("sha256", "ws").update(b).digest("hex") })).status, 200);
});
test("hook: sign-in codes go out by SMS; signed, fresh and limited per phone", async () => {
  const key = new Uint8Array([1, 2, 3, 4]), body = (p: string, otp = "123456") => JSON.stringify({ user: { phone: p }, sms: { otp } });
  const texts: string[] = [];
  net.unshift(async (u, r) => {
    if (u !== "https://sms.test/otp") return;
    texts.push(await r.text());
    return json({ id: "m" });
  });
  const head = (b: string, at = Date.now()) => {
    const ts = String(Math.floor(at / 1000));
    return { "webhook-id": "w1", "webhook-timestamp": ts, "webhook-signature": "v1,xx v1," + createHmac("sha256", key).update(`w1.${ts}.${b}`).digest("base64") };
  };
  setToday(null);
  Object.assign(vars, { SMS_GATEWAY_URL: "https://sms.test/otp", SMS_GATEWAY_USERNAME: "u", SMS_GATEWAY_PASSWORD: "p" });
  const p = phone().slice(1), b = body(p); // Supabase sends the number without "+"
  assert.equal((await post("send-sms", b, head(b))).status, 503);
  vars.SMS_HOOK_SECRET = "v1,whsec_" + btoa(String.fromCharCode(...key));
  assert.deepEqual(await post("send-sms", b, { ...head(b), "webhook-signature": "v1,xx" }), { status: 401, body: { error: { http_code: 401, message: "Invalid signature" } } });
  assert.equal((await post("send-sms", b, head(b, Date.now() - 301_000))).status, 401);
  assert.equal((await post("send-sms", b)).status, 401);
  assert.deepEqual(await post("send-sms", b, head(b)), { status: 200, body: {} });
  assert.deepEqual(JSON.parse(texts[0]), { phoneNumbers: ["+" + p], textMessage: { text: "Your FlatDesk verification code is 123456. Do not share it with anyone." } });
  assert.equal((await post("send-sms", b, head(b))).status, 429); // within a minute
  const bad = body("12");
  assert.equal((await post("send-sms", bad, head(bad))).status, 400);
  const q = body(phone());
  vars.SMS_GATEWAY_URL = "";
  assert.equal((await post("send-sms", q, head(q))).status, 502);
  setToday("2026-12-10");
});
test("announcement routes are not open to visitors", async () => {
  fails(await call("GET", "/ops/dashboard"), 401, "UNAUTHORIZED");
});
