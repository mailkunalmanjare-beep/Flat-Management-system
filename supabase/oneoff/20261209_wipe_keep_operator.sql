-- Owner decision 2026-12-09: clear all production data again, keeping the Super Admin login (ADR-041) and the plans.
-- Kept: plans, plan_features, schema, RLS, cron schedules, queues; every SUPER_ADMIN users row and its Supabase login.
-- Storage files are deleted by 20261209_wipe_keep_operator.sh through the Storage API.
begin;

create temp table keep_users on commit drop as select * from public.users where role = 'SUPER_ADMIN' and deleted_at is null;

do $$
declare t text;
begin
  select string_agg(format('public.%I', c.relname), ', ') into t
  from pg_class c join pg_namespace n on n.oid = c.relnamespace
  where n.nspname = 'public' and c.relkind = 'r' and c.relname not in ('plans', 'plan_features');
  execute 'truncate ' || t || ' restart identity cascade';
end $$;

insert into public.users select * from keep_users;

delete from auth.users where id not in (select id from keep_users);  -- identities, sessions, MFA factors cascade

select pgmq.purge_queue(q) from unnest(array['jobs', 'jobs_dlq', 'notify', 'notify_dlq']) q;

commit;
