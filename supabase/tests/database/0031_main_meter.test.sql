-- 0031: org A cannot read org B's main meter; a tenant reads none; nobody writes from an app.
begin;
create extension if not exists pgtap with schema extensions;
select plan(5);
insert into public.plans (code, name) values ('FREE', 'Free') on conflict do nothing;
insert into public.organizations (id, name, plan_code) values ('00000000-0000-0000-0000-0000000000a1', 'A', 'FREE'), ('00000000-0000-0000-0000-0000000000b1', 'B', 'FREE');
insert into public.properties (id, org_id, name, main_meter) values ('00000000-0000-0000-0000-0000000000a2', '00000000-0000-0000-0000-0000000000a1', 'PA', true), ('00000000-0000-0000-0000-0000000000b2', '00000000-0000-0000-0000-0000000000b1', 'PB', true);
insert into public.main_meter_readings (org_id, property_id, read_on, reading) values
  ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a2', '2026-12-01', 10), ('00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-0000000000b2', '2026-12-01', 20);
select is((select relrowsecurity from pg_class where oid = 'public.main_meter_readings'::regclass), true, 'RLS is on');
set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', gen_random_uuid(), 'role', 'authenticated', 'org_id', '00000000-0000-0000-0000-0000000000a1', 'app_role', 'OWNER_ADMIN')::text, true);
select is((select array_agg(reading) from public.main_meter_readings), array[10.00]::numeric[], 'an owner reads only their own');
select throws_ok('delete from public.main_meter_readings', '42501', null, 'an app cannot delete');
select throws_ok($$insert into public.main_meter_readings (org_id, property_id, read_on, reading) values ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a2', '2026-12-02', 1)$$, '42501', null, 'an app cannot write');
select set_config('request.jwt.claims', json_build_object('sub', gen_random_uuid(), 'role', 'authenticated', 'org_id', '00000000-0000-0000-0000-0000000000a1', 'app_role', 'RESIDENT')::text, true);
select is((select count(*)::int from public.main_meter_readings), 0, 'a tenant never sees the owner''s meter');
select * from finish();
rollback;
