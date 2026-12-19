// Ported from SmsGatewayTests, ReminderDaysTests; plus the rules of NotificationService and NoticeService.
import { assert, db, fails, flat, home, json, logs, net, ok, owner, row, sent, setToday, test, vars } from "./kit.ts";
import { deliver } from "../_shared/notify.ts";
import { orgsToRemind, remindFor } from "../_shared/notice.ts";

setToday("2026-12-10");
const GW = "https://sms.test/send";
Object.assign(vars, { SMS_GATEWAY_URL: GW, SMS_GATEWAY_USERNAME: "u", SMS_GATEWAY_PASSWORD: "p" });
let answer: () => Response | Promise<Response> = () => json({ id: "m1", state: "Pending" }, 202);
net.push((u) => u === GW ? answer() : undefined);
const N = (over = {}) => ({ title: " Water ", body: "No water 2-4 pm", audience: "ALL", channels: ["SMS", "SMS", "PUSH"], ...over });

test("a notice goes once to every current occupant with a phone and to the chosen flats", async () => {
  const o = await owner(), a = await home(o), b = await home(o, { phone: "+919812300002" }), empty = await flat(o);
  const id = ok(await o.post("/notices", N()), 201).id;
  const l = await logs(o.org);
  assert.deepEqual(l.map((x) => [x.channel, x.recipient, x.template, x.body, x.status].join("|")).sort(),
    ["SMS|+919812300001|NOTICE|Water: No water 2-4 pm|QUEUED", "SMS|+919812300002|NOTICE|Water: No water 2-4 pm|QUEUED"]);
  assert.deepEqual((await db`select flat_id from notice_targets where notice_id = ${id}`).map((x) => x.flatId).sort(), [a.flat, b.flat, empty.id].sort());
  assert.equal((await db`select 1 from pgmq.q_notify where message->>'id' in ${db(l.map((x) => x.id))}`).length, 2);
  ok(await o.post("/notices", N({ audience: "PROPERTY", propertyId: b.propertyId, channels: [] })), 201);
  assert.equal((await logs(o.org)).length, 2);
  ok(await o.del("/notices/" + id), 204);
  fails(await o.del("/notices/" + id), 404, "NOT_FOUND");
});
test("notice checks: audience, other organization's flat or property, nothing saved", async () => {
  const o = await owner(), x = await home(await owner());
  fails(await o.post("/notices", N({ audience: "PROPERTY" })), 400, "VALIDATION_FAILED", "propertyId");
  fails(await o.post("/notices", N({ audience: "FLATS", flatIds: [] })), 400, "VALIDATION_FAILED", "flatIds");
  fails(await o.post("/notices", N({ audience: "FLATS", flatIds: [x.flat] })), 404, "NOT_FOUND");
  fails(await o.post("/notices", N({ audience: "PROPERTY", propertyId: x.propertyId })), 404, "NOT_FOUND");
  assert.equal((await db`select 1 from notices where org_id = ${o.org}`).length, 0);
});
test("a notice bigger than the messages left is not sent or saved", async () => {
  const o = await owner(), h = await home(o);
  await home(o, { phone: "+919812300002" });
  await db`update organizations set plan_code = 'T1' where id = ${o.org}`.catch(async () => {
    await db`insert into plans (code, name, price_per_flat, monthly_messages) values ('T1', 'T', 0, 1)`;
    await db`update organizations set plan_code = 'T1' where id = ${o.org}`;
  });
  assert.match(fails(await o.post("/notices", N()), 403, "MESSAGE_QUOTA_EXCEEDED").message, /needs 2 messages but only 1 are left/);
  assert.equal((await logs(o.org)).length, 0);
  ok(await o.post("/notices", N({ audience: "FLATS", flatIds: [h.flat, h.flat] })), 201);
  assert.equal((await logs(o.org)).length, 1);
});

