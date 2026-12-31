// Port of resident/ResidentController, ResidentService, ResidentAdminController (P2-RES, P2-RBL, P2-RCM, P2-RNT, P2-ADM-01..03).
// The apps read lists themselves under RLS; every write here first checks in user_flats that the flat, bill or complaint is the caller's (else 404).
import { zipSync } from "npm:fflate@0.8.4";
import type { Hono } from "npm:hono@4.13.27";
import { invoicePdf } from "./billing.ts";
import { addComment, COMMENT, complaint, COMPLAINT, createComplaint, residentClose } from "./complaint.ts";
import { today } from "./dates.ts";
import { db, refused, type Sql, tx } from "./db.ts";
import { downloadUrl } from "./files.ts";
import { admin, body, type Env, fail, forget, found, id, invalid, isUuid, none, notFound, pdfResponse, resident, type Tenant, trim } from "./http.ts";
import { addFamily, invite, normalizeName, removeFamily, requireFreeNumber, resetPassword, residentLogin, revoke } from "./invite.ts";
import { num, paise } from "./money.ts";
import { notifyUser } from "./notify.ts";
import { activeLease, addDocument, depositOfLease, reviewKyc, updateResidentProfile } from "./occupant.ts";
import { letterhead, type PaymentInfo, receiptPdf } from "./payment.ts";
import { depositOrder, duesOrder, invoiceOrder, verifyCheckout } from "./razorpay.ts";
import { bool, date, dec, email, int, maybe, need, obj, oneOf, PHONE, PHONE_MSG, PHONE_OR_BLANK, str, text, uuid } from "./valid.ts";

// --- is it the caller's? --------------------------------------------------------------------------------------
async function occupantOf(t: Tenant, flatId: string, sql: Sql = db): Promise<string> {
  return found((await sql`select occupant_id from user_flats where user_id = ${t.userId} and flat_id = ${flatId} and org_id = ${t.orgId}`)[0], "Flat").occupantId;
}
/** Same rule as the RLS policies: the row's occupant is one of the caller's. */
async function requireOwn(t: Tenant, table: "invoices" | "payments" | "leases", rowId: string) {
  const [r] = await db`select 1 from ${db(table)} where id = ${rowId} and org_id = ${t.orgId}
    and occupant_id in (select occupant_id from user_flats where user_id = ${t.userId}) ${table === "leases" ? db`and deleted_at is null` : db``}`;
  if (!r) notFound({ invoices: "Bill", payments: "Payment", leases: "Lease" }[table]);
}
async function requireComplaint(sql: Sql, t: Tenant, complaintId: string) {
  const c = await complaint(sql, t.orgId, complaintId);
  if (c.raisedBy !== t.userId && !(await sql`select 1 from user_flats where user_id = ${t.userId} and flat_id = ${c.flatId}`).length) notFound("Complaint");
}

/** What the receipt screen shows after paying: receipts, amount, reference and the balance left. */
async function receipt(t: Tenant, paid: PaymentInfo[], reference: string) {
  const [b] = await db`select coalesce(sum(total - amount_paid), 0) as due from invoices where org_id = ${t.orgId} and status in ('UNPAID','PARTIAL','OVERDUE')
    and occupant_id in (select occupant_id from user_flats where user_id = ${t.userId})`;
  const amount = num(paid.reduce((s, p) => s + paise(p.amount), 0));
  return { payments: paid, amount, method: "Online (Razorpay)", reference, newBalance: num(paise(b.due)) };
}

/** Every receipt of the caller's tenancy in this flat, as one ZIP. */
async function receiptsZip(t: Tenant, flatId: string): Promise<Response> {
  const rows = await db`select id from payments where org_id = ${t.orgId} and occupant_id = ${await occupantOf(t, flatId)} and receipt_no is not null order by paid_at`;
  if (!rows.length) notFound("Receipt");
  const head = await letterhead(t.orgId), files: Record<string, Uint8Array> = {};
  for (const r of rows) {
    const p = await receiptPdf(t.orgId, r.id, head);
    files[p.name.replace(/[^A-Za-z0-9-]/g, "_") + ".pdf"] = p.bytes;
  }
  return new Response(zipSync(files, { level: 0 }) as any, { headers: { "Content-Type": "application/zip" } }); // PDFs are compressed already
}

