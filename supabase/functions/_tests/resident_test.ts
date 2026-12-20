// Ported from InviteRulesTests, ResidentLoginControllerTests, KycReviewControllerTests, ResidentFlowDevDbTests; plus the rules of InviteService and ResidentService.
import { unzipSync } from "npm:fflate@0.8.4";
import { assert, bill, call, client, db, fails, home, json, login, logs, net, ok, owner, type Owner, phone, resident, row, setToday, test } from "./kit.ts";
import { SUPA } from "./env.ts";
import { normalizeName, phoneConflict } from "../_shared/invite.ts";
import { removeAccount } from "../_shared/invite.ts";
import { password } from "../_shared/supabase_auth.ts";
import { tx } from "../_shared/db.ts";

setToday("2026-12-10");
/** Supabase Auth's side: its users by id. */
const auth = new Map<string, { id: string; email: string; password?: string }>();
let down = false;
net.push(async (u, r) => {
  if (!u.startsWith(SUPA + "/auth/v1/") || u.includes(".well-known")) return;
  if (down) return json({}, 500);
  const p = u.slice((SUPA + "/auth/v1").length), b = r.method === "GET" ? {} : await r.json();
  if (p === "/admin/users" && r.method === "POST") {
    const x = { id: crypto.randomUUID(), ...b };
    auth.set(x.id, x);
    await db`insert into auth.users (id, email) values (${x.id}, ${x.email})`;
    return json(x);
  }
  if (p.startsWith("/admin/users/")) {
    const x = auth.get(p.split("/")[3])!;
    return json(Object.assign(x, b));
  }
  if (p === "/token?grant_type=password") {
    const x = [...auth.values()].find((a) => a.email === b.email && a.password === b.password);
    return x ? json({ access_token: "a:" + x.id, refresh_token: "r:" + x.id }) : json({}, 400);
  }
});
const signIn = (password: string, ph: string) => call("POST", "/resident/login", { password, phone: ph });
/** Invites the home's tenant; the password to sign in with. */
const invite = async (o: Owner, occupant: string, b?: unknown): Promise<string> => ok(await o.post(`/occupants/${occupant}/invite`, b), 201).password;
const idOf = (r: { body: any }) => r.body.accessToken.slice(2) as string;

test("names ignore spaces but not capitals", () => {
  assert.equal(normalizeName("  Rahul   Sharma "), "Rahul Sharma");
  assert.notEqual(normalizeName("rahul sharma"), normalizeName("Rahul Sharma"));
  assert.equal(normalizeName(null), "");
});
test("one mobile number is one person's account", () => {
  const c = (u: any, name: string, ...open: string[]) => {
    const x = phoneConflict(u, "o1", name, open);
    return x && x.code + (x.otherName ? ":" + x.otherName : "");
  };
  const ganesh = { role: "RESIDENT", orgId: "o1", names: ["Ganesh Dhadke"] };
  assert.equal(c(null, "Rahul"), null);
  assert.equal(c(ganesh, "Ganesh Dhadke"), null);
  assert.equal(c(ganesh, "  ganesh   dhadke "), null);
  assert.equal(c(ganesh, "xcv"), "SAME_NUMBER_OTHER_PERSON:Ganesh Dhadke");
  assert.equal(c({ role: "RESIDENT", orgId: "o2", names: ["Ganesh"] }, "Ganesh"), "OTHER_OWNER");
  assert.equal(c({ role: "OWNER_ADMIN", orgId: "o1", names: [] }, "Ganesh"), "OWNER_NUMBER");
  assert.equal(c(null, "Rahul", "rahul", "Priya"), "SAME_NUMBER_OTHER_PERSON:Priya");
  assert.equal(c(null, "Rahul", "RAHUL"), null);
});

