-- pgTAP for 20261210090000: KYC status values and reject-reason length are enforced.
begin;
create extension if not exists pgtap with schema extensions;
select plan(4);

insert into public.plans (code, name) values ('FREE', 'Free') on conflict do nothing;
insert into public.organizations (id, name) values ('00000000-0000-0000-0000-0000000000d0', 'Org D');
insert into public.properties (id, org_id, name) values ('00000000-0000-0000-0000-0000000000d1', '00000000-0000-0000-0000-0000000000d0', 'T');
insert into public.flats (id, org_id, property_id, number, type) values
  ('00000000-0000-0000-0000-0000000000d2', '00000000-0000-0000-0000-0000000000d0', '00000000-0000-0000-0000-0000000000d1', '1', '1BHK');
insert into public.occupants (id, org_id, flat_id, name, kind) values
  ('00000000-0000-0000-0000-0000000000d3', '00000000-0000-0000-0000-0000000000d0', '00000000-0000-0000-0000-0000000000d2', 'A', 'TENANT');

select is((select kyc_status from public.occupants where id = '00000000-0000-0000-0000-0000000000d3'), 'NOT_SUBMITTED', 'new tenants start not submitted');
select lives_ok($$update public.occupants set kyc_status = 'REJECTED', kyc_reject_reason = 'PAN photo blurry'
  where id = '00000000-0000-0000-0000-0000000000d3'$$, 'a rejection with a reason is stored');
select throws_ok($$update public.occupants set kyc_status = 'DONE' where id = '00000000-0000-0000-0000-0000000000d3'$$,
  '23514', null, 'unknown KYC status is refused');
select throws_ok($$update public.occupants set kyc_reject_reason = repeat('x', 301) where id = '00000000-0000-0000-0000-0000000000d3'$$,
  '23514', null, 'reject reason is at most 300 characters');

select * from finish();
rollback;
