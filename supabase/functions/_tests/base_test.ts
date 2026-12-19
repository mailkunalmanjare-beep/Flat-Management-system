// Ported from SecurityConfigTests, ApiExceptionHandlerTests, AccountControllerTests, OwnerInviteGateTests; plus the gates of WebConfig.
import { assert, call, client, db, fails, login, ok, operator, owner, phone, test, token } from "./kit.ts";

const VALID = () => ({ name: "Asha Patil", phone: phone(), organizationName: "Sunrise Rentals", invoice: { dueDay: 7, invoicePrefix: "INV", receiptPrefix: "RCP", upiId: "asha@okaxis" } });

test("the API needs a valid token", async () => {
  fails(await call("GET", "/me"), 401, "UNAUTHORIZED");
  const l = await login();
  const me = (t: string) => call("GET", "/me", undefined, { authorization: "Bearer " + t });
  fails(await me("rubbish"), 401, "UNAUTHORIZED");
  fails(await me(await token(l, {}, { key: "bad" })), 401, "UNAUTHORIZED");
  fails(await me(await token(l, {}, { exp: "-5m" })), 401, "UNAUTHORIZED");
  fails(await me(await token(l, { iss: "x" }) + "x"), 401, "UNAUTHORIZED");
  const none = btoa('{"alg":"none"}').replaceAll("=", "") + "." + btoa(JSON.stringify({ sub: l.sub, exp: 9999999999 })).replaceAll("=", "") + ".";
  fails(await me(none), 401, "UNAUTHORIZED");
  ok(await me(await token(l)));
});
test("claims in the token never raise rights: the database row decides", async () => {
  const l = await login();
  const t = await token(l, { app_role: "SUPER_ADMIN", org_id: crypto.randomUUID() });
  fails(await call("GET", "/ops/plans", undefined, { authorization: "Bearer " + t }), 403, "FORBIDDEN");
});
test("unknown route, bad JSON and bad ids", async () => {
  const o = await owner();
  fails(await o.get("/nope"), 404, "NOT_FOUND");
  fails(await o.post("/onboarding", "{oops"), 400, "BAD_REQUEST");
  assert.ok((await o.get("/nope")).body.traceId);
});
test("CORS: only our websites", async () => {
  const from = (origin: string) => call("OPTIONS", "/me", undefined, { origin, "access-control-request-method": "PUT", "access-control-request-headers": "authorization,idempotency-key" });
  const good = await from("https://flatapp-admin-three.vercel.app");
  assert.equal(good.headers.get("access-control-allow-origin"), "https://flatapp-admin-three.vercel.app");
  assert.match(good.headers.get("access-control-allow-headers") ?? "", /Idempotency-Key/i);
  assert.equal((await from("http://localhost:8081")).headers.get("access-control-allow-origin"), "http://localhost:8081");
  assert.equal((await from("https://evil.example")).headers.get("access-control-allow-origin"), null);
  assert.equal((await from("http://localhost:1.evil.example")).headers.get("access-control-allow-origin"), null);
});
test("onboarding creates organization, settings and owner on a PRO trial", async () => {
  const c = await client(await login());
  const before = ok(await c.get("/me"));
  assert.deepEqual([before.onboarded, before.email, before.invite], [false, c.login.email, null]);
  const body = VALID();
  const { organizationId } = ok(await c.post("/onboarding", body), 201);
  const me = ok(await c.get("/me"));
  assert.deepEqual([me.onboarded, me.name, me.phone, me.role, me.organization], [true, "Asha Patil", body.phone, "OWNER_ADMIN",
    { id: organizationId, name: "Sunrise Rentals", plan: "PRO", brand: "Sunrise Rentals", logoUrl: null }]);
  const [s] = await db`select due_day, lead_days, grace_days, upi_id from org_settings where org_id = ${organizationId}`;
  assert.deepEqual({ ...s }, { dueDay: 7, leadDays: 5, graceDays: 3, upiId: "asha@okaxis" });
  fails(await c.post("/onboarding", VALID()), 409, "ALREADY_ONBOARDED");
});
test("onboarding without invoice details uses the defaults", async () => {
  const o = await owner();
  const [s] = await db`select due_day, invoice_prefix, receipt_prefix from org_settings where org_id = ${o.org}`;
  assert.deepEqual({ ...s }, { dueDay: 5, invoicePrefix: "INV", receiptPrefix: "RCP" });
});
test("onboarding checks its fields and saves nothing", async () => {
  const c = await client(await login());
  const inv = VALID().invoice;
  fails(await c.post("/onboarding", { ...VALID(), phone: "12345" }), 400, "VALIDATION_FAILED", "phone");
  fails(await c.post("/onboarding", { ...VALID(), name: "  " }), 400, "VALIDATION_FAILED", "name");
  fails(await c.post("/onboarding", { ...VALID(), invoice: { ...inv, dueDay: 31 } }), 400, "VALIDATION_FAILED", "invoice.dueDay");
  assert.equal(ok(await c.get("/me")).onboarded, false);
});
test("a mobile number belongs to one account", async () => {
  const a = VALID(), c = await client(await login()), d = await client(await login());
  ok(await c.post("/onboarding", a), 201);
  fails(await d.post("/onboarding", { ...VALID(), phone: a.phone }), 409, "PHONE_TAKEN", "phone");
  ok(await d.post("/onboarding", VALID()), 201);
  fails(await d.put("/me", { name: "D", phone: a.phone }), 409, "PHONE_TAKEN", "phone");
  assert.equal(ok(await d.put("/me", { name: " Dev ", phone: null })).name, "Dev");
});
test("a double submit creates one organization", async () => {
  const c = await client(await login());
  const r = await Promise.all([1, 2, 3].map(() => c.post("/onboarding", VALID())));
  assert.deepEqual(r.map((x) => x.status).sort(), [201, 409, 409]);
  assert.equal((await db`select 1 from users where id = ${c.id}`).length, 1);
});
test("an owner invite sets the plan; it matches the login's own email, not typed text", async () => {
  const l = await login();
  await db`insert into owner_invites (name, email, plan_code) values ('Asha', ${l.email!}, 'BASIC')`;
  const c = await client(l);
  assert.deepEqual(ok(await c.get("/me")).invite, { name: "Asha", planCode: "BASIC" });
  ok(await c.post("/onboarding", VALID()), 201);
  assert.equal(ok(await c.get("/me")).organization.plan, "BASIC");
  assert.equal((await db`select 1 from owner_invites where email = ${l.email!} and accepted_by = ${l.sub}`).length, 1);
});
test("a suspended organization keeps only /me; a disabled login gets nothing", async () => {
  const o = await owner("S"), p = await owner("D");
  await db`update organizations set status = 'SUSPENDED' where id = ${o.org}`;
  await db`update users set active = false where id = ${p.id}`;
  const { forget } = await import("../_shared/http.ts");
  forget();
  ok(await o.get("/me"));
  fails(await o.put("/organization", { name: "X" }), 403, "ORG_SUSPENDED");
  fails(await p.get("/me"), 403, "ACCOUNT_DISABLED");
});
test("unexpected errors hide their text", async () => {
  const op = await operator();
  await db`alter table plans rename to plans_gone`;
  const r = fails(await op.get("/ops/plans"), 500, "INTERNAL_ERROR");
  await db`alter table plans_gone rename to plans`;
  assert.equal(r.message, "Something went wrong. Please try again.");
});
