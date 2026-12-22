// Voice (P1-VOICE-01): speak instead of typing; voice notes on complaints and notices.
import { assert, db, fails, files, flat, home, json, logs, net, ok, owner, resident, sent, setToday, test, vars } from "./kit.ts";

setToday("2026-12-10");
let heard: unknown = { text: "बाथरूम का नल टपक रहा है" };
net.push((u) => u === "https://api.openai.com/v1/audio/transcriptions" ? (heard ? json(heard) : json({}, 500)) : undefined);
const audio = (bytes = new Uint8Array([26, 69, 223, 163]), name = "voice.webm", type = "audio/webm") => { const f = new FormData(); f.set("file", new File([bytes as any], name, { type })); return f; };

test("speech becomes text for owners and tenants; never without a key, a sound or a login", async () => {
  const o = await owner(), h = await home(o), r = await resident(o, h);
  fails(await o.post("/speech/text", audio()), 503, "AI_NOT_READY");
  vars.OPENAI_API_KEY = "sk-test";
  assert.deepEqual(ok(await o.post("/speech/text", audio())), { text: "बाथरूम का नल टपक रहा है" });
  assert.deepEqual(ok(await r.post("/speech/text", audio(undefined, "voice.m4a", "audio/mp4"))), { text: "बाथरूम का नल टपक रहा है" });
  const asked = sent.findLast((s) => s.url.includes("transcriptions"))!;
  assert.match(asked.body, /gpt-4o-mini-transcribe/);
  assert.match(asked.body, /Hindi, Marathi or English/);
  fails(await o.post("/speech/text", audio(new Uint8Array([1]), "a.txt", "text/plain")), 400, "VALIDATION_FAILED", "file");
  fails(await o.post("/speech/text", audio(new Uint8Array(6_000_001))), 400, "VALIDATION_FAILED", "file");
  heard = null;
  fails(await o.post("/speech/text", audio()), 502, "NOT_HEARD");
  heard = { text: "   " };
  fails(await o.post("/speech/text", audio()), 502, "NOT_HEARD");
});
test("a short recording may be uploaded for complaints and notices only", async () => {
  const o = await owner(), up = (kind: string, contentType: string, size = 50_000) => o.post("/files/upload-url", { kind, contentType, size });
  assert.match(ok(await up("complaints", "audio/webm")).key, new RegExp(`^complaints/${o.org}/[\\w-]+\\.webm$`));
  assert.match(ok(await up("notices", "audio/mp4")).key, /\.m4a$/);
  fails(await up("documents", "audio/webm"), 400, "FILE_TYPE_NOT_ALLOWED", "contentType");
  fails(await up("notices", "audio/webm", 6 * 1024 * 1024), 400, "FILE_TOO_LARGE", "size");
});
test("a voice notice: no text needed; the SMS says to listen in the app; only its tenants can play it", async () => {
  const o = await owner(), a = await home(o), b = await home(o, { phone: "+919812300002" }), ra = await resident(o, a), rb = await resident(o, b);
  const N = (over = {}) => o.post("/notices", { title: "Water", body: "", audience: "FLATS", flatIds: [a.flat], channels: ["SMS"], ...over });
  fails(await N(), 400, "VALIDATION_FAILED", "body");
  fails(await N({ voiceKey: `notices/${(await owner()).org}/x.webm` }), 400, "VALIDATION_FAILED", "voiceKey");
  const key = `notices/${o.org}/v1.webm`;
  const id = ok(await N({ voiceKey: key }), 201).id;
  assert.equal((await db`select voice_key from notices where id = ${id}`)[0].voiceKey, key);
  assert.deepEqual((await logs(o.org)).map((x) => x.body), ["Water: Voice message. Open the app to listen."]);
  ok(await ra.get("/resident/files?key=" + encodeURIComponent(key)));
  fails(await rb.get("/resident/files?key=" + encodeURIComponent(key)), 404, "NOT_FOUND"); // not sent to b's flat
  ok(await o.post("/notices", { title: "Both", body: "Text too", audience: "ALL", channels: [], voiceKey: `notices/${o.org}/v2.webm` }), 201);
});
test("a complaint can carry 5 photos and a voice note", async () => {
  const o = await owner(), h = await home(o), r = await resident(o, h), k = (n: string) => `complaints/${o.org}/${n}`;
  const id = ok(await r.post("/resident/complaints", { flatId: h.flat, category: "PLUMBING", title: "Tap", description: "", photoKeys: ["1.jpg", "2.jpg", "3.jpg", "4.jpg", "5.jpg", "v.webm"].map(k) }), 201).id;
  assert.equal((await db`select 1 from complaint_attachments where complaint_id = ${id}`).length, 6);
  ok(await r.get("/resident/files?key=" + encodeURIComponent(k("v.webm"))));
});
