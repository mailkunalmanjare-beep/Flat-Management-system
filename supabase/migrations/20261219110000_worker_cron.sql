-- 0028 (ADR-048): Cron calls the `worker` Edge Function every 10 seconds, but only while a queue has a message that is due.
-- The address and the private key are in Vault (worker_url, worker_key); until they are set nothing is called.
create extension if not exists pg_net with schema extensions;

select cron.schedule('queue-worker', '10 seconds', $$
  select net.http_post(
      url := (select decrypted_secret from vault.decrypted_secrets where name = 'worker_url'),
      headers := jsonb_build_object('Content-Type', 'application/json', 'x-worker-key', (select decrypted_secret from vault.decrypted_secrets where name = 'worker_key')),
      body := '{}'::jsonb, timeout_milliseconds := 150000)
   where (exists (select 1 from pgmq.q_jobs where vt <= now()) or exists (select 1 from pgmq.q_notify where vt <= now()))
     and (select count(*) from vault.decrypted_secrets where name in ('worker_url', 'worker_key')) = 2$$);

-- A job every 10 seconds writes 8,640 history rows a day: keep 3 days (02:10 IST).
select cron.schedule('purge-cron-history', '40 20 * * *', $$delete from cron.job_run_details where end_time < now() - interval '3 days'$$);
