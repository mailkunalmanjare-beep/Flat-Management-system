// Reading a photo with OpenAI (ADR-038, ADR-049): strict JSON, advice only. Never throws: no key, a timeout or an odd answer gives null.
import { Buffer } from "node:buffer";
import { readFile } from "./files.ts";
import { env } from "./http.ts";

export const aiReady = () => !!env("OPENAI_API_KEY");
type Ask = { name: string; model: string; prompt: string; fields: Record<string, unknown>; seconds?: number };
export async function readPhoto(orgId: string, fileKey: string, o: Ask) {
  return await ask(o, async () => ({ type: "image_url", image_url: { url: image(await readFile(orgId, fileKey), fileKey.endsWith(".png")), detail: "high" } }));
}
export const image = (bytes: Uint8Array, png: boolean) => `data:image/${png ? "png" : "jpeg"};base64,` + Buffer.from(bytes).toString("base64");
/** A photo (data: URL) or a text, read with the prompt into the fields. */
export const readThis = (o: Ask, what: { image: string } | { text: string }) =>
  ask(o, () => Promise.resolve("image" in what ? { type: "image_url", image_url: { url: what.image, detail: "high" } } : { type: "text", text: what.text }));
async function ask(o: Ask, part: () => Promise<Record<string, unknown>>) {
  const key = env("OPENAI_API_KEY");
  if (!key) return null;
  try {
    const content = [{ type: "text", text: o.prompt }, await part()];
    const schema = { type: "object", additionalProperties: false, properties: o.fields, required: Object.keys(o.fields) };
    const r = await fetch("https://api.openai.com/v1/chat/completions", {
      method: "POST",
      headers: { Authorization: "Bearer " + key, "Content-Type": "application/json" },
      signal: AbortSignal.timeout((o.seconds ?? 25) * 1000),
      body: JSON.stringify({
        model: o.model,
        temperature: 0,
        messages: [{ role: "user", content }],
        response_format: { type: "json_schema", json_schema: { name: o.name, strict: true, schema } },
      }),
    });
    if (!r.ok) throw new Error("HTTP " + r.status);
    return JSON.parse((await r.json()).choices[0].message.content) as Record<string, unknown>;
  } catch (e) {
    console.warn(`Photo read failed (${o.name}): ` + (e instanceof Error ? e.message : "error")); // the key is never in the message
    return null;
  }
}
