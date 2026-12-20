// Reading a photo with OpenAI (ADR-038, ADR-049): strict JSON, advice only. Never throws: no key, a timeout or an odd answer gives null.
import { Buffer } from "node:buffer";
import { readFile } from "./files.ts";
import { env } from "./http.ts";

export const aiReady = () => !!env("OPENAI_API_KEY");
export async function readPhoto(orgId: string, fileKey: string, o: { name: string; model: string; prompt: string; fields: Record<string, unknown> }) {
  const key = env("OPENAI_API_KEY");
  if (!key) return null;
  try {
    const image = `data:image/${fileKey.endsWith(".png") ? "png" : "jpeg"};base64,` + Buffer.from(await readFile(orgId, fileKey)).toString("base64");
    const content = [{ type: "text", text: o.prompt }, { type: "image_url", image_url: { url: image, detail: "high" } }];
    const schema = { type: "object", additionalProperties: false, properties: o.fields, required: Object.keys(o.fields) };
    const r = await fetch("https://api.openai.com/v1/chat/completions", {
      method: "POST",
      headers: { Authorization: "Bearer " + key, "Content-Type": "application/json" },
      signal: AbortSignal.timeout(25_000),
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