const queued = async () => {
  const o = await owner();
  await home(o);
  ok(await o.post("/notices", N()), 201);
  return (await logs(o.org))[0].id as string;
};
const log = (id: string) => row(db`select status, attempts, provider_msg_id, error from message_logs where id = ${id}`);
test("the SMS gateway gets the number and text with Basic auth; a sent message is not sent again", async () => {
  const id = await queued();
  sent.length = 0;
  assert.equal(await deliver(id), null);
  assert.equal(await deliver(id), null);
  assert.equal(sent.length, 1);
  assert.deepEqual([JSON.parse(sent[0].body), sent[0].headers.get("authorization")],
    [{ phoneNumbers: ["+919812300001"], textMessage: { text: "Water: No water 2-4 pm" } }, "Basic " + btoa("u:p")]);
  assert.deepEqual(await log(id), { status: "SENT", attempts: 1, providerMsgId: "m1", error: null });
});
test("a busy gateway is tried 5 times; wrong credentials or a missing setting fail at once", async () => {
  const id = await queued();
  try {
    answer = () => json({}, 503);
    for (let i = 0; i < 4; i++) assert.equal(await deliver(id), "SMS gateway answered HTTP 503");
    assert.equal((await log(id)).status, "QUEUED");
    assert.equal(await deliver(id), null);
    assert.deepEqual(await log(id), { status: "FAILED", attempts: 5, providerMsgId: null, error: "SMS gateway answered HTTP 503" });
    answer = () => json({}, 401);
    const b = await queued();
    assert.equal(await deliver(b), null);
    assert.equal((await log(b)).error, "SMS gateway rejected the credentials (HTTP 401)");
    answer = () => { throw new TypeError("secret host"); };
    assert.equal(await deliver(await queued()), "SMS gateway unreachable (TypeError)");
    const c = await queued();
    vars.SMS_GATEWAY_URL = "http://sms.test/send"; // credentials never go over plain HTTP
    assert.equal(await deliver(c), null);
    assert.equal((await log(c)).error, "SMS gateway is not configured: an https:// SMS_GATEWAY_URL is missing");
  } finally {
    vars.SMS_GATEWAY_URL = GW;
    answer = () => json({ id: "m1" });
  }
});
test("WhatsApp uses the approved template, and says so when it is not set up", async () => {
  const o = await owner();
  await home(o);
  ok(await o.post("/notices", N({ channels: ["WHATSAPP"] })), 201);
  const [l] = await logs(o.org);
  await deliver(l.id);
  assert.equal((await log(l.id)).error, "WHATSAPP provider is not set up");
  Object.assign(vars, { WA_TOKEN: "t", WA_PHONE_ID: "55" });
  net.unshift((u) => u === "https://graph.facebook.com/v21.0/55/messages" ? json({ messages: [{ id: "wa1" }] }) : undefined);
  ok(await o.post("/notices", N({ channels: ["WHATSAPP"] })), 201);
  const l2 = (await logs(o.org)).find((x) => x.status === "QUEUED")!;
  sent.length = 0;
  await deliver(l2.id);
  assert.equal((await log(l2.id)).providerMsgId, "wa1");
  const b = JSON.parse(sent[0].body);
  assert.deepEqual([b.to, b.template.name, b.template.components[0].parameters[0].text], ["919812300001", "flatapp_message", "Water: No water 2-4 pm"]);
});

test("reminders: the organization's days, or the flat's own; once per bill and day; paid bills never", async () => {
  const o = await owner("Asha Homes"), a = await home(o), b = await home(o, { phone: "+919812300002" }), c = await home(o, { phone: "+919812300003" });
  await db`update org_settings set reminder_offsets = '{-3,0,3}', reminders_enabled = true where org_id = ${o.org}`;
  await db`update invoices set due_date = '2026-12-13' where org_id = ${o.org}`;
  ok(await o.put(`/flats/${b.flat}/reminders`, { enabled: true, offsets: [5] }), 204);
  await db`update invoices set amount_paid = total, status = 'PAID' where flat_id = ${c.flat}`;
  assert.equal(await remindFor(o.org), 1);
  assert.equal(await remindFor(o.org), 0);
  const no = (await row(db`select invoice_no from invoices where flat_id = ${a.flat}`)).invoiceNo, num = (await row(db`select number from flats where id = ${a.flat}`)).number;
  const l = await logs(o.org);
  assert.deepEqual(l.map((x) => [x.template, x.body]), [["REMINDER_-3", `Asha Homes: Rs 15,000.00 for flat ${num} (${no}) is due on 13 Dec 2026. Please pay to avoid a late fee.`]]);
  try {
    setToday("2026-12-18");
    assert.equal(await remindFor(o.org), 1);
    assert.match((await logs(o.org)).find((x) => x.template === "REMINDER_5")!.body, /was due on 13 Dec 2026/);
    setToday("2026-12-13");
    await db`update org_settings set reminders_enabled = false where org_id = ${o.org}`;
    assert.equal(await remindFor(o.org), 0);
    await db`update org_settings set reminders_enabled = true where org_id = ${o.org}`;
    assert.equal(await remindFor(o.org), 1);
    assert.match((await logs(o.org)).find((x) => x.template === "REMINDER_0")!.body, /is due today/);
  } finally {
    setToday("2026-12-10");
  }
  assert.ok((await orgsToRemind()).includes(o.org));
});
test("an automatic message over the quota is logged as failed, never thrown", async () => {
  const o = await owner(), h = await home(o);
  await db`insert into plans (code, name, price_per_flat, monthly_messages) values ('T0', 'T', 0, 0) on conflict do nothing`;
  await db`insert into plan_features (plan_code, feature) values ('T0', 'REMINDERS') on conflict do nothing`;
  await db`update organizations set plan_code = 'T0' where id = ${o.org}`;
  const b = await row(db`select id from invoices where flat_id = ${h.flat}`);
  ok(await o.post("/payments", { invoiceId: b.id, amount: 1, mode: "CASH" }), 201);
  const [l] = await logs(o.org);
  assert.deepEqual([l.status, l.error], ["FAILED", "Monthly message quota used up"]);
});
