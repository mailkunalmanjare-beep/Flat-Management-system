// P1-CTK-01 caretaker login: takes cash, reads meters, sees complaints; nothing else. The owner sees who took each payment.
import { assert, bill, call, client, db, fails, flat, home, json, logs, net, ok, owner, type Owner, phone, resident, row, setToday, test, token } from "./kit.ts";
import { SUPA } from "./env.ts";
import { app } from "../api/app.ts";

setToday("2026-12-10");
const auth = new Map<string, any>();
net.push(async (u, r) => {
  if (!u.startsWith(SUPA + "/auth/v1/") || u.includes(".well-known")) return;
  const p = u.slice((SUPA + "/auth/v1").length), b = r.method === "GET" ? {} : await r.json();
  if (p === "/admin/users") {
    const x = { id: crypto.randomUUID(), ...b };
    auth.set(x.id, x);
    await db`insert into auth.users (id, email) values (${x.id}, ${x.email})`;
    return json(x);
  }
  if (p.startsWith("/admin/users/")) return json(Object.assign(auth.get(p.split("/")[3]), b));
  const x = [...auth.values()].find((a) => a.email === b.email && a.password === b.password);
  return x ? json({ access_token: "a:" + x.id, refresh_token: "r:" + x.id }) : json({}, 400);
});
const enter = (ph: string, password: string) => call("POST", "/caretaker/login", { phone: ph, password });
async function hire(o: Owner, propertyIds: string[] | null = null) {
  const ph = phone(), r = ok(await o.post("/caretakers", { name: " Raju  Pawar ", phone: ph, propertyIds }), 201);
  return { ...await client({ sub: r.id }), phone: ph, password: r.password as string };
}

test("the owner adds a caretaker, who signs in with mobile number and password", async () => {
  const o = await owner(), k = await hire(o);
  assert.match(k.password, /^[A-Z]{4}\d{4}$/);
  fails(await enter(k.phone, "WRONG222"), 401, "WRONG_LOGIN");
  fails(await enter(phone(), k.password), 401, "WRONG_LOGIN");
  assert.equal(ok(await enter(k.phone, k.password.toLowerCase())).refreshToken, "r:" + k.id);
  const me = ok(await k.get("/me"));
  assert.deepEqual([me.role, me.name, me.onboarded], ["CARETAKER", "Raju Pawar", true]);
  const [x] = ok(await o.get("/caretakers"));
  assert.deepEqual([x.name, x.phone, x.propertyIds, x.collected, !!x.lastLoginAt, "pinHash" in x], ["Raju Pawar", k.phone, null, 0, true, false]);
  assert.deepEqual(ok(await (await owner()).get("/caretakers")), []);
});
test("five wrong passwords lock the login; a new password opens it and the old one stops", async () => {
  const o = await owner(), k = await hire(o);
  for (let i = 0; i < 5; i++) fails(await enter(k.phone, "WRONG222"), 401, "WRONG_LOGIN");
  fails(await enter(k.phone, k.password), 429, "TOO_MANY_TRIES");
  const p = ok(await o.post(`/caretakers/${k.id}/password`)).password;
  fails(await enter(k.phone, k.password), 401, "WRONG_LOGIN");
  ok(await enter(k.phone, p));
});
test("one number is one person", async () => {
  const o = await owner(), k = await hire(o), h = await home(o), add = (ph: string) => o.post("/caretakers", { name: "X", phone: ph });
  fails(await add(k.phone), 409, "PHONE_IN_USE", "phone");
  const ph = phone();
  ok(await o.post(`/occupants/${h.occupant}/invite`, { phone: ph }), 201);
  fails(await add(ph), 409, "PHONE_IN_USE", "phone");
  fails(await o.post("/invites/check", { name: "Y", phone: k.phone }), 409, "PHONE_IN_USE", "phone");
  fails(await o.post("/caretakers", { name: "X", phone: phone(), propertyIds: [crypto.randomUUID()] }), 404, "NOT_FOUND");
});
test("removed: the login stops at once, the payments keep the name, the number is free again", async () => {
  const o = await owner(), h = await home(o), k = await hire(o);
  ok(await k.post("/caretaker/payments", { flatId: h.flat, amount: 100 }), 201);
  fails(await (await owner()).del(`/caretakers/${k.id}`), 404, "NOT_FOUND");
  ok(await o.del(`/caretakers/${k.id}`), 204);
  fails(await k.get("/caretaker/home"), 403, "ACCOUNT_DISABLED");
  fails(await enter(k.phone, k.password), 401, "WRONG_LOGIN");
  assert.equal(auth.get(k.id).ban_duration, "876000h");
  assert.deepEqual(ok(await o.get("/caretakers")), []);
  assert.equal((await row(db`select u.name from payments p join users u on u.id = p.created_by where p.flat_id = ${h.flat}`)).name, "Raju Pawar");
  ok(await o.post("/caretakers", { name: "Raju", phone: k.phone }), 201);
});
test("a caretaker is refused by every other endpoint, and nobody else enters theirs", async () => {
  const o = await owner(), h = await home(o), k = await hire(o), r = await resident(o, h), some = crypto.randomUUID();
  // free: open to every login, and gives nothing of the organization
  const mine = /^\/api\/v1\/caretaker\//, free = /\/(me|onboarding|kyc\/aadhaar-qr|speech\/text|resident\/join|files\/upload-url|notifications\/read|announcements\/:id\/dismiss|flats\/import-template|resident\/login)$/;
  let tried = 0;
  for (const x of app.routes as { method: string; path: string }[]) {
    if (x.method === "ALL" || !x.path.startsWith("/api/v1/") || free.test(x.path)) continue;
    const path = x.path.slice(7).replace(/:\w+/g, some);
    if (mine.test(x.path)) {
      if (x.path.endsWith("/login")) continue;
      for (const c of [o, r]) assert.equal((await call(x.method, path, x.method === "GET" ? undefined : {}, { authorization: "Bearer " + await tokenOf(c) })).status, 403, path);
    } else {
      const s = await call(x.method, path, x.method === "GET" ? undefined : {}, { authorization: "Bearer " + await tokenOf(k) });
      assert.equal(s.status, 403, `${x.method} ${x.path} → ${s.status}`);
      tried++;
    }
  }
  assert.ok(tried > 80, String(tried));
});
const tokenOf = (c: { login: any }) => token(c.login);

