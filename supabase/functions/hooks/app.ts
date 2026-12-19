// Calls from outside without a login: each one proves itself with a signature over its raw body.
import { createApp } from "../_shared/http.ts";
import { razorpayWebhook } from "../_shared/razorpay.ts";
import { smsHook } from "../_shared/sms_hook.ts";

export const app = createApp(/^\/hooks\//);
app.post("/hooks/razorpay/:org", async (c) => {
  await razorpayWebhook(c.req.param("org"), await c.req.text(), c.req.header("x-razorpay-signature") ?? null);
  return c.body(null, 200);
});
app.post("/hooks/send-sms", async (c) => smsHook(c.req.raw.headers, await c.req.text()));
