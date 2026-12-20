-- 0030: org A cannot read org B's meter readings; a tenant reads only their own; nobody writes from an app.
begin;
create extension if not exists pgtap with schema extensions;
select plan(6);
insert into public.plans (code, name) values ('FREE', 'Free') on conflict do nothing;
insert into public.organizations (id, name, plan_code) values ('00000000-0000-0000-0000-0000000000a1', 'A', 'FREE'), ('00000000-0000-0000-0000-0000000000b1', 'B', 'FREE');
insert into public.properties (id, org_id, name) values ('00000000-0000-0000-0000-0000000000a2', '00000000-0000-0000-0000-0000000000a1', 'PA'), ('00000000-0000-0000-0000-0000000000b2', '00000000-0000-0000-0000-0000000000b1', 'PB');
insert into public.flats (id, org_id, property_id, number, type) values
  ('00000000-0000-0000-0000-0000000000a3', '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a2', '101', '1BHK'),
  ('00000000-0000-0000-0000-0000000000b3', '00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-0000000000b2', '101', '1BHK');
insert into public.meter_readings (org_id, flat_id, read_on, reading) values
  ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a3', '2026-12-01', 10), ('00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-0000000000b3', '2026-12-01', 20);
select is((select relrowsecurity from pg_class where oid = 'public.meter_readings'::regclass), true, 'RLS is on');
select throws_ok($$update public.flats set meter_code = '12' where number = '101'$$, '23514', null, 'a meter number has 6 digits');
set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', gen_random_uuid(), 'role', 'authenticated', 'org_id', '00000000-0000-0000-0000-0000000000a1', 'app_role', 'OWNER_ADMIN')::text, true);
select is((select array_agg(reading) from public.meter_readings), array[10.00]::numeric[], 'an owner reads only their own');
select throws_ok('delete from public.meter_readings', '42501', null, 'an app cannot delete');
select throws_ok($$insert into public.meter_readings (org_id, flat_id, read_on, reading) values ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a3', '2026-12-02', 1)$$, '42501', null, 'an app cannot add');
select set_config('request.jwt.claims', json_build_object('sub', gen_random_uuid(), 'role', 'authenticated', 'org_id', '00000000-0000-0000-0000-0000000000a1', 'app_role', 'RESIDENT')::text, true);
select is((select count(*)::int from public.meter_readings), 0, 'a tenant does not see a vacant flat''s readings');
select * from finish();
rollback;
