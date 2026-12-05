-- pgTAP for 0013: new document types, last-4-only ID numbers, profile columns.
begin;
create extension if not exists pgtap with schema extensions;
select plan(4);

insert into public.plans (code, name) values ('FREE', 'Free') on conflict do nothing;
insert into public.organizations (id, name) values ('00000000-0000-0000-0000-00000000000a', 'Org A');
insert into public.properties (id, org_id, name) values
  ('00000000-0000-0000-0000-0000000000a0', '00000000-0000-0000-0000-00000000000a', 'Tower A');
insert into public.flats (id, org_id, property_id, number, type) values
  ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a0', '101', '2BHK');
insert into public.occupants (id, org_id, flat_id, name, kind, permanent_address, occupation) values
  ('00000000-0000-0000-0000-0000000000a2', '00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a1',
   'Priya', 'TENANT', '12 MG Road, Nashik', 'Engineer');

select lives_ok($$insert into public.occupant_documents (org_id, occupant_id, doc_type, file_key, id_last4, status) values
  ('00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a2', 'AADHAAR', 'documents/x/a.pdf', '1234', 'PENDING')$$,
  'Aadhaar with its last 4 digits is accepted');
select lives_ok($$insert into public.occupant_documents (org_id, occupant_id, doc_type, file_key, status) values
  ('00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a2', 'SIGNATURE', 'documents/x/s.png', 'PENDING')$$,
  'signature is a document type');
select throws_ok($$insert into public.occupant_documents (org_id, occupant_id, doc_type, file_key, id_last4) values
  ('00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a2', 'AADHAAR', 'documents/x/b.pdf', '123456789012')$$,
  '23514', null, 'a full Aadhaar number can never be stored');
select throws_ok($$insert into public.occupant_documents (org_id, occupant_id, doc_type, file_key) values
  ('00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a2', 'PASSPORT_SCAN', 'documents/x/c.pdf')$$,
  '23514', null, 'unknown document types are refused');

select * from finish();
rollback;
