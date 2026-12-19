// Builds the database `fm_template` = shim.sql + every migration. Each test file copies it (see functions/_tests/kit.ts).
import postgres from "npm:postgres@3.4.11";
const url = "postgres://postgres@127.0.0.1:54399/";
const here = new URL(".", import.meta.url);
const root = postgres(url + "postgres", { onnotice: () => {} });
for (const r of await root`select datname from pg_database where datname like 'fm_%'`) await root.unsafe(`drop database "${r.datname}" with (force)`);
for (const r of ["anon", "authenticated", "service_role", "supabase_auth_admin", "supabase_admin"]) await root.unsafe(`drop role if exists ${r}`);
await root.unsafe("create database fm_template");
const db = postgres(url + "fm_template", { max: 1, onnotice: () => {} });
await db.unsafe(await Deno.readTextFile(new URL("shim.sql", here)));
const dir = new URL("../migrations/", here);
for (const f of [...Deno.readDirSync(dir)].map((e) => e.name).sort()) {
  const sql = (await Deno.readTextFile(new URL(f, dir))).replace(/create extension if not exists (pgmq|pg_cron|pg_net)[^;]*;/g, "");
  try {
    await db.unsafe(sql);
  } catch (e) {
    console.error(f, (e as Error).message);
    Deno.exit(1);
  }
}
await db.end();
await root.end();
console.log("fm_template ready");
