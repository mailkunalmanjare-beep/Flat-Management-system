// P1-NOT-07: messages to tenants in English, Hindi or Marathi.
import { assert, bill, db, fails, home, json, logs, net, ok, owner, row, sent, setToday, test, vars } from "./kit.ts";
import { remindFor } from "../_shared/notice.ts";
import { say } from "../_shared/messages.ts";

setToday("2026-12-10");
let ai: unknown = null;
net.push((u) => u.startsWith("https://api.openai.com/") ? (ai ? json({ choices: [{ message: { content: JSON.stringify(ai) } }] }) : json({}, 500)) : undefined);
const last = async (org: string, template: string) => (await logs(org)).filter((x) => x.template === template).at(-1)!.body as string;

test("the owner chooses the language of all messages; one tenant can have another", async () => {
  const o = await owner("Asha Homes");
  assert.equal((await row(db`select message_language from org_settings where org_id = ${o.org}`)).messageLanguage, "en");
  ok(await o.put("/settings/message-language", { language: "hi" }), 204);
  const a = await home(o), b = await home(o, { phone: "+919812300002", messageLanguage: "mr" });
  await db`update org_settings set reminder_offsets = '{3}', reminders_enabled = true where org_id = ${o.org}`;
  await db`update invoices set due_date = '2026-12-07' where org_id = ${o.org}`;
  assert.equal(await remindFor(o.org), 2);
  const l = await logs(o.org), of = (phone: string) => l.find((x) => x.recipient === phone)!.body;
  assert.match(of("+919812300001"), /07 Dec 2026 को भरना था/);
  assert.match(of("+919812300002"), /07 Dec 2026 ला भरायचे होते/);
  ok(await o.post("/payments", { invoiceId: (await bill(a.flat)).id, amount: 1, mode: "CASH" }), 201);
  assert.match(await last(o.org, "RECEIPT"), /मिल गए/);
  ok(await o.post(`/occupants/${b.occupant}/invite`, {}), 201);
  assert.match(await last(o.org, "RESIDENT_INVITE"), /नमस्कार.*लॉगिन ID/);
});
test("a wrong language is refused; a tenant's language can be changed and cleared", async () => {
  const o = await owner(), h = await home(o), of = async () => (await row(db`select message_language from occupants where id = ${h.occupant}`)).messageLanguage;
  fails(await o.put("/settings/message-language", { language: "fr" }), 400, "VALIDATION_FAILED", "language");
  const body = { flatId: h.flat, name: "Ravi Kumar", phone: "+919812300001", kind: "TENANT" };
  ok(await o.put("/occupants/" + h.occupant, { ...body, messageLanguage: "hi" }), 204);
  assert.equal(await of(), "hi");
  ok(await o.put("/occupants/" + h.occupant, body), 204); // left out: kept
  assert.equal(await of(), "hi");
  ok(await o.put("/occupants/" + h.occupant, { ...body, messageLanguage: "" }), 204);
  assert.equal(await of(), null);
});
test("a voice-only notice tells each tenant in their language", async () => {
  const o = await owner();
  await home(o, { messageLanguage: "mr" });
  ok(await o.post("/notices", { title: "Water", voiceKey: `notices/${o.org}/a.webm`, audience: "ALL", channels: ["SMS"] }), 201);
  assert.equal(await last(o.org, "NOTICE"), "Water: " + say.mr.voice);
});
test("a notice is translated for the owner to check; nothing is sent", async () => {
  const o = await owner();
  delete vars.OPENAI_API_KEY;
  fails(await o.post("/notices/translate", { title: "Water", body: "No water", to: "hi" }), 503, "AI_NOT_READY");
  vars.OPENAI_API_KEY = "sk-test";
  fails(await o.post("/notices/translate", { title: "Water", body: "No water", to: "hi" }), 502, "NOT_TRANSLATED");
  ai = { title: "पानी", body: "पानी नहीं आएगा" };
  assert.deepEqual(ok(await o.post("/notices/translate", { title: "Water", body: "No water", to: "hi" }), 200), ai);
  assert.match(sent.at(-1)!.body, /Hindi/);
  assert.equal((await logs(o.org)).length, 0);
});
test("every language has every message", () => {
  for (const l of [say.hi, say.mr]) assert.deepEqual(Object.keys(l).sort(), Object.keys(say.en).sort());
});