test("invite → sign in with the mobile number and password → the flat is linked; the second time is the same account", async () => {
  const o = await owner(), p = phone(), h = await home(o, { phone: p });
  const i = ok(await o.post(`/occupants/${h.occupant}/invite`, { name: " Priya  Shah " }), 201);
  assert.equal(i.appUrl, "https://flatapp-resident.vercel.app");
  const l = (await logs(o.org))[0];
  assert.match(l.body, new RegExp(`^Hello Priya Shah, you are invited to the resident app for flat .* Login ID: ${p.slice(3)}\\. Ask the person who invited you for the password\\.$`));
  assert.match(i.password, /^[A-HJKMNP-Z]{4}[2-9]{4}$/);
  assert.deepEqual([i.loginId, l.body.includes(i.password)], [p.slice(3), false]); // never in a message log
  assert.doesNotMatch((await row(db`select pin_hash from resident_invite_pins where invite_id = ${i.id}`)).pinHash, new RegExp(i.password));
  const a = ok(await signIn(` ${i.password.toLowerCase()} `, p)), sub = a.accessToken.slice(2);
  assert.equal(a.refreshToken, "r:" + sub);
  assert.equal(auth.get(sub)!.password, password(sub));
  assert.deepEqual(await row(db`select role, org_id, name, phone from users where id = ${sub}`), { role: "RESIDENT", orgId: o.org, name: "Priya Shah", phone: p });
  assert.equal((await row(db`select user_id from occupants where id = ${h.occupant}`)).userId, sub);
  const r = await client({ sub });
  assert.deepEqual(ok(await r.post("/resident/join")), { flats: 1 });
  assert.equal(idOf(await signIn(i.password, p)), sub);
  // a new password: the old one stops, the account and its flat stay
  const again = ok(await o.post(`/invites/${i.id}/password`));
  assert.deepEqual([again.id, again.loginId, again.appUrl], [i.id, p.slice(3), i.appUrl]);
  fails(await signIn(i.password, p), 401, "WRONG_LOGIN");
  assert.equal(idOf(await signIn(again.password, p)), sub);
  assert.deepEqual(ok(await r.post("/resident/join")), { flats: 1 });
  fails(await (await owner()).post(`/invites/${i.id}/password`), 404, "NOT_FOUND");
  fails(await r.post(`/invites/${i.id}/password`), 403, "FORBIDDEN");
  ok(await o.post(`/invites/${i.id}/revoke`), 204);
  fails(await o.post(`/invites/${i.id}/password`), 404, "NOT_FOUND");
  fails(await o.post(`/invites/${i.id}/revoke`), 404, "NOT_FOUND");
  fails(await signIn(again.password, p), 401, "WRONG_LOGIN");
  fails(await r.post("/resident/join"), 404, "NO_INVITE");
});
test("every wrong answer is the same; five in a row lock the number for 15 minutes", async () => {
  const o = await owner(), p = phone(), h = await home(o, { phone: p });
  fails(await signIn("KMPT2345", p), 401, "WRONG_LOGIN"); // not invited
  const pw = await invite(o, h.occupant); // no body: the occupant's own name and number
  const messages = new Set<string>();
  for (const [a, b] of [["Ravi Kumar", p], ["x", p], [pw, "+919999999999"], [pw.slice(0, 7), p]]) messages.add(fails(await signIn(a, b), 401, "WRONG_LOGIN").message);
  assert.equal(messages.size, 1);
  ok(await signIn(pw, p)); // a right answer starts the count again
  for (let i = 0; i < 5; i++) fails(await signIn("x", p), 401, "WRONG_LOGIN");
  fails(await signIn(pw, p), 429, "TOO_MANY_TRIES");
  await db`update resident_invites set locked_until = now() - interval '1 minute' where phone = ${p}`;
  ok(await signIn(pw, p));
  for (const b of [{ password: pw }, { password: pw, phone: "98765" }, { password: "", phone: p }, { name: "Ravi Kumar", phone: p }]) {
    fails(await call("POST", "/resident/login", b), 400, "VALIDATION_FAILED");
  }
});
test("two flats with one owner: either password opens both; an invite without a password opens nothing", async () => {
  const o = await owner(), p = phone(), a = await home(o, { phone: p }), b = await home(o, { phone: p });
  const one = await invite(o, a.occupant), two = await invite(o, b.occupant);
  const sub = idOf(await signIn(two, p));
  assert.equal((await db`select 1 from user_flats where user_id = ${sub}`).length, 2);
  assert.equal(idOf(await signIn(one, p)), sub);
  const q = phone(), c = await home(o, { phone: q, name: "Old Invite" });
  await db`insert into resident_invites ${db({ orgId: o.org, occupantId: c.occupant, flatId: c.flat, name: "Old Invite", phone: q })}`;
  fails(await signIn("Old Invite", q), 401, "WRONG_LOGIN");
});
test("when Supabase Auth is down nothing is half done and the next try works", async () => {
  const o = await owner(), p = phone(), h = await home(o, { phone: p });
  const pw = await invite(o, h.occupant);
  down = true;
  try {
    fails(await signIn(pw, p), 502, "AUTH_ERROR");
  } finally {
    down = false;
  }
  ok(await signIn(pw, p));
});
test("a number in use by someone else is refused before anything is saved", async () => {
  const o = await owner(), p = phone(), h = await home(o, { phone: p }), other = await owner(), h2 = await home(o, { name: "Meena", phone: phone() });
  ok(await o.post("/invites/check", { name: "Ravi Kumar", phone: p }), 204);
  ok(await signIn(await invite(o, h.occupant), p));
  assert.match(fails(await o.post("/invites/check", { name: "Meena", phone: p }), 409, "PHONE_IN_USE", "phone").message, /Ravi Kumar/);
  fails(await o.post(`/occupants/${h2.occupant}/invite`, { phone: p }), 409, "PHONE_IN_USE", "phone");
  fails(await other.post("/invites/check", { name: "Ravi Kumar", phone: p }), 409, "PHONE_IN_USE");
  const ownerPhone = (await row(db`select phone from users where id = ${o.id}`)).phone;
  fails(await o.post("/invites/check", { name: "Ravi Kumar", phone: ownerPhone }), 409, "PHONE_IN_USE");
  // an invite from before this rule must never open another person's account
  const old = await row(db`insert into resident_invites ${db({ orgId: o.org, occupantId: h2.occupant, flatId: h2.flat, name: "Meena", phone: p })} returning id`);
  fails(await signIn(ok(await o.post(`/invites/${old.id}/password`)).password, p), 401, "WRONG_LOGIN");
  fails(await other.post(`/occupants/${h.occupant}/invite`), 404, "NOT_FOUND");
  await db`update occupants set phone = null where id = ${h2.occupant}`;
  fails(await o.post(`/occupants/${h2.occupant}/invite`), 400, "CONTACT_REQUIRED", "phone");
});
test("family members: only the main tenant adds and removes them", async () => {
  const o = await owner(), h = await home(o, { phone: phone() }), r = await resident(o, h), p = phone();
  const i = ok(await r.post("/resident/family", { flatId: h.flat, name: "Sita Kumar", relation: "Spouse", phone: p }), 201);
  const f = await client({ sub: idOf(await signIn(i.password, p)) });
  assert.deepEqual(ok(await f.post("/resident/join")), { flats: 1 });
  assert.equal((await row(db`select user_id from occupants where id = ${h.occupant}`)).userId, r.id); // still the main tenant
  fails(await f.post("/resident/family", { flatId: h.flat, name: "X", phone: phone() }), 403, "PRIMARY_ONLY");
  fails(await f.del("/resident/family/" + i.id), 403, "PRIMARY_ONLY");
  ok(await r.del("/resident/family/" + i.id), 204);
  fails(await f.post("/resident/join"), 404, "NO_INVITE");
  fails(await r.del("/resident/family/" + i.id), 404, "NOT_FOUND");
});
test("the operator's account removal frees the number; an owner's account is refused", async () => {
  const o = await owner(), p = phone(), h = await home(o, { phone: p });
  const sub = idOf(await signIn(await invite(o, h.occupant), p));
  await tx(null, (sql) => removeAccount(sql, sub, "asked"));
  assert.equal((await row(db`select active, status_reason from users where id = ${sub}`)).active, false);
  fails(await (await client({ sub })).post("/resident/join"), 403, "ACCOUNT_DISABLED");
  await assert.rejects(tx(null, (sql) => removeAccount(sql, o.id, "x")), { code: "NOT_A_RESIDENT" });
  assert.notEqual(idOf(await signIn(await invite(o, h.occupant, { name: "Someone Else" }), p)), sub);
});

