-- pgTAP for 20261211090000: payment proofs — org isolation, no app writes, UTR / one-target / one-pending rules.
begin;
create extension if not exists pgtap with schema extensions;
select plan(7);

insert into public.plans (code, name) values ('FREE', 'Free') on conflict do nothing;
insert into public.organizations (id, name) values
  ('00000000-0000-0000-0000-0000000000e0', 'Org E'), ('00000000-0000-0000-0000-0000000000f0', 'Org F');
insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000e9', 'proof-e@example.test');
insert into public.users (id, org_id, role, name, auth_method) values
  ('00000000-0000-0000-0000-0000000000e9', '00000000-0000-0000-0000-0000000000e0', 'RESIDENT', 'R', 'PHONE');
insert into public.properties (id, org_id, name) values ('00000000-0000-0000-0000-0000000000e1', '00000000-0000-0000-0000-0000000000e0', 'T');
insert into public.flats (id, org_id, property_id, number, type) values
  ('00000000-0000-0000-0000-0000000000e2', '00000000-0000-0000-0000-0000000000e0', '00000000-0000-0000-0000-0000000000e1', '1', '1BHK');
insert into public.occupants (id, org_id, flat_id, name, kind) values
  ('00000000-0000-0000-0000-0000000000e3', '00000000-0000-0000-0000-0000000000e0', '00000000-0000-0000-0000-0000000000e2', 'A', 'TENANT');
insert into public.invoices (id, org_id, flat_id, occupant_id, invoice_no, kind, issue_date, due_date, subtotal, total) values
  ('00000000-0000-0000-0000-0000000000e4', '00000000-0000-0000-0000-0000000000e0', '00000000-0000-0000-0000-0000000000e2',
   '00000000-0000-0000-0000-0000000000e3', 'INV-T-1', 'ADHOC', current_date, current_date, 500, 500);

select lives_ok($$insert into public.payment_proofs (org_id, flat_id, occupant_id, invoice_id, amount, utr, file_key, submitted_by)
  values ('00000000-0000-0000-0000-0000000000e0', '00000000-0000-0000-0000-0000000000e2', '00000000-0000-0000-0000-0000000000e3',
          '00000000-0000-0000-0000-0000000000e4', 500, '123456789012', 'proofs/x.png', '00000000-0000-0000-0000-0000000000e9')$$,
  'a proof for one bill is stored');
select throws_ok($$insert into public.payment_proofs (org_id, flat_id, occupant_id, invoice_id, amount, utr, file_key, submitted_by)
  values ('00000000-0000-0000-0000-0000000000e0', '00000000-0000-0000-0000-0000000000e2', '00000000-0000-0000-0000-0000000000e3',
          '00000000-0000-0000-0000-0000000000e4', 500, '999999999999', 'proofs/y.png', '00000000-0000-0000-0000-0000000000e9')$$,
  '23505', null, 'only one proof waits per bill');
select throws_ok($$insert into public.payment_proofs (org_id, flat_id, occupant_id, invoice_id, amount, utr, file_key, submitted_by)
  values ('00000000-0000-0000-0000-0000000000e0', '00000000-0000-0000-0000-0000000000e2', '00000000-0000-0000-0000-0000000000e3',
          '00000000-0000-0000-0000-0000000000e4', 500, '12345', 'proofs/z.png', '00000000-0000-0000-0000-0000000000e9')$$,
  '23514', null, 'UTR is 12 digits');
select throws_ok($$insert into public.payment_proofs (org_id, flat_id, occupant_id, amount, utr, file_key, submitted_by)
  values ('00000000-0000-0000-0000-0000000000e0', '00000000-0000-0000-0000-0000000000e2', '00000000-0000-0000-0000-0000000000e3',
          500, '111111111111', 'proofs/z.png', '00000000-0000-0000-0000-0000000000e9')$$,
  '23514', null, 'a proof is for exactly one bill or deposit');
select throws_ok($$update public.payment_proofs set status = 'REJECTED' where utr = '123456789012'$$,
  '23514', null, 'a rejection needs a reason');

set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', gen_random_uuid(), 'role', 'authenticated',
  'org_id', '00000000-0000-0000-0000-0000000000f0', 'app_role', 'OWNER_ADMIN')::text, true);
select is_empty('select * from public.payment_proofs', 'owner of org F cannot read org E proofs');
select throws_ok($$insert into public.payment_proofs (org_id, flat_id, occupant_id, invoice_id, amount, utr, file_key, submitted_by)
  values ('00000000-0000-0000-0000-0000000000f0', '00000000-0000-0000-0000-0000000000e2', '00000000-0000-0000-0000-0000000000e3',
          '00000000-0000-0000-0000-0000000000e4', 1, '222222222222', 'proofs/a.png', '00000000-0000-0000-0000-0000000000e9')$$,
  '42501', null, 'apps cannot write proofs');

select * from finish();
rollback;
