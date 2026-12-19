// Ported from BrandingTests, FileServiceTests; plus settings and plan rules of OrganizationService and PlatformController.
import { assert, client, db, fails, files, login, ok, operator, owner, SECRET, sent, test } from "./kit.ts";

const S = { dueDay: 10, leadDays: 4, graceDays: 2, lateFeeType: "PERCENT", lateFeeValue: 2.5, reminderOffsets: [3, -3, 3], remindersEnabled: true, allowPartialPayments: false,
  invoicePrefix: "SR-INV", receiptPrefix: "SR-R", upiId: " asha@okaxis".trim(), bankDetails: { accountName: "Asha", ifsc: "HDFC0001234" } };

test("the owner saves settings; they come back as saved", async () => {
  const o = await owner();
  const r = ok(await o.put("/settings", S));
  assert.deepEqual(r, { orgId: o.org, ...S, reminderOffsets: [-3, 3], logoKey: null });
  const back = ok(await o.put("/settings", { ...S, lateFeeType: "NONE", upiId: "", bankDetails: {} }));
  assert.deepEqual([back.lateFeeValue, back.upiId, back.bankDetails], [0, null, null]);
});
test("settings limits", async () => {
  const o = await owner();
  const bad = async (over: object, field: string) => fails(await o.put("/settings", { ...S, ...over }), 400, "VALIDATION_FAILED", field);
  await bad({ dueDay: 29 }, "dueDay");
  await bad({ leadDays: 21 }, "leadDays");
  await bad({ graceDays: 31 }, "graceDays");
  await bad({ lateFeeType: "X" }, "lateFeeType");
  await bad({ lateFeeValue: 100.01 }, "lateFeeValue");
  await bad({ lateFeeValue: -1 }, "lateFeeValue");
  await bad({ reminderOffsets: [31] }, "reminderOffsets[0]");
  await bad({ reminderOffsets: null }, "reminderOffsets");
  await bad({ invoicePrefix: "inv/" }, "invoicePrefix");
  await bad({ upiId: "not a upi" }, "upiId");
  await bad({ bankDetails: { pin: "1234" } }, "bankDetails");
});
test("only the owner changes settings, not a sub-admin", async () => {
  const o = await owner(), l = await login();
  await db`insert into users (id, org_id, role, name, email, auth_method) values (${l.sub}, ${o.org}, 'SUB_ADMIN', 'Sub', ${l.email!}, 'EMAIL')`;
  const sub = await client(l);
  assert.equal(fails(await sub.put("/settings", S), 403, "FORBIDDEN").message, "Only the owner can do this");
  ok(await sub.post("/properties", { name: "T" }), 201);
});
test("brand name falls back to the organization's name; logo must be this organization's", async () => {
  const o = await owner(), key = `logos/${o.org}/a.png`;
  const me = async () => ok(await o.get("/me")).organization;
  ok(await o.put("/organization", { name: " Sunrise ", brandName: " Rutej Homes ", logoKey: key }), 204);
  const m = await me();
  assert.deepEqual([m.name, m.brand, m.logoUrl], ["Sunrise", "Rutej Homes", `https://test.supabase.co/storage/v1/object/sign/files/${key}?token=down`]);
  ok(await o.put("/organization", { name: "Sunrise", brandName: "  ", logoKey: "" }), 204);
  assert.deepEqual([(await me()).brand, (await me()).logoUrl], ["Sunrise", null]);
  for (const k of [`logos/${crypto.randomUUID()}/a.png`, `documents/${o.org}/a.png`, `logos/${o.org}/../a.png`]) {
    fails(await o.put("/organization", { name: "S", logoKey: k }), 400, "INVALID_FILE_KEY", "logoKey");
  }
});
test("upload links: kind, type and size are checked, the key belongs to the organization", async () => {
  const o = await owner();
  const up = (kind: string, contentType: string, size: number) => o.post("/files/upload-url", { kind, contentType, size });
  const r = ok(await up("documents", "application/pdf", 9 * 1024 * 1024));
  assert.match(r.key, new RegExp(`^documents/${o.org}/[0-9a-f-]{36}\\.pdf$`));
  assert.equal(r.url, `https://test.supabase.co/storage/v1/object/upload/sign/files/${r.key}?token=up`);
  assert.deepEqual(r.headers, { "Content-Type": "application/pdf" });
  assert.equal(sent.at(-1)!.headers.get("apikey"), SECRET);
  fails(await up("documents", "image/png", 6 * 1024 * 1024), 400, "FILE_TOO_LARGE", "size");
  fails(await up("documents", "application/pdf", 11 * 1024 * 1024), 400, "FILE_TOO_LARGE", "size");
  fails(await up("documents", "application/zip", 10), 400, "FILE_TYPE_NOT_ALLOWED", "contentType");
  fails(await up("secrets", "image/png", 10), 400, "VALIDATION_FAILED", "kind");
  fails(await up("documents", "image/png", 0), 400, "VALIDATION_FAILED", "size");
});
test("download links only for the organization's own files", async () => {
  const o = await owner();
  const get = (key: string) => o.get("/files/download-url?key=" + encodeURIComponent(key));
  assert.match(ok(await get(`documents/${o.org}/x.pdf`)).url, /token=down$/);
  for (const k of [`documents/${crypto.randomUUID()}/x.pdf`, `documents/${o.org}/../x.pdf`, `other/${o.org}/x.pdf`, ""]) fails(await get(k), 404, "NOT_FOUND");
});
test("the operator edits plans and an organization's plan; nobody else can", async () => {
  const op = await operator(), o = await owner();
  const plans = ok(await op.get("/ops/plans"));
  assert.deepEqual(plans.map((p: any) => p.code), ["FREE", "BASIC", "PRO", "PREMIUM"]);
  assert.deepEqual([plans[1].pricePerFlat, plans[1].maxFlats, plans[2].maxFlats, plans[0].features], [9, 150, null, []]);
  const basic = { name: "Basic", pricePerFlat: 9, maxFlats: 150, monthlyMessages: 500, features: plans[1].features };
  ok(await op.put("/ops/plans/BASIC", { ...basic, features: ["REPORTS"], pricePerFlat: 9.5 }), 204);
  assert.deepEqual(ok(await op.get("/ops/plans"))[1].features, ["REPORTS"]);
  ok(await op.put("/ops/plans/BASIC", basic), 204);
  fails(await op.put("/ops/plans/BASIC", { ...basic, features: ["MAGIC"] }), 400, "VALIDATION_FAILED", "features");
  fails(await op.put("/ops/plans/GOLD", basic), 404, "NOT_FOUND");
  ok(await op.put(`/ops/organizations/${o.org}/plan`, { planCode: "BASIC", validTill: "2027-01-31" }), 204);
  assert.equal(ok(await o.get("/me")).organization.plan, "BASIC");
  ok(await op.put(`/ops/organizations/${o.org}/plan`, { planCode: "FREE", validTill: "2027-01-31" }), 204);
  assert.equal((await db`select plan_valid_till from organizations where id = ${o.org}`)[0].planValidTill, null);
  fails(await op.put(`/ops/organizations/${crypto.randomUUID()}/plan`, { planCode: "FREE" }), 404, "NOT_FOUND");
  fails(await o.put(`/ops/organizations/${o.org}/plan`, { planCode: "PREMIUM" }), 403, "FORBIDDEN");
  fails(await o.get("/ops/plans"), 403, "FORBIDDEN");
});
void files;
