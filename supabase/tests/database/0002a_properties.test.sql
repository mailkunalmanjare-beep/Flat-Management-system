-- pgTAP for 0002a: org isolation on properties/blocks/flats, no app writes, unique flat number.
begin;
create extension if not exists pgtap with schema extensions;
select plan(7);

insert into public.plans (code, name) values ('FREE', 'Free') on conflict do nothing;
insert into public.organizations (id, name) values
  ('00000000-0000-0000-0000-00000000000a', 'Org A'), ('00000000-0000-0000-0000-00000000000b', 'Org B');
insert into public.properties (id, org_id, name) values
  ('00000000-0000-0000-0000-0000000000a0', '00000000-0000-0000-0000-00000000000a', 'Tower A'),
  ('00000000-0000-0000-0000-0000000000b0', '00000000-0000-0000-0000-00000000000b', 'Tower B');
insert into public.flats (org_id, property_id, number, type) values
  ('00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a0', '101', '2BHK'),
  ('00000000-0000-0000-0000-00000000000b', '00000000-0000-0000-0000-0000000000b0', '101', '2BHK');

select throws_ok($$insert into public.flats (org_id, property_id, number, type)
  values ('00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a0', '101', '1BHK')$$,
  '23505', null, 'flat number is unique within a property (no block)');

update public.flats set deleted_at = now() where number = '101' and org_id = '00000000-0000-0000-0000-00000000000a';
select lives_ok($$insert into public.flats (org_id, property_id, number, type)
  values ('00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a0', '101', '1BHK')$$,
  'an archived flat frees its number');

select throws_ok($$insert into public.properties (org_id, name, pincode)
  values ('00000000-0000-0000-0000-00000000000a', 'Bad', '012345')$$, '23514', null, 'pincode must be 6 digits, not starting with 0');

set local role authenticated;
select set_config('request.jwt.claims', json_build_object(
  'sub', gen_random_uuid(), 'role', 'authenticated',
  'org_id', '00000000-0000-0000-0000-00000000000a', 'app_role', 'OWNER_ADMIN')::text, true);

select results_eq('select name from public.properties', $$values ('Tower A')$$, 'owner A sees only org A properties');
select results_eq('select count(*)::int from public.flats', $$values (1)$$, 'owner A sees only live org A flats');
select throws_ok($$insert into public.properties (org_id, name) values ('00000000-0000-0000-0000-00000000000a', 'X')$$,
  '42501', null, 'apps cannot insert properties');

select set_config('request.jwt.claims', json_build_object(
  'sub', gen_random_uuid(), 'role', 'authenticated',
  'org_id', '00000000-0000-0000-0000-00000000000a', 'app_role', 'RESIDENT')::text, true);
select is_empty('select * from public.flats', 'residents get no admin read (their own policy comes in P2)');

select * from finish();
rollback;
