-- pgTAP for 20261215090000: rent agreements — org isolation, no app writes, one open per lease, status rules.
begin;
create extension if not exists pgtap with schema extensions;
select plan(7);

insert into public.plans (code, name) values ('FREE', 'Free') on conflict do nothing;
insert into public.organizations (id, name) values
  ('00000000-0000-0000-0000-0000000000e0', 'Org E'), ('00000000-0000-0000-0000-0000000000f0', 'Org F');
insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000e9', 'agreement-e@example.test');
insert into public.users (id, org_id, role, name, auth_method) values
  ('00000000-0000-0000-0000-0000000000e9', '00000000-0000-0000-0000-0000000000e0', 'OWNER_ADMIN', 'O', 'EMAIL');
insert into public.properties (id, org_id, name) values ('00000000-0000-0000-0000-0000000000e1', '00000000-0000-0000-0000-0000000000e0', 'T');
insert into public.flats (id, org_id, property_id, number, type) values
  ('00000000-0000-0000-0000-0000000000e2', '00000000-0000-0000-0000-0000000000e0', '00000000-0000-0000-0000-0000000000e1', '1', '1BHK');
insert into public.occupants (id, org_id, flat_id, name, kind) values
  ('00000000-0000-0000-0000-0000000000e3', '00000000-0000-0000-0000-0000000000e0', '00000000-0000-0000-0000-0000000000e2', 'A', 'TENANT');
insert into public.leases (id, org_id, flat_id, occupant_id, start_date, monthly_rent, due_day, grace_days) values
  ('00000000-0000-0000-0000-0000000000e4', '00000000-0000-0000-0000-0000000000e0', '00000000-0000-0000-0000-0000000000e2',
   '00000000-0000-0000-0000-0000000000e3', '2026-12-01', 10000, 5, 3);
insert into public.agreement_profiles (org_id, owner) values ('00000000-0000-0000-0000-0000000000e0', '{}');

select lives_ok($$insert into public.rent_agreements (org_id, flat_id, lease_id, occupant_id, owner_part, created_by)
  values ('00000000-0000-0000-0000-0000000000e0', '00000000-0000-0000-0000-0000000000e2', '00000000-0000-0000-0000-0000000000e4',
          '00000000-0000-0000-0000-0000000000e3', '{}', '00000000-0000-0000-0000-0000000000e9')$$, 'a request is stored');
select throws_ok($$insert into public.rent_agreements (org_id, flat_id, lease_id, occupant_id, owner_part, created_by)
  values ('00000000-0000-0000-0000-0000000000e0', '00000000-0000-0000-0000-0000000000e2', '00000000-0000-0000-0000-0000000000e4',
          '00000000-0000-0000-0000-0000000000e3', '{}', '00000000-0000-0000-0000-0000000000e9')$$, '23505', null, 'one open request per lease');
select throws_ok($$update public.rent_agreements set status = 'SUBMITTED'$$, '23514', null, 'submitting needs the tenant part');
select throws_ok($$update public.rent_agreements set status = 'REGISTERED', tenant_part = '{}'$$, '23514', null, 'registering needs the agreement file');
select throws_ok($$update public.rent_agreements set status = 'REJECTED', reject_reason = 'x'$$, '23514', null, 'a rejection says who must fix it');

set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', gen_random_uuid(), 'role', 'authenticated',
  'org_id', '00000000-0000-0000-0000-0000000000f0', 'app_role', 'OWNER_ADMIN')::text, true);
select is_empty('select 1 from public.rent_agreements union all select 1 from public.agreement_profiles', 'org F cannot read org E');
select set_config('request.jwt.claims', json_build_object('sub', gen_random_uuid(), 'role', 'authenticated',
  'org_id', '00000000-0000-0000-0000-0000000000e0', 'app_role', 'OWNER_ADMIN')::text, true);
select throws_ok($$insert into public.agreement_profiles (org_id) values ('00000000-0000-0000-0000-0000000000f0')$$, '42501', null, 'apps cannot write');

select * from finish();
rollback;
