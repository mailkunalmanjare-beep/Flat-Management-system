-- 0026: visitors can do nothing; signed-in users only read; nobody can send a made-up notification.
begin;
create extension if not exists pgtap with schema extensions;
select plan(5);
select is((select count(*)::int from pg_class c, unnest(array['SELECT','INSERT','UPDATE','DELETE']) p
  where c.relnamespace = 'public'::regnamespace and c.relkind in ('r','v','m') and has_table_privilege('anon', c.oid, p)), 0, 'anon has no table access');
select is((select count(*)::int from pg_class c, unnest(array['INSERT','UPDATE','DELETE','TRUNCATE']) p
  where c.relnamespace = 'public'::regnamespace and c.relkind in ('r','v','m') and has_table_privilege('authenticated', c.oid, p)), 0, 'signed-in users cannot write any table');
select is((select count(*)::int from pg_class c where c.relnamespace = 'public'::regnamespace and c.relkind = 'r' and not c.relrowsecurity), 0, 'RLS is on for every table');
select is(has_function_privilege('authenticated', 'public.notify_flat(uuid, text, text, text, jsonb, uuid)', 'execute'), false, 'apps cannot call notify_flat');
select is(has_function_privilege('authenticated', 'public.dashboard_summary(text, uuid)', 'execute'), true, 'owners can call the dashboard');
select * from finish();
rollback;