/** A link for a file the resident may see: own documents, complaint photos, payment screenshots, police and agreement files, the owner's UPI QR. */
async function fileUrl(t: Tenant, key: string): Promise<string> {
  const mine = db`(select occupant_id from user_flats where user_id = ${t.userId})`;
  const myComplaint = db`(c.raised_by = ${t.userId} or c.flat_id in (select flat_id from user_flats where user_id = ${t.userId}))`;
  const [f] = await db`select 1 from (
      select file_key from occupant_documents where org_id = ${t.orgId} and deleted_at is null and occupant_id in ${mine}
      union all select a.file_key from complaint_attachments a join complaints c on c.id = a.complaint_id where a.org_id = ${t.orgId} and ${myComplaint}
      union all select unnest(m.file_keys) from complaint_comments m join complaints c on c.id = m.complaint_id
        where m.org_id = ${t.orgId} and not m.internal and ${myComplaint}
      union all select file_key from payment_proofs where org_id = ${t.orgId} and occupant_id in ${mine}
      union all select unnest(array[photo_key, id_doc_key, certificate_key]) from police_verifications where org_id = ${t.orgId} and occupant_id in ${mine}
      -- ADR-044: the tenant's own uploads and the registered agreement, never the owner's documents
      union all select v #>> '{}' from rent_agreements r, jsonb_path_query(coalesce(r.tenant_part, '{}'), 'strict $.**') v
        where r.org_id = ${t.orgId} and jsonb_typeof(v) = 'string'
          and r.occupant_id in (select occupant_id from user_flats where user_id = ${t.userId} and relation = 'PRIMARY')
      union all select file_key from room_photos where org_id = ${t.orgId} and deleted_at is null and occupant_id in ${mine}
      union all select agreement_key from rent_agreements where org_id = ${t.orgId} and occupant_id in ${mine}
      union all select upi_qr_key from org_settings where org_id = ${t.orgId}
      -- P1-VOICE-01: the voice of a notice sent to one of the tenant's flats
      union all select n.voice_key from notices n join notice_targets nt on nt.notice_id = n.id
        where n.org_id = ${t.orgId} and n.deleted_at is null and nt.flat_id in (select flat_id from user_flats where user_id = ${t.userId})
    ) f where f.file_key = ${key} limit 1`;
  if (!f) notFound("File");
  return await downloadUrl(t.orgId, key);
}

// --- lease requests (P2-RNT-05, P2-ADM-02) ------------------------------------------------------------------------
const LEASE_REQUEST = obj({ flatId: need(uuid), type: need(oneOf("RENEW|VACATE")), requestedDate: need(date()), note: str({ max: 1000 }) });
const requestLeaseChange = (t: Tenant, r: ReturnType<typeof LEASE_REQUEST>) =>
  tx(t.userId, async (sql) => {
    const occupantId = await occupantOf(t, r.flatId, sql), l = await activeLease(t.orgId, r.flatId, sql);
    if (l?.occupantId !== occupantId) fail(409, "NO_ACTIVE_LEASE", "There is no active lease for this flat");
    if (r.requestedDate <= today()) invalid("Choose a date in the future", "requestedDate");
    const row = { orgId: t.orgId, leaseId: l!.id, flatId: r.flatId, requestedBy: t.userId, type: r.type, requestedDate: r.requestedDate, note: trim(r.note) };
    return (await sql`insert into lease_requests ${sql(row)} returning id`)[0].id as string;
  }).catch((e) => refused(e, "lease_requests_open_uq") ? fail(409, "REQUEST_PENDING", "You already have a request waiting for the owner") : Promise.reject(e));
/** The lease itself is changed on the flat page (renew / move-out). */
const decide = (t: Tenant, requestId: string, approve: boolean, note: string | null) =>
  tx(t.userId, async (sql) => {
    const [r] = await sql`update lease_requests set status = ${approve ? "APPROVED" : "REJECTED"}, decision_note = ${note}, decided_by = ${t.userId}, decided_at = now()
      where id = ${requestId} and org_id = ${t.orgId} and status = 'PENDING' returning requested_by, type`;
    const what = found(r, "Request").type === "RENEW" ? "Renewal" : "Notice to vacate";
    await notifyUser(sql, t.orgId, r.requestedBy, "LEASE", what + (approve ? " approved" : " rejected"), note);
  });

// --- requests ---------------------------------------------------------------------------------------------------------
const MOBILE = text({ re: PHONE, msg: PHONE_MSG }), MAYBE_MOBILE = str({ re: PHONE_OR_BLANK, msg: PHONE_MSG }), AMOUNT = obj({ amount: dec(-1e9, 1e9) });
const VERIFY = obj({ orderId: text(), paymentId: text({ re: /^\w+$/ }), signature: text() });
const PROFILE = obj({
  flatId: need(uuid),
  name: text({ max: 100 }),
  phone: MAYBE_MOBILE,
  email: email(),
  permanentAddress: str({ max: 500 }),
  occupation: str({ max: 100 }),
  membersCount: int(1, 50),
  emergencyName: str({ max: 100 }),
  emergencyPhone: MAYBE_MOBILE,
  dateOfBirth: date({ past: true }),
  gender: oneOf("M|F|T", true),
  policeStation: str({ max: 120 }),
  policeVerificationRef: str({ max: 60 }),
});
const DOCUMENT = obj({
  flatId: need(uuid),
  docType: need(oneOf("AADHAAR|PAN|PASSPORT|PHOTO|SIGNATURE|ID_PROOF|POLICE_VERIFICATION|OTHER")),
  fileKey: text({ max: 300 }),
  fileName: str({ max: 200 }),
  idLast4: str({ re: /^$|^[0-9A-Za-z]{4}$/, msg: "Enter only the last 4 characters of the number" }),
});

