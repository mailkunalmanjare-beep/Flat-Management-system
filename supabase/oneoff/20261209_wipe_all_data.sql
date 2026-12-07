-- Owner decision 2026-12-08: clear all production data and start from zero (owner logins included).
-- Kept: plans, plan_features (pricing), schema, RLS, cron schedules, queues themselves.
-- Storage files are deleted separately through the Storage API (direct SQL deletes on storage.objects are blocked).
begin;

do $$
declare t text;
begin
  select string_agg(format('public.%I', c.relname), ', ') into t
  from pg_class c join pg_namespace n on n.oid = c.relnamespace
  where n.nspname = 'public' and c.relkind = 'r' and c.relname not in ('plans', 'plan_features');
  execute 'truncate ' || t || ' restart identity cascade';
end $$;

delete from auth.users;  -- identities, sessions, refresh tokens and MFA factors go with them (FK cascade)

select pgmq.purge_queue(q) from unnest(array['jobs', 'jobs_dlq', 'notify', 'notify_dlq']) q;

commit;
