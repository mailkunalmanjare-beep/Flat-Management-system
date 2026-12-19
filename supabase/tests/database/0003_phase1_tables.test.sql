-- pgTAP for 0002b/0002c/0003/0005: org isolation + no app writes on every Phase 1 table,
-- one active lease per flat, one monthly invoice per flat+period, late fee once, balance view.
begin;
create extension if not exists pgtap with schema extensions;
select plan(20);

insert into public.plans (code, name) values ('FREE', 'Free') on conflict do nothing;
insert into public.organizations (id, name) values
  ('00000000-0000-0000-0000-00000000000a', 'Org A'), ('00000000-0000-0000-0000-00000000000b', 'Org B');
insert into public.org_settings (org_id, grace_days, late_fee_type, late_fee_value) values
  ('00000000-0000-0000-0000-00000000000a', 3, 'PERCENT', 2), ('00000000-0000-0000-0000-00000000000b', 3, 'NONE', 0);
insert into public.properties (id, org_id, name) values
  ('00000000-0000-0000-0000-0000000000a0', '00000000-0000-0000-0000-00000000000a', 'Tower A'),
  ('00000000-0000-0000-0000-0000000000b0', '00000000-0000-0000-0000-00000000000b', 'Tower B');
insert into public.flats (id, org_id, property_id, number, type) values
  ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a0', '101', '2BHK'),
  ('00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-00000000000b', '00000000-0000-0000-0000-0000000000b0', '101', '2BHK');
insert into public.occupants (id, org_id, flat_id, name, kind) values
  ('00000000-0000-0000-0000-0000000000a2', '00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a1', 'Priya', 'TENANT'),
  ('00000000-0000-0000-0000-0000000000b2', '00000000-0000-0000-0000-00000000000b', '00000000-0000-0000-0000-0000000000b1', 'Ravi', 'TENANT');
insert into public.leases (org_id, flat_id, occupant_id, start_date, monthly_rent, due_day, grace_days) values
  ('00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a2', '2026-01-01', 15000, 5, 3),
  ('00000000-0000-0000-0000-00000000000b', '00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-0000000000b2', '2026-01-01', 9000, 5, 3);
insert into public.invoices (id, org_id, flat_id, invoice_no, kind, period, issue_date, due_date, subtotal, total) values
  ('00000000-0000-0000-0000-0000000000a3', '00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a1',
   'INV/2026-27/0001', 'MONTHLY', '2026-04', '2026-03-31', '2026-04-05', 15000, 15000),
  ('00000000-0000-0000-0000-0000000000b3', '00000000-0000-0000-0000-00000000000b', '00000000-0000-0000-0000-0000000000b1',
   'INV/2026-27/0001', 'MONTHLY', '2026-04', '2026-03-31', '2026-04-05', 9000, 9000);
insert into public.payments (org_id, invoice_id, flat_id, amount, mode, receipt_no) values
  ('00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a3', '00000000-0000-0000-0000-0000000000a1', 5000, 'CASH', 'RCP/2026-27/0001');
update public.invoices set amount_paid = 5000, status = 'PARTIAL' where id = '00000000-0000-0000-0000-0000000000a3';
insert into public.complaints (org_id, property_id, category, title) values
  ('00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a0', 'PLUMBING', 'Leak'),
  ('00000000-0000-0000-0000-00000000000b', '00000000-0000-0000-0000-0000000000b0', 'PLUMBING', 'Leak');
insert into public.expenses (org_id, property_id, category, amount, expense_date) values
  ('00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a0', 'REPAIR', 1200, '2026-04-02'),
  ('00000000-0000-0000-0000-00000000000b', '00000000-0000-0000-0000-0000000000b0', 'REPAIR', 900, '2026-04-02');

-- constraints ------------------------------------------------------------------------------------
select throws_ok($$insert into public.leases (org_id, flat_id, occupant_id, start_date, monthly_rent, due_day, grace_days) values
  ('00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a2', '2026-02-01', 1, 5, 3)$$,
  '23505', null, 'P1-OCC-03: only one ACTIVE lease per flat');
