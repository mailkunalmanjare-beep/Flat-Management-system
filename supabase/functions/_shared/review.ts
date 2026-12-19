// What police verification and rent agreements share (ADR-043, ADR-044): the main tenant fills, the owner watches, the operator decides.
import { db, type Sql } from "./db.ts";
import { type C, fail, found, invalid, isUuid, type Tenant } from "./http.ts";
import { num, paise } from "./money.ts";
import { int, need, obj, text } from "./valid.ts";

/** Written into queries that join flats f, properties p and blocks b. */
export const FLAT = db`concat_ws(' · ', p.name, b.name, f.number)`, ADDRESS = db`concat_ws(', ', p.address, p.city, p.state, p.pincode)`;
export const PLACE = db`join properties p on p.id = f.property_id left join blocks b on b.id = f.block_id`;
export const UPLOAD = obj({ contentType: text(), size: need(int(1)) });
export const area = (v: string | null) => v === null ? null : num(paise(v));

/** ?flatId= of a request; it must be there. */
export function flatIdOf(c: C): string {
  const v = c.req.query("flatId");
  return isUuid(v) ? v.toLowerCase() : invalid("Choose a flat", "flatId");
}
/** The main tenant of the flat (PRIMARY link); family members get 403, other flats 404. */
export async function primaryOccupant(sql: Sql, t: Tenant, flatId: string, what: string): Promise<string> {
  const [f] = await sql`select relation, occupant_id from user_flats where user_id = ${t.userId} and flat_id = ${flatId} and org_id = ${t.orgId}`;
  return found(f, "Flat").relation === "PRIMARY" ? f.occupantId : fail(403, "MAIN_TENANT_ONLY", "Only the main tenant of the flat can " + what);
}
/** Login contacts of an organization's owners. */
export const ownersOf = async (orgId: string) =>
  (await db`select name, phone, email from users where org_id = ${orgId} and role = 'OWNER_ADMIN' and deleted_at is null`).map((r) => ({ ...r }));
/** The operator's changes: what and why, never tenants' data (ADR-041). */
export async function audit(sql: Sql, orgId: string | null, operator: string, entity: string, entityId: string, op: string, reason?: string) {
  const after = sql.json(reason ? { op, reason } : { op });
  await sql`insert into audit_logs ${sql({ orgId, userId: operator, entity, entityId, action: "UPDATE", after })}`;
}
