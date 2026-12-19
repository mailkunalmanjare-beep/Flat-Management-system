-- pgTAP for 20261207090000: one Razorpay payment id records a deposit once (nulls in invoice_id no longer slip past),
-- while one payment id may still pay several bills (one row per bill).
begin;
create extension if not exists pgtap with schema extensions;
select plan(3);

insert into public.plans (code, name) values ('FREE', 'Free') on conflict do nothing;
insert into public.organizations (id, name) values ('00000000-0000-0000-0000-0000000000c0', 'Org C');
insert into public.properties (id, org_id, name) values ('00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-0000000000c0', 'T');
insert into public.flats (id, org_id, property_id, number, type) values
  ('00000000-0000-0000-0000-0000000000c2', '00000000-0000-0000-0000-0000000000c0', '00000000-0000-0000-0000-0000000000c1', '1', '1BHK');
insert into public.occupants (id, org_id, flat_id, name, kind) values
  ('00000000-0000-0000-0000-0000000000c3', '00000000-0000-0000-0000-0000000000c0', '00000000-0000-0000-0000-0000000000c2', 'A', 'TENANT');
insert into public.leases (id, org_id, flat_id, occupant_id, start_date, monthly_rent, due_day, grace_days) values
  ('00000000-0000-0000-0000-0000000000c4', '00000000-0000-0000-0000-0000000000c0', '00000000-0000-0000-0000-0000000000c2', '00000000-0000-0000-0000-0000000000c3', '2026-01-01', 10000, 5, 3);
insert into public.deposits (id, org_id, lease_id, amount) values
  ('00000000-0000-0000-0000-0000000000c5', '00000000-0000-0000-0000-0000000000c0', '00000000-0000-0000-0000-0000000000c4', 20000);
insert into public.invoices (id, org_id, flat_id, occupant_id, invoice_no, kind, period, issue_date, due_date, subtotal, total) values
  ('00000000-0000-0000-0000-0000000000c6', '00000000-0000-0000-0000-0000000000c0', '00000000-0000-0000-0000-0000000000c2', '00000000-0000-0000-0000-0000000000c3', 'I1', 'MONTHLY', '2026-11', '2026-11-01', '2026-11-05', 10000, 10000),
  ('00000000-0000-0000-0000-0000000000c7', '00000000-0000-0000-0000-0000000000c0', '00000000-0000-0000-0000-0000000000c2', '00000000-0000-0000-0000-0000000000c3', 'I2', 'MONTHLY', '2026-12', '2026-12-01', '2026-12-05', 10000, 10000);

insert into public.payments (org_id, deposit_id, type, amount, mode, source, gateway_payment_id)
values ('00000000-0000-0000-0000-0000000000c0', '00000000-0000-0000-0000-0000000000c5', 'DEPOSIT', 20000, 'ONLINE', 'RAZORPAY', 'pay_dep1');
select throws_ok($$insert into public.payments (org_id, deposit_id, type, amount, mode, source, gateway_payment_id)
  values ('00000000-0000-0000-0000-0000000000c0', '00000000-0000-0000-0000-0000000000c5', 'DEPOSIT', 20000, 'ONLINE', 'RAZORPAY', 'pay_dep1')$$,
  '23505', null, 'the same webhook twice cannot record the deposit twice');

select lives_ok($$insert into public.payments (org_id, invoice_id, type, amount, mode, source, gateway_payment_id) values
  ('00000000-0000-0000-0000-0000000000c0', '00000000-0000-0000-0000-0000000000c6', 'INVOICE', 10000, 'ONLINE', 'RAZORPAY', 'pay_all1'),
  ('00000000-0000-0000-0000-0000000000c0', '00000000-0000-0000-0000-0000000000c7', 'INVOICE', 5000, 'ONLINE', 'RAZORPAY', 'pay_all1')$$,
  'one "Pay all" payment still pays two bills');
select throws_ok($$insert into public.payments (org_id, invoice_id, type, amount, mode, source, gateway_payment_id) values
  ('00000000-0000-0000-0000-0000000000c0', '00000000-0000-0000-0000-0000000000c6', 'INVOICE', 1, 'ONLINE', 'RAZORPAY', 'pay_all1')$$,
  '23505', null, 'but never the same bill twice');

select * from finish();
rollback;