select throws_ok($$insert into public.invoices (org_id, flat_id, invoice_no, kind, period, issue_date, due_date) values
  ('00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a1', 'INV/2026-27/0099', 'MONTHLY', '2026-04', '2026-04-01', '2026-04-05')$$,
  '23505', null, 'P1-BILL-03: one monthly invoice per flat per period');
select throws_ok($$update public.invoices set amount_paid = 20000 where id = '00000000-0000-0000-0000-0000000000a3'$$,
  '23514', null, 'amount paid can never exceed the total');
select throws_ok($$insert into public.occupants (org_id, flat_id, name, kind, id_proof_last4) values
  ('00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a1', 'X', 'TENANT', '123456789012')$$,
  '23514', null, 'only the last 4 characters of an ID number fit');
select throws_ok($$insert into public.occupants (org_id, flat_id, name, kind, phone) values
  ('00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a1', 'X', 'TENANT', '9876543210')$$,
  '23514', null, 'phone must be E.164 +91');

-- overdue + late fee: due 05 Apr + 3 grace → overdue from 09 Apr; 2% of the unpaid 10,000 = 200.00, applied once
select is(public.fn_apply_overdue_and_late_fees(), 2, 'both unpaid invoices past grace become overdue');
select results_eq($$select status, late_fee, total from public.invoices where id = '00000000-0000-0000-0000-0000000000a3'$$,
  $$values ('OVERDUE'::text, 200.00::numeric, 15200.00::numeric)$$, 'P1-BILL-08: 2% of unpaid balance added once');
select is(public.fn_apply_overdue_and_late_fees(), 0, 'a second run changes nothing');
select is((select count(*)::int from public.invoice_items where charge_type = 'LATE_FEE'), 1, 'one late-fee line (org B has none)');
select results_eq($$select due from public.v_flat_balance where flat_id = '00000000-0000-0000-0000-0000000000a1'$$,
  $$values (10200.00::numeric)$$, 'balance view = total − paid');

-- RLS: owner of org A ----------------------------------------------------------------------------
set local role authenticated;
select set_config('request.jwt.claims', json_build_object(
  'sub', gen_random_uuid(), 'role', 'authenticated',
  'org_id', '00000000-0000-0000-0000-00000000000a', 'app_role', 'OWNER_ADMIN')::text, true);

select results_eq('select name from public.occupants', $$values ('Priya')$$, 'owner A sees only org A occupants');
select results_eq('select count(*)::int from public.leases', $$values (1)$$, 'owner A sees only org A leases');
select results_eq('select invoice_no from public.invoices', $$values ('INV/2026-27/0001')$$, 'owner A sees one invoice');
select results_eq('select count(*)::int from public.payments', $$values (1)$$, 'owner A sees only org A payments');
select results_eq('select count(*)::int from public.complaints', $$values (1)$$, 'owner A sees only org A complaints');
select results_eq('select count(*)::int from public.expenses', $$values (1)$$, 'owner A sees only org A expenses');
select results_eq($$select (public.dashboard_summary('2026-04') ->> 'expenses')::numeric$$, $$values (1200::numeric)$$,
  'dashboard sums only org A rows');
select throws_ok($$insert into public.payments (org_id, invoice_id, amount, mode) values
  ('00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a3', 1, 'CASH')$$,
  '42501', null, 'apps cannot insert payments');
select throws_ok($$update public.invoices set status = 'PAID' returning id$$, '42501', null, 'apps cannot update invoices');

-- RLS: a resident has no admin read (their own policies come in Phase 2)
select set_config('request.jwt.claims', json_build_object(
  'sub', gen_random_uuid(), 'role', 'authenticated',
  'org_id', '00000000-0000-0000-0000-00000000000a', 'app_role', 'RESIDENT')::text, true);
select is_empty('select * from public.invoices', 'residents get no admin read');

select * from finish();
rollback;
