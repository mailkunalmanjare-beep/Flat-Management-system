-- 0027: only the server can see or change the request counters.
begin;
create extension if not exists pgtap with schema extensions;
select plan(3);
select is((select relrowsecurity from pg_class where oid = 'public.rate_hits'::regclass), true, 'RLS is on');
select is(has_table_privilege('authenticated', 'public.rate_hits', 'select,insert,update,delete'), false, 'app users cannot touch it');
select is(has_table_privilege('anon', 'public.rate_hits', 'select,insert,update,delete'), false, 'visitors cannot touch it');
select * from finish();
rollback;