export function residentRoutes(app: Hono<Env>) {
  // --- signing in (ADR-050): login is public, join answers 404 NO_INVITE = "Ask your owner for an invite"
  app.post("/resident/login", async (c) => {
    const r = await body(c, obj({ phone: MOBILE, password: text({ max: 60 }) }));
    return c.json(await residentLogin(r.phone, r.password));
  });
  app.post("/resident/join", async (c) => {
    const [{ n }] = await db`select count(*) as n from user_flats where user_id = ${c.get("claims").sub}`;
    return n ? c.json({ flats: n }) : fail(404, "NO_INVITE", "Ask your owner for an invite");
  });
  app.post("/resident/family", async (c) => {
    const t = resident(c), r = await body(c, obj({ flatId: need(uuid), name: text({ max: 100 }), relation: str({ max: 40 }), phone: MOBILE }));
    return c.json(await addFamily(t, r), 201);
  });
  app.delete("/resident/family/:id", async (c) => {
    await removeFamily(resident(c), id(c));
    return none(c);
  });

  // --- complaints
  app.post("/resident/complaints", async (c) => {
    const t = resident(c), r = await body(c, obj({ flatId: need(uuid), ...COMPLAINT }));
    return c.json({
      id: await tx(t.userId, async (sql) => {
        await occupantOf(t, r.flatId, sql);
        return await createComplaint(sql, t, r);
      }),
    }, 201);
  });
  app.post("/resident/complaints/:id/comments", async (c) => {
    const t = resident(c), r = await body(c, obj(COMMENT));
    return c.json({
      id: await tx(t.userId, async (sql) => {
        await requireComplaint(sql, t, id(c));
        return await addComment(sql, t, id(c), r.body, false, r.fileKeys);
      }),
    }, 201);
  });
  app.post("/resident/complaints/:id/rate", async (c) => {
    const t = resident(c), r = await body(c, obj({ fixed: bool, rating: int(1, 5), feedback: str({ max: 1000 }) }));
    await tx(t.userId, async (sql) => {
      await requireComplaint(sql, t, id(c));
      if (r.fixed && r.rating === null) invalid("Choose 1 to 5 stars", "rating");
      await residentClose(sql, t, id(c), r.fixed, r.rating, r.feedback);
    });
    return none(c);
  });

  // --- paying online
  app.post("/resident/invoices/:id/checkout", async (c) => {
    const t = resident(c), r = await body(c, AMOUNT);
    await requireOwn(t, "invoices", id(c));
    return c.json(await invoiceOrder(t.orgId, id(c), r.amount));
  });
  app.post("/resident/invoices/:id/verify", async (c) => {
    const t = resident(c), r = await body(c, VERIFY);
    await requireOwn(t, "invoices", id(c));
    return c.json(await receipt(t, await verifyCheckout(t.orgId, r, { invoice_id: id(c) }), r.paymentId));
  });
  app.post("/resident/flats/:id/checkout", async (c) => {
    const t = resident(c), r = await body(c, AMOUNT);
    return c.json(await duesOrder(t.orgId, id(c), await occupantOf(t, id(c)), r.amount));
  });
  app.post("/resident/flats/:id/verify", async (c) => {
    const t = resident(c), r = await body(c, VERIFY), must = { occupant_id: await occupantOf(t, id(c)), flat_id: id(c) };
    return c.json(await receipt(t, await verifyCheckout(t.orgId, r, must), r.paymentId));
  });
  app.post("/resident/leases/:id/deposit/checkout", async (c) => {
    const t = resident(c);
    await requireOwn(t, "leases", id(c));
    return c.json(await depositOrder(t.orgId, id(c)));
  });
  app.post("/resident/leases/:id/deposit/verify", async (c) => {
    const t = resident(c), r = await body(c, VERIFY);
    await requireOwn(t, "leases", id(c));
    const must = { deposit_id: (await depositOfLease(t.orgId, id(c))).id, lease_id: id(c) };
    return c.json(await receipt(t, await verifyCheckout(t.orgId, r, must), r.paymentId));
  });

  // --- PDFs and files
  app.get("/resident/invoices/:id/pdf", async (c) => {
    const t = resident(c);
    await requireOwn(t, "invoices", id(c));
    return await invoicePdf(t.orgId, id(c));
  });
  app.get("/resident/payments/:id/receipt", async (c) => {
    const t = resident(c);
    await requireOwn(t, "payments", id(c));
    const r = await receiptPdf(t.orgId, id(c));
    return pdfResponse(r.bytes, r.name);
  });
  app.get("/resident/flats/:id/receipts.zip", (c) => receiptsZip(resident(c), id(c)));
  app.get("/resident/files", async (c) => c.json({ url: await fileUrl(resident(c), c.req.query("key") ?? "") }));

  // --- lease, KYC, account
  app.post("/resident/lease-requests", async (c) => {
    const t = resident(c);
    return c.json({ id: await requestLeaseChange(t, await body(c, LEASE_REQUEST)) }, 201);
  });
  app.post("/resident/documents", async (c) => {
    const t = resident(c), { flatId, ...d } = await body(c, DOCUMENT);
    return c.json({ id: await tx(t.userId, async (sql) => addDocument(sql, t, await occupantOf(t, flatId, sql), d, "PENDING")) }, 201);
  });
  app.post("/resident/profile", async (c) => {
    const t = resident(c), { flatId, ...p } = await body(c, PROFILE);
    await tx(t.userId, async (sql) => updateResidentProfile(sql, t.orgId, await occupantOf(t, flatId, sql), p));
    return none(c);
  });
  /** The "Your owner" card: the first active owner. */
  app.get("/resident/owner", async (c) => {
    const [o] = await db`select u.name, u.phone, o.name as organization from organizations o
      left join users u on u.org_id = o.id and u.role = 'OWNER_ADMIN' and u.active and u.deleted_at is null
      where o.id = ${resident(c).orgId} order by u.created_at limit 1`;
    return c.json(o);
  });
  /** Unknown or foreign notices are ignored. */
  app.post("/resident/notices/:id/read", async (c) => {
    const t = resident(c);
    await db`insert into notice_reads (notice_id, user_id, org_id) select id, ${t.userId}, org_id from notices where id = ${id(c)} and org_id = ${t.orgId} on conflict do nothing`;
    return none(c);
  });
  /** One (?id=) or all of the caller's notifications. Any signed-in user. */
  app.post("/notifications/read", async (c) => {
    const one = c.req.query("id") || null;
    if (one && !isUuid(one)) fail(400, "BAD_REQUEST", "Invalid id");
    await db`update notifications set read_at = now() where user_id = ${c.get("claims").sub} and read_at is null ${one ? db`and id = ${one}` : db``}`;
    return none(c);
  });
  /** P2-RNT-07: access ends now; personal details are anonymised after 30 days (migration 0012). */
  app.post("/resident/delete-account", async (c) => {
    const t = resident(c);
    await tx(t.userId, async (sql) => {
      await sql`delete from user_flats where user_id = ${t.userId}`;
      await sql`update users set deleted_at = now(), active = false where id = ${t.userId}`;
    });
    forget(t.userId);
    return none(c);
  });

  // --- the owner's side (P2-ADM-01..03)
  app.post("/occupants/:id/invite", async (c) => {
    const t = admin(c), PERSON = maybe(obj({ name: str({ max: 100 }), phone: str({ re: PHONE, msg: PHONE_MSG }) }));
    const r = c.req.header("content-type") ? await body(c, PERSON) : null; // the body may be left out
    return c.json(await invite(t, id(c), r?.name ?? null, r?.phone ?? null), 201);
  });
  /** The owner's forms ask before saving a tenant: 204, or 409 PHONE_IN_USE with the reason. */
  app.post("/invites/check", async (c) => {
    const t = admin(c), r = await body(c, obj({ occupantId: uuid, name: str({ max: 100 }), phone: MOBILE }));
    await requireFreeNumber(t.orgId, r.occupantId, normalizeName(r.name), r.phone);
    return none(c);
  });
  app.post("/invites/:id/password", async (c) => c.json(await resetPassword(admin(c), id(c))));
  app.post("/invites/:id/revoke", async (c) => {
    const t = admin(c);
    await tx(t.userId, (sql) => revoke(sql, t.orgId, id(c)));
    return none(c);
  });
  app.post("/lease-requests/:id/decide", async (c) => {
    const t = admin(c), r = await body(c, obj({ approve: bool, note: str({ max: 1000 }) }));
    await decide(t, id(c), r.approve, trim(r.note));
    return none(c);
  });
  app.post("/occupants/:id/kyc/review", async (c) => {
    const t = admin(c), r = await body(c, obj({ approve: bool, reason: str({ max: 300 }) }));
    await tx(t.userId, async (sql) => {
      const user = await reviewKyc(sql, t, id(c), r.approve, r.reason);
      if (!user) return;
      const title = r.approve ? "KYC approved" : "KYC rejected: " + trim(r.reason);
      await notifyUser(sql, t.orgId, user, "DOCUMENT", title, r.approve ? null : "Open your profile, fix it and save again.");
    });
    return none(c);
  });
}