test("complaints: raise, chat, rate; another flat or complaint is 404", async () => {
  const o = await owner(), h = await home(o), r = await resident(o, h), other = await home(o), s = await resident(o, other);
  const C = { flatId: h.flat, category: "PLUMBING", title: " Tap leaks ", description: "", preferredVisit: "Sat 10-12", photoKeys: [`complaints/${o.org}/a.jpg`] };
  fails(await r.post("/resident/complaints", { ...C, flatId: other.flat }), 404, "NOT_FOUND");
  fails(await r.post("/resident/complaints", { ...C, photoKeys: ["complaints/x/a.jpg"] }), 400, "INVALID_FILE_KEY", "photoKeys");
  const id = ok(await r.post("/resident/complaints", C), 201).id;
  assert.deepEqual(await row(db`select title, description, priority, status, raised_by from complaints where id = ${id}`),
    { title: "Tap leaks", description: null, priority: "MEDIUM", status: "OPEN", raisedBy: r.id });
  ok(await r.post(`/resident/complaints/${id}/comments`, { body: "Still leaking" }), 201);
  fails(await s.post(`/resident/complaints/${id}/comments`, { body: "x" }), 404, "NOT_FOUND");
  fails(await r.post(`/resident/complaints/${id}/rate`, { fixed: true, rating: 5 }), 409, "NOT_RESOLVED");
  ok(await o.post(`/complaints/${id}/status`, { status: "RESOLVED" }), 204);
  fails(await r.post(`/resident/complaints/${id}/rate`, { fixed: true }), 400, "VALIDATION_FAILED", "rating");
  ok(await r.post(`/resident/complaints/${id}/rate`, { fixed: false, feedback: "Again" }), 204);
  ok(await o.post(`/complaints/${id}/status`, { status: "RESOLVED" }), 204);
  ok(await r.post(`/resident/complaints/${id}/rate`, { fixed: true, rating: 4, feedback: " ok " }), 204);
  assert.deepEqual(await row(db`select status, rating, feedback from complaints where id = ${id}`), { status: "CLOSED", rating: 4, feedback: "ok" });
  assert.deepEqual((await db`select body, internal from complaint_comments where complaint_id = ${id} order by created_at`).map((x) => x.body + (x.internal ? "*" : "")),
    ["Still leaking", "Status: RESOLVED*", "Not fixed: Again", "Status: RESOLVED*", "Rated 4/5: ok"]);
});
test("one lease request at a time; the owner decides and the tenant is told", async () => {
  const o = await owner(), h = await home(o), r = await resident(o, h), Q = { flatId: h.flat, type: "RENEW", requestedDate: "2027-12-01", note: " 11 more months " };
  fails(await r.post("/resident/lease-requests", { ...Q, requestedDate: "2026-12-10" }), 400, "VALIDATION_FAILED", "requestedDate");
  const both = await Promise.all([r.post("/resident/lease-requests", Q), r.post("/resident/lease-requests", { ...Q, type: "VACATE" })]);
  assert.deepEqual(both.map((x) => x.status).sort(), [201, 409]);
  fails(both.find((x) => x.status === 409)!, 409, "REQUEST_PENDING");
  const id = both.find((x) => x.status === 201)!.body.id;
  fails(await (await owner()).post(`/lease-requests/${id}/decide`, { approve: true }), 404, "NOT_FOUND");
  fails(await r.post(`/lease-requests/${id}/decide`, { approve: true }), 403, "FORBIDDEN");
  ok(await o.post(`/lease-requests/${id}/decide`, { approve: true, note: "OK" }), 204);
  fails(await o.post(`/lease-requests/${id}/decide`, { approve: false }), 404, "NOT_FOUND");
  const n = await row(db`select title, body from notifications where user_id = ${r.id} and type = 'LEASE'`);
  assert.deepEqual([/ approved$/.test(n.title), n.body], [true, "OK"]);
  ok(await r.post("/notifications/read"), 204);
  assert.equal((await db`select 1 from notifications where user_id = ${r.id} and read_at is null`).length, 0);
});
test("KYC: own details and four documents; the owner decides once and the tenant is told", async () => {
  const o = await owner(), h = await home(o), r = await resident(o, h);
  const P = { flatId: h.flat, name: "Priya Shah", phone: "+919812345678", email: "", permanentAddress: "12 MG Road", occupation: "Engineer", membersCount: 2,
    emergencyName: "Ravi", emergencyPhone: "+919876543210", dateOfBirth: "1994-03-02", gender: "F", policeStation: "", policeVerificationRef: "" };
  fails(await r.post("/resident/profile", { ...P, membersCount: 0 }), 400, "VALIDATION_FAILED", "membersCount");
  ok(await r.post("/resident/profile", P), 204);
  const D = (docType: string, n = "a") => ({ flatId: h.flat, docType, fileKey: `documents/${o.org}/${docType}${n}.pdf`, idLast4: docType === "AADHAAR" ? "1234" : "" });
  fails(await r.post("/resident/documents", { ...D("AADHAAR"), idLast4: "123456789012" }), 400, "VALIDATION_FAILED", "idLast4");
  fails(await o.post(`/occupants/${h.occupant}/kyc/review`, { approve: true }), 409, "KYC_NOT_SUBMITTED");
  for (const d of ["AADHAAR", "PAN", "PHOTO", "SIGNATURE"]) ok(await r.post("/resident/documents", D(d)), 201);
  fails(await r.post(`/occupants/${h.occupant}/kyc/review`, { approve: true }), 403, "FORBIDDEN");
  fails(await o.post(`/occupants/${h.occupant}/kyc/review`, { approve: false, reason: "x".repeat(301) }), 400, "VALIDATION_FAILED", "reason");
  ok(await o.post(`/occupants/${h.occupant}/kyc/review`, { approve: false, reason: " Photo is dark " }), 204);
  assert.equal((await row(db`select title from notifications where user_id = ${r.id} and type = 'DOCUMENT'`)).title, "KYC rejected: Photo is dark");
  ok(await r.post("/resident/documents", D("PHOTO", "b")), 201);
  ok(await o.post(`/occupants/${h.occupant}/kyc/review`, { approve: true }), 204);
  assert.equal((await row(db`select kyc_status from occupants where id = ${h.occupant}`)).kycStatus, "APPROVED");
});
test("files: only what the tenant may see", async () => {
  const o = await owner(), h = await home(o), r = await resident(o, h), other = await home(o), k = (n: string) => `documents/${o.org}/${n}.pdf`;
  ok(await o.post(`/occupants/${h.occupant}/documents`, { docType: "AGREEMENT", fileKey: k("mine") }), 201);
  ok(await o.post(`/occupants/${other.occupant}/documents`, { docType: "AGREEMENT", fileKey: k("theirs") }), 201);
  await db`update org_settings set upi_qr_key = ${`qr/${o.org}/q.png`} where org_id = ${o.org}`;
  const get = (key: string) => r.get("/resident/files?key=" + encodeURIComponent(key));
  assert.match(ok(await get(k("mine"))).url, /token=down/);
  assert.match(ok(await get(`qr/${o.org}/q.png`)).url, /token=down/);
  fails(await get(k("theirs")), 404, "NOT_FOUND");
  fails(await get(""), 404, "NOT_FOUND");
  const c = ok(await o.post("/complaints", { flatId: h.flat, category: "OTHER", title: "x" }), 201).id, note = (n: string) => `complaints/${o.org}/${n}.jpg`;
  ok(await o.post(`/complaints/${c}/comments`, { body: "for staff", internal: true, fileKeys: [note("in")] }), 201);
  ok(await o.post(`/complaints/${c}/comments`, { body: "hello", internal: false, fileKeys: [note("out")] }), 201);
  ok(await get(note("out")));
  fails(await get(note("in")), 404, "NOT_FOUND");
});
test("bills, receipts and all receipts as one ZIP; another tenant's are 404", async () => {
  const o = await owner(), h = await home(o), r = await resident(o, h), b = await bill(h.flat), s = await resident(o, await home(o));
  fails(await r.get(`/resident/flats/${h.flat}/receipts.zip`), 404, "NOT_FOUND");
  const p = ok(await o.post("/payments", { invoiceId: b.id, amount: 5000, mode: "CASH" }), 201);
  ok(await o.post(`/leases/${h.lease}/deposit-payments`, { amount: 100, mode: "CASH" }), 201);
  for (const u of [`/resident/invoices/${b.id}/pdf`, `/resident/payments/${p.id}/receipt`]) {
    const x = await r.get(u);
    assert.deepEqual([x.status, x.headers.get("content-type")], [200, "application/pdf"]);
    fails(await s.get(u), 404, "NOT_FOUND");
  }
  const z = await r.get(`/resident/flats/${h.flat}/receipts.zip`);
  assert.equal(z.headers.get("content-type"), "application/zip");
  assert.deepEqual(Object.keys(unzipSync(z.bytes)).sort(), ["RCP_2026-27_0001.pdf", "RCP_2026-27_0002.pdf"]);
  fails(await s.get(`/resident/flats/${h.flat}/receipts.zip`), 404, "NOT_FOUND");
});
test("owner card, read notices, delete account", async () => {
  const o = await owner("Asha Homes"), h = await home(o), r = await resident(o, h), other = await owner();
  const me = ok(await r.get("/resident/owner"));
  assert.deepEqual([me.name, me.organization, me.phone.startsWith("+91")], ["Asha Patil", "Asha Homes", true]);
  const N = { title: "T", body: "B", audience: "ALL", channels: [] }, mine = ok(await o.post("/notices", N), 201).id, theirs = ok(await other.post("/notices", N), 201).id;
  for (const n of [mine, mine, theirs]) ok(await r.post(`/resident/notices/${n}/read`), 204);
  assert.deepEqual((await db`select notice_id from notice_reads where user_id = ${r.id}`).map((x) => x.noticeId), [mine]);
  fails(await o.post("/resident/delete-account"), 403, "FORBIDDEN");
  ok(await r.post("/resident/delete-account"), 204);
  assert.deepEqual(await row(db`select active, (select count(*) from user_flats where user_id = users.id) as flats from users where id = ${r.id}`), { active: false, flats: 0 });
  fails(await r.get("/resident/owner"), 403, "ACCOUNT_DISABLED");
  fails(await (await client(await login())).get("/resident/owner"), 403, "NOT_ONBOARDED");
});
