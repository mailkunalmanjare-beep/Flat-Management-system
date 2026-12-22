// Port of complaint/ (P1-CMP-01..04, P2-RCM-01..03). Staff notes are complaint_comments with internal = true; the chat with the
// resident is the same table with internal = false. Residents are told about changes by database triggers.
import type { Hono } from "npm:hono@4.13.27";
import { clock } from "./dates.ts";
import { type Sql, tx } from "./db.ts";
import { admin, body, type Env, fail, found, id, invalid, none, type Tenant, trim } from "./http.ts";
import { flatInfo, requireProperty } from "./property.ts";
import { bool, list, need, obj, oneOf, str, text, uuid } from "./valid.ts";

/** P1-CMP-02 */
export const FLOW: Record<string, string[]> = {
  OPEN: ["IN_PROGRESS", "RESOLVED", "CLOSED"],
  IN_PROGRESS: ["RESOLVED"],
  RESOLVED: ["CLOSED", "REOPENED"],
  REOPENED: ["IN_PROGRESS", "RESOLVED"],
  CLOSED: [],
};
const CATEGORY = need(oneOf("PLUMBING|ELECTRICAL|CARPENTRY|CLEANING|SECURITY|LIFT|PAINTING|APPLIANCE|OTHER")), PRIORITY = oneOf("LOW|MEDIUM|HIGH|URGENT");
const KEYS = list(text({ max: 300 }), 0, 5);
/** What owner and resident both send. */
export const COMPLAINT = { category: CATEGORY, title: text({ max: 120 }), description: str({ max: 2000 }), preferredVisit: str({ max: 120 }), photoKeys: list(text({ max: 300 }), 0, 6) }; // 5 photos + a voice note
export const COMMENT = { body: text({ max: 2000 }), fileKeys: KEYS };

type NewComplaint = {
  flatId: string | null;
  propertyId?: string | null;
  category: string;
  priority?: string | null;
  title: string;
  description: string | null;
  preferredVisit: string | null;
  photoKeys: string[] | null;
};
const checkKeys = (t: Tenant, keys: string[] | null) => {
  if (keys?.some((k) => !k.startsWith(`complaints/${t.orgId}/`) || k.includes(".."))) fail(400, "INVALID_FILE_KEY", "Upload the photo again", "photoKeys");
  return keys ?? [];
};
export async function createComplaint(sql: Sql, t: Tenant, r: NewComplaint): Promise<string> {
  const propertyId = r.flatId ? (await flatInfo(t.orgId, r.flatId, sql)).propertyId : r.propertyId ?? invalid("Choose a flat or a property", "propertyId");
  if (!r.flatId) await requireProperty(t.orgId, propertyId, sql);
  const row = { orgId: t.orgId, propertyId, flatId: r.flatId, raisedBy: t.userId, category: r.category, priority: r.priority ?? "MEDIUM", title: r.title.trim() };
  const [c] = await sql`insert into complaints ${sql({ ...row, description: trim(r.description), preferredVisit: r.preferredVisit })} returning id`;
  for (const fileKey of checkKeys(t, r.photoKeys)) await sql`insert into complaint_attachments ${sql({ orgId: t.orgId, complaintId: c.id, fileKey })}`;
  return c.id;
}
export async function complaint(sql: Sql, orgId: string, complaintId: string) {
  return found((await sql`select id, flat_id, raised_by, status from complaints where id = ${complaintId} and org_id = ${orgId} and deleted_at is null for update`)[0], "Complaint");
}
type Note = { internal: boolean; statusChange?: string | null; fileKeys?: string[] };
/** The thread is shown by time, so the time is taken per note, not per transaction. */
async function note(sql: Sql, t: Tenant, complaintId: string, body: string, n: Note): Promise<string> {
  const row = { orgId: t.orgId, complaintId, authorId: t.userId, body, internal: n.internal, statusChange: n.statusChange ?? null, fileKeys: n.fileKeys ?? [] };
  return (await sql`insert into complaint_comments ${sql(row)} returning id`)[0].id;
}
export async function addComment(sql: Sql, t: Tenant, complaintId: string, body: string, internal: boolean, fileKeys: string[] | null) {
  await complaint(sql, t.orgId, complaintId);
  return await note(sql, t, complaintId, body.trim(), { internal, fileKeys: checkKeys(t, fileKeys) });
}
/** P2-RCM-03: the resident rates a resolved complaint (closed) or says it is not fixed (open again). */
export async function residentClose(sql: Sql, t: Tenant, complaintId: string, fixed: boolean, rating: number | null, feedback: string | null) {
  const c = await complaint(sql, t.orgId, complaintId), said = trim(feedback), status = fixed ? "CLOSED" : "REOPENED";
  if (c.status !== "RESOLVED") fail(409, "NOT_RESOLVED", "You can rate a complaint once it is resolved");
  await sql`update complaints set ${sql(fixed ? { status, rating, feedback: said } : { status, resolvedAt: null })} where id = ${complaintId}`;
  await note(sql, t, complaintId, (fixed ? `Rated ${rating}/5` : "Not fixed") + (said ? ": " + said : ""), { internal: false, statusChange: status });
}
const words = (status: string) => status.replace("_", " ").toLowerCase();

export function complaintRoutes(app: Hono<Env>) {
  app.post("/complaints", async (c) => {
    const t = admin(c), r = await body(c, obj({ flatId: uuid, propertyId: uuid, priority: PRIORITY, ...COMPLAINT }));
    return c.json({ id: await tx(t.userId, (sql) => createComplaint(sql, t, r)) }, 201);
  });
  app.put("/complaints/:id", async (c) => {
    const t = admin(c), r = await body(c, obj({ priority: need(PRIORITY), category: CATEGORY }));
    await tx(t.userId, async (sql) => sql`update complaints set ${sql(r)} where id = ${(await complaint(sql, t.orgId, id(c))).id}`);
    return none(c);
  });
  app.post("/complaints/:id/status", async (c) => {
    const t = admin(c), r = await body(c, obj({ status: need(oneOf("IN_PROGRESS|RESOLVED|CLOSED|REOPENED")), note: str({ max: 2000 }) }));
    await tx(t.userId, async (sql) => {
      const x = await complaint(sql, t.orgId, id(c)), status = r.status;
      if (!FLOW[x.status].includes(status)) {
        fail(409, "INVALID_STATUS_CHANGE", `A complaint that is ${words(x.status)} cannot move to ${words(status)}`);
      }
      const at = status === "RESOLVED" ? { resolvedAt: clock.now() } : status === "REOPENED" ? { resolvedAt: null } : {};
      await sql`update complaints set ${sql({ status, ...at })} where id = ${x.id}`;
      await note(sql, t, x.id, trim(r.note) ?? "Status: " + status, { internal: true, statusChange: status });
    });
    return none(c);
  });
  app.post("/complaints/:id/comments", async (c) => {
    const t = admin(c), r = await body(c, obj({ ...COMMENT, internal: bool }));
    return c.json({ id: await tx(t.userId, (sql) => addComment(sql, t, id(c), r.body, r.internal, r.fileKeys)) }, 201);
  });
}