test("cash: the due bills are shown, one receipt, the tenant gets the SMS, the owner sees who took it", async () => {
  const o = await owner(), h = await home(o), k = await hire(o), b = await bill(h.flat);
  let d = ok(await k.get("/caretaker/home"));
  assert.deepEqual(d.flats.map((f: any) => [f.id, f.tenant, f.due, f.bills.length, f.language]), [[h.flat, "Ravi Kumar", 15000, 1, "en"]]);
  assert.ok(!/monthly|"rent"|deposit|income|expense|collected/.test(JSON.stringify(d)), "no rent, deposit or income in the answer");
  const key = { "Idempotency-Key": "k1" }, r = await Promise.all([1, 2].map(() => k.post("/caretaker/payments", { flatId: h.flat, amount: 5000 }, key)));
  assert.equal(new Set(r.map((x) => ok(x, 201).id)).size, 1);
  const p = r[0].body;
  assert.deepEqual([p.amount, p.mode, p.receiptNo, p.left], [5000, "CASH", "RCP/2026-27/0001", 10000]);
  assert.match((await logs(o.org))[0].body, /5,000/);
  d = ok(await k.get("/caretaker/home"));
  assert.deepEqual([d.flats[0].due, d.today, d.payments.map((x: any) => [x.amount, x.receiptNo])], [10000, { amount: 5000, count: 1 }, [[5000, "RCP/2026-27/0001"]]]);
  assert.equal((await k.get(`/caretaker/payments/${p.id}/receipt`)).status, 200);
  assert.equal((await row(db`select created_by from payments where invoice_id = ${b.id}`)).createdBy, k.id);
  assert.equal(ok(await o.get("/caretakers"))[0].collected, 5000);
  ok(await o.post(`/payments/${p.id}/reverse`, { reason: "counted wrong" }), 201);
  assert.deepEqual([ok(await o.get("/caretakers"))[0].collected, ok(await k.get("/caretaker/home")).today.amount], [0, 0]);
  const other = ok(await o.post("/payments", { invoiceId: b.id, amount: 100, mode: "CASH" }), 201);
  fails(await k.get(`/caretaker/payments/${other.id}/receipt`), 404, "NOT_FOUND");
});
test("cash for two bills together is one receipt; more than is due is refused", async () => {
  const o = await owner(), h = await home(o), k = await hire(o), pay = (amount: number) => k.post("/caretaker/payments", { flatId: h.flat, amount });
  ok(await o.post("/invoices/generate", { period: "2027-01" }));
  fails(await pay(30001), 400, "AMOUNT_EXCEEDS_DUE", "amount");
  fails(await pay(0), 400, "VALIDATION_FAILED", "amount");
  assert.equal(ok(await pay(30000), 201).left, 0);
  assert.equal((await db`select 1 from payments where flat_id = ${h.flat} and receipt_no is not null`).length, 1);
  assert.equal((await db`select 1 from invoices where flat_id = ${h.flat} and status = 'PAID'`).length, 2);
  fails(await pay(1), 400, "AMOUNT_EXCEEDS_DUE", "amount");
  fails(await k.post("/caretaker/payments", { flatId: (await flat(o)).id, amount: 1 }), 409, "LEASE_NOT_ACTIVE");
});
test("a caretaker of one building sees and does nothing in the others", async () => {
  const o = await owner(), a = await home(o), b = await home(o, { phone: "+919812300002" }), k = await hire(o, [a.propertyId]);
  ok(await o.post("/complaints", { flatId: b.flat, category: "PLUMBING", title: "Not theirs" }), 201);
  const d = ok(await k.get("/caretaker/home"));
  assert.deepEqual([d.flats.map((f: any) => f.id), d.complaints], [[a.flat], []]);
  fails(await k.post("/caretaker/payments", { flatId: b.flat, amount: 1 }), 404, "NOT_FOUND");
  fails(await k.post("/caretaker/meter-readings", { flatId: b.flat, reading: 1 }), 404, "NOT_FOUND");
  ok(await o.put(`/caretakers/${k.id}`, { name: "Raju", propertyIds: null }), 204);
  assert.equal(ok(await k.get("/caretaker/home")).flats.length, 2);
});
test("meter: the bill is made with the owner's price; a lower number or a missing price is explained", async () => {
  const o = await owner(), h = await home(o), k = await hire(o), read = (reading: number) => k.post("/caretaker/meter-readings", { flatId: h.flat, reading });
  assert.equal(ok(await read(100), 201).invoiceId, null);
  assert.match(fails(await read(150), 409, "NO_RATE").message, /owner/);
  ok(await o.put("/settings/electricity-rate", { rate: 10 }), 204);
  assert.match(fails(await read(90), 400, "READING_TOO_LOW", "reading").message, /owner/);
  const m = ok(await read(150), 201);
  assert.deepEqual([m.units, m.amount], [50, 500]);
  const f = ok(await k.get("/caretaker/home")).flats[0];
  assert.deepEqual([f.lastReading, f.lastReadOn, f.lastUnits, f.readThisMonth, f.due], [150, "2026-12-10", 50, true, 15500]);
  assert.equal((await db`select 1 from meter_readings where created_by = ${k.id}`).length, 2);
});
test("complaints: open ones with the tenant's words and photos, never another file", async () => {
  const o = await owner(), h = await home(o), k = await hire(o), key = `complaints/${o.org}/a.jpg`;
  const c = ok(await o.post("/complaints", { flatId: h.flat, category: "PLUMBING", title: "Tap leaks", description: "Since morning", priority: "HIGH", photoKeys: [key] }), 201);
  const d = ok(await k.get("/caretaker/home")).complaints;
  assert.deepEqual([d.length, d[0].title, d[0].description, d[0].status, d[0].fileKeys], [1, "Tap leaks", "Since morning", "OPEN", [key]]);
  assert.match(ok(await k.get("/caretaker/files?key=" + key)).url, /a\.jpg/);
  fails(await k.get(`/caretaker/files?key=documents/${o.org}/x.jpg`), 404, "NOT_FOUND");
  ok(await o.post(`/complaints/${c.id}/status`, { status: "CLOSED" }), 204);
  assert.deepEqual(ok(await k.get("/caretaker/home")).complaints, []);
});
