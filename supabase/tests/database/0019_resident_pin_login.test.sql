-- pgTAP for 20261209090000 (ADR-033): no app user, not even the org's own owner, can read a PIN hash.
begin;
create extension if not exists pgtap with schema extensions;
select plan(2);

insert into public.plans (code, name) values ('FREE', 'Free') on conflict do nothing;
insert into public.organizations (id, name) values ('00000000-0000-0000-0000-0000000000d0', 'Org D');
insert into public.properties (id, org_id, name) values ('00000000-0000-0000-0000-0000000000d1', '00000000-0000-0000-0000-0000000000d0', 'T');
insert into public.flats (id, org_id, property_id, number, type) values
  ('00000000-0000-0000-0000-0000000000d2', '00000000-0000-0000-0000-0000000000d0', '00000000-0000-0000-0000-0000000000d1', '1', '1BHK');
insert into public.occupants (id, org_id, flat_id, name, kind) values
  ('00000000-0000-0000-0000-0000000000d3', '00000000-0000-0000-0000-0000000000d0', '00000000-0000-0000-0000-0000000000d2', 'Rahul Sharma', 'TENANT');
insert into public.resident_invites (id, org_id, occupant_id, flat_id, name, phone) values
  ('00000000-0000-0000-0000-0000000000d4', '00000000-0000-0000-0000-0000000000d0', '00000000-0000-0000-0000-0000000000d3',
   '00000000-0000-0000-0000-0000000000d2', 'Rahul Sharma', '+919876543210');
insert into public.resident_invite_pins (invite_id, org_id, pin_hash) values
  ('00000000-0000-0000-0000-0000000000d4', '00000000-0000-0000-0000-0000000000d0', '$2a$10$hash');

set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', gen_random_uuid(), 'role', 'authenticated',
  'org_id', '00000000-0000-0000-0000-0000000000d0', 'app_role', 'OWNER_ADMIN')::text, true);
select throws_ok($$select pin_hash from public.resident_invite_pins$$, '42501', null, 'the owner cannot read PIN hashes');
reset role;
set local role anon;
select throws_ok($$select pin_hash from public.resident_invite_pins$$, '42501', null, 'nor can anyone signed out');

select * from finish();
rollback;
