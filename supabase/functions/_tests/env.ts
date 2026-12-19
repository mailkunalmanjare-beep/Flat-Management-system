// The environment of one test file. No top-level await here, so it is ready before any module under test loads.
const PG = Deno.env.get("TEST_PG") ?? "postgres://postgres@127.0.0.1:54399/";
export const SUPA = "https://test.supabase.co";
export const SECRET = "sb_secret_test";
export const name = "fm_" + crypto.randomUUID().replaceAll("-", "");

/** This file's environment. Parallel test files share one process, so Deno.env.set would leak into the others. */
export const vars: Record<string, string | undefined> = {
  SUPABASE_URL: SUPA,
  SUPABASE_DB_URL: PG + name,
  SUPABASE_SERVICE_ROLE_KEY: SECRET,
  SUPABASE_ANON_KEY: "sb_publishable_test",
  CORS_ALLOWED_ORIGINS: "http://localhost:*,https://flatapp-admin-three.vercel.app",
  RESIDENT_LOGIN_SECRET: "resident-secret",
  RESIDENT_APP_URL: "https://flatapp-resident.vercel.app",
};
Object.defineProperty(Deno.env, "get", { value: (k: string) => vars[k] });
