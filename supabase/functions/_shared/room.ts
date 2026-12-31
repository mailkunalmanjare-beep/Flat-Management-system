// P1-OCC-12 room photos: the same places photographed when a tenant moves in and when they leave, so nobody argues about the deposit.
import type { Hono } from "npm:hono@4.13.27";
import { tx } from "./db.ts";
import { isKey } from "./files.ts";
import { admin, body, type Env, id, invalid, none, notFound } from "./http.ts";
import { lease } from "./occupant.ts";
import { need, obj, oneOf, text } from "./valid.ts";

const PHOTO = obj({ stage: need(oneOf("IN|OUT")), place: need(oneOf("WALLS|FLOOR|DOOR|WINDOW|FAN|LIGHTS|KITCHEN|TAPS|BATHROOM|OTHER")), fileKey: text({ max: 300 }) });

export function roomRoutes(app: Hono<Env>) {
  /** Also for an ended lease: the photos are often taken after the tenant has left. */
  app.post("/leases/:id/room-photos", async (c) => {
    const t = admin(c), r = await body(c, PHOTO);
    if (!isKey(t.orgId, "rooms", r.fileKey)) invalid("Take the photo again", "fileKey");
    const newId = await tx(t.userId, async (sql) => {
      const l = await lease(t.orgId, id(c), sql);
      return (await sql`insert into room_photos ${sql({ ...r, orgId: t.orgId, leaseId: id(c), occupantId: l.occupantId, createdBy: t.userId })} returning id`)[0].id;
    });
    return c.json({ id: newId }, 201);
  });
  app.delete("/room-photos/:id", async (c) => {
    const t = admin(c);
    const r = await tx(t.userId, (sql) => sql`update room_photos set deleted_at = now() where id = ${id(c)} and org_id = ${t.orgId} and deleted_at is null`);
    if (!r.count) notFound("Photo");
    return none(c);
  });
}
