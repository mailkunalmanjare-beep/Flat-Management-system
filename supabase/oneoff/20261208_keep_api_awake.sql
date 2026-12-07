-- ADR-035 (owner decision 2026-12-08): Render's free plan sleeps after 15 idle minutes and the next visit waits ~50 s.
-- Ping the API every 10 minutes from Supabase Cron. Production only (not a migration: local DBs must not ping production).
create extension if not exists pg_net;
select cron.schedule('keep-api-awake', '*/10 * * * *',
  $$select net.http_get('https://flatapp-api.onrender.com/actuator/health')$$);
