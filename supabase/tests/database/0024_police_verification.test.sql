-- pgTAP for 20261214090000: police verifications — org isolation, no app writes, one open per tenant, decision rules.
begin;
create extension if not exists pgtap with schema extensions;
select plan(6);

insert into public.plans (code, name) values ('FREE', 'Free') on conflict do nothing;
insert into public.organizations (id, name) values
  ('00000000-0000-0000-0000-0000000000c0', 'Org C'), ('00000000-0000-0000-0000-0000000000d0', 'Org D');
insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000c9', 'police-c@example.test');
insert into public.users (id, org_id, role, name, auth_method) values
  ('00000000-0000-0000-0000-0000000000c9', '00000000-0000-0000-0000-0000000000c0', 'RESIDENT', 'R', 'PHONE');
insert into public.properties (id, org_id, name) values ('00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-0000000000c0', 'T');
insert into public.flats (id, org_id, property_id, number, type) values
  ('00000000-0000-0000-0000-0000000000c2', '00000000-0000-0000-0000-0000000000c0', '00000000-0000-0000-0000-0000000000c1', '1', '1BHK');
insert into public.occupants (id, org_id, flat_id, name, kind) values
  ('00000000-0000-0000-0000-0000000000c3', '00000000-0000-0000-0000-0000000000c0', '00000000-0000-0000-0000-0000000000c2', 'A', 'TENANT');

select lives_ok($$insert into public.police_verifications (org_id, flat_id, occupant_id, details, photo_key, id_doc_key, submitted_by)
  values ('00000000-0000-0000-0000-0000000000c0', '00000000-0000-0000-0000-0000000000c2', '00000000-0000-0000-0000-0000000000c3',
          '{}', 'police/p.jpg', 'police/i.pdf', '00000000-0000-0000-0000-0000000000c9')$$, 'an application is stored');
select throws_ok($$insert into public.police_verifications (org_id, flat_id, occupant_id, details, photo_key, id_doc_key, submitted_by)
  values ('00000000-0000-0000-0000-0000000000c0', '00000000-0000-0000-0000-0000000000c2', '00000000-0000-0000-0000-0000000000c3',
          '{}', 'police/p.jpg', 'police/i.pdf', '00000000-0000-0000-0000-0000000000c9')$$, '23505', null, 'one open application per tenant');
select throws_ok($$update public.police_verifications set status = 'APPROVED'$$, '23514', null, 'approval needs the certificate');
select throws_ok($$update public.police_verifications set status = 'REJECTED'$$, '23514', null, 'a rejection needs a reason');

set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', gen_random_uuid(), 'role', 'authenticated',
  'org_id', '00000000-0000-0000-0000-0000000000d0', 'app_role', 'OWNER_ADMIN')::text, true);
select is_empty('select * from public.police_verifications', 'org D cannot read org C applications');
select set_config('request.jwt.claims', json_build_object('sub', gen_random_uuid(), 'role', 'authenticated',
  'org_id', '00000000-0000-0000-0000-0000000000c0', 'app_role', 'OWNER_ADMIN')::text, true);
select throws_ok($$insert into public.police_verifications (org_id, flat_id, occupant_id, details, photo_key, id_doc_key, submitted_by)
  values ('00000000-0000-0000-0000-0000000000c0', '00000000-0000-0000-0000-0000000000c2', '00000000-0000-0000-0000-0000000000c3',
          '{}', 'p', 'i', '00000000-0000-0000-0000-0000000000c9')$$, '42501', null, 'apps cannot write');

select * from finish();
rollback;
