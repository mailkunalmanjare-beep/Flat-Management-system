// Direct Postgres connection. It bypasses RLS, so every query on business tables must carry the org id (CLAUDE.md rule 3).
import postgres from "npm:postgres@3.4.11";

export type Sql = postgres.Sql<any>;
const asText = (n: number) => ({ to: n, from: [n], serialize: (x: unknown) => String(x), parse: (x: string) => x });

export const db: Sql = postgres(Deno.env.get("SUPABASE_DB_URL")!, {
  max: 4,
  idle_timeout: 20,
  prepare: false, // the address may be a transaction pooler
  onnotice: () => {},
  types: {
    date: asText(1082), // stays YYYY-MM-DD
    bigint: { to: 20, from: [20], serialize: (x: unknown) => String(x), parse: (x: string) => Number(x) },
  } as any,
  transform: { column: { to: postgres.fromCamel, from: postgres.toCamel }, undefined: null },
});

/** One write transaction (Java @Transactional). The user id goes into the audit log (AuditTransactionManager.java). */
export function tx<T>(userId: string | null, fn: (sql: Sql) => Promise<T>): Promise<T> {
  return db.begin(async (sql) => {
    await sql`select set_config('app.user_id', ${userId ?? ""}, true)`;
    return await fn(sql as unknown as Sql);
  }) as Promise<T>;
}
/** A constraint refused the row (Java DataIntegrityViolationException); `name` narrows it to one constraint or index. */
export const refused = (e: any, name?: string) =>
  typeof e?.code === "string" && e.code.startsWith("23") && (name === undefined || String(e.constraint_name).includes(name));
