-- pgTAP for 0014: passport documents, gender and police verification status values.
begin;
create extension if not exists pgtap with schema extensions;
select plan(4);

insert into public.plans (code, name) values ('FREE', 'Free') on conflict do nothing;
insert into public.organizations (id, name) values ('00000000-0000-0000-0000-00000000000a', 'Org A');
insert into public.properties (id, org_id, name) values
  ('00000000-0000-0000-0000-0000000000a0', '00000000-0000-0000-0000-00000000000a', 'Tower A');
insert into public.flats (id, org_id, property_id, number, type) values
  ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a0', '101', '2BHK');
insert into public.occupants (id, org_id, flat_id, name, kind, date_of_birth, gender, police_station) values
  ('00000000-0000-0000-0000-0000000000a2', '00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a1',
   'Priya', 'TENANT', '1994-03-02', 'F', 'Gangapur Road');

select is((select police_verification_status from public.occupants where id = '00000000-0000-0000-0000-0000000000a2'),
  'NOT_STARTED', 'police verification starts as not started');
select lives_ok($$insert into public.occupant_documents (org_id, occupant_id, doc_type, file_key, id_last4, status) values
  ('00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a2', 'PASSPORT', 'documents/x/p.pdf', '4567', 'APPROVED')$$,
  'passport is a document type');
select throws_ok($$update public.occupants set gender = 'X' where id = '00000000-0000-0000-0000-0000000000a2'$$,
  '23514', null, 'unknown gender is refused');
select throws_ok($$update public.occupants set police_verification_status = 'DONE' where id = '00000000-0000-0000-0000-0000000000a2'$$,
  '23514', null, 'unknown police verification status is refused');

select * from finish();
rollback;
