// Background work: Supabase Cron calls this with a private key while a queue has messages (migration 0028).
import { createApp, env, errorJson, same } from "../_shared/http.ts";
import { work } from "../_shared/queue.ts";

export const app = createApp(/^\/worker$/);
app.post("/worker", async (c) => {
  if (!same(env("WORKER_KEY"), c.req.header("x-worker-key"))) return errorJson(c, 401, "UNAUTHORIZED", "Invalid key");
  await work();
  return c.json({});
});
