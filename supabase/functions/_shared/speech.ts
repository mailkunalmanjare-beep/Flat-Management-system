// Speak instead of typing (P1-VOICE-01): a short recording becomes text with OpenAI. The recording is not kept.
import type { Hono } from "npm:hono@4.13.27";
import { aiReady } from "./ai.ts";
import { AUDIO } from "./files.ts";
import { type Env, env, fail, invalid, member } from "./http.ts";
import { allow } from "./notify.ts";

const HINT = "Indian flat rental: complaints, notices, expenses, rent. The speaker may use Hindi, Marathi or English, or mix them.";
async function toText(userId: string, f: File): Promise<string> {
  const ext = f.name.split(".").pop()?.toLowerCase(), given = f.type.split(";")[0];
  const type = given in AUDIO ? given : Object.keys(AUDIO).find((k) => AUDIO[k] === ext) ?? given; // an upload may say only octet-stream
  if (!(type in AUDIO) || f.size > 6_000_000) invalid("Record again, at most 2 minutes", "file");
  if (!aiReady()) fail(503, "AI_NOT_READY", "Speaking is not set up yet. Ask the operator to add the OpenAI key.");
  if (!(await allow("speech:" + userId, 200))) fail(429, "TOO_MANY", "Too many recordings this hour. Try again later.");
  const form = new FormData();
  form.set("file", new File([await f.arrayBuffer()], "voice." + AUDIO[type], { type }));
  form.set("model", env("OPENAI_SPEECH_MODEL", "gpt-4o-mini-transcribe"));
  form.set("prompt", HINT);
  try {
    const r = await fetch("https://api.openai.com/v1/audio/transcriptions", {
      method: "POST", headers: { Authorization: "Bearer " + env("OPENAI_API_KEY") }, body: form, signal: AbortSignal.timeout(60_000),
    });
    if (!r.ok) throw new Error("HTTP " + r.status);
    const text = String((await r.json()).text ?? "").trim();
    if (text) return text;
  } catch (e) {
    console.warn("Speech failed: " + (e instanceof Error ? e.message : "error")); // the key is never in the message
  }
  return fail(502, "NOT_HEARD", "Your voice could not be understood. Speak again, close to the phone.");
}
export function speechRoutes(app: Hono<Env>) {
  app.post("/speech/text", async (c) => {
    const t = member(c), f = (await c.req.parseBody())["file"];
    if (!(f instanceof File)) return invalid("Record again", "file");
    return c.json({ text: await toText(t.userId, f) });
  });
}
