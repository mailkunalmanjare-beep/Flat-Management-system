-- 0037: an advance is counted once, is private to its organization, and the dashboard says what to do today.
begin;
create extension if not exists pgtap with schema extensions;
select plan(9);
insert into public.plans (code, name) values ('FREE', 'Free') on conflict do nothing;
insert into public.organizations (id, name, plan_code) values ('00000000-0000-0000-0000-0000000000a1', 'A', 'FREE'), ('00000000-0000-0000-0000-0000000000b1', 'B', 'FREE');
insert into public.properties (id, org_id, name) values ('00000000-0000-0000-0000-0000000000a2', '00000000-0000-0000-0000-0000000000a1', 'PA'), ('00000000-0000-0000-0000-0000000000b2', '00000000-0000-0000-0000-0000000000b1', 'PB');
insert into public.flats (id, org_id, property_id, number, type) values ('00000000-0000-0000-0000-0000000000a3', '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a2', '1', '1BHK'), ('00000000-0000-0000-0000-0000000000b3', '00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-0000000000b2', '1', '1BHK');
insert into public.occupants (id, org_id, flat_id, kind, name) values ('00000000-0000-0000-0000-0000000000a4', '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a3', 'TENANT', 'Ravi'), ('00000000-0000-0000-0000-0000000000b4', '00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-0000000000b3', 'TENANT', 'Other');
insert into public.invoices (id, org_id, flat_id, occupant_id, invoice_no, kind, issue_date, due_date, total, status) values
  ('00000000-0000-0000-0000-0000000000a5', '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a3', '00000000-0000-0000-0000-0000000000a4', 'I1', 'ADHOC', '2026-01-01', '2026-01-05', 100, 'OVERDUE');
insert into public.payments (id, org_id, flat_id, occupant_id, type, mode, amount) values
  ('00000000-0000-0000-0000-0000000000a6', '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a3', '00000000-0000-0000-0000-0000000000a4', 'ADVANCE', 'CASH', 300),
  ('00000000-0000-0000-0000-0000000000b6', '00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-0000000000b3', '00000000-0000-0000-0000-0000000000b4', 'ADVANCE', 'CASH', 700);
insert into public.payments (org_id, flat_id, occupant_id, invoice_id, type, mode, amount, advance_id) values
  ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a3', '00000000-0000-0000-0000-0000000000a4', '00000000-0000-0000-0000-0000000000a5', 'INVOICE', 'ADVANCE', 100, '00000000-0000-0000-0000-0000000000a6');
select throws_ok($$insert into public.payments (org_id, invoice_id, type, mode, amount) values ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a5', 'INVOICE', 'ADVANCE', 1)$$, '23514', null, 'a bill paid from an advance names the advance');
select throws_ok($$insert into public.payments (org_id, type, mode, amount) values ('00000000-0000-0000-0000-0000000000a1', 'REFUND', 'CASH', 1)$$, '23514', null, 'a refund belongs to a deposit or an advance');
select throws_ok($$insert into public.payments (org_id, type, mode, amount) values ('00000000-0000-0000-0000-0000000000a1', 'ADVANCE', 'CASH', 1)$$, '23514', null, 'an advance belongs to a tenant');
set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', gen_random_uuid(), 'role', 'authenticated', 'org_id', '00000000-0000-0000-0000-0000000000a1', 'app_role', 'OWNER_ADMIN')::text, true);
select is((select array_agg(left_amount) from public.v_advance), array[200.00]::numeric[], 'what is left, and only the owner''s own');
select is((select sum(amount) from public.v_income), 300.00, 'the money is counted once');
select is((select (public.dashboard_summary(to_char(now() at time zone 'Asia/Kolkata', 'YYYY-MM')) ->> 'collected')::numeric), 300.00, 'also on the dashboard');
select is((select public.dashboard_summary('2026-12') -> 'todo'), '{"late": ["00000000-0000-0000-0000-0000000000a3"], "approve": 0, "meters": 0}'::jsonb, 'what to do today');
select is((select public.dashboard_summary('2026-12', '00000000-0000-0000-0000-0000000000b2') -> 'todo' -> 'late'), '[]'::jsonb, 'nothing of another organization');
select set_config('request.jwt.claims', json_build_object('sub', gen_random_uuid(), 'role', 'authenticated', 'org_id', '00000000-0000-0000-0000-0000000000a1', 'app_role', 'RESIDENT')::text, true);
select is((select count(*)::int from public.v_advance), 0, 'another tenant does not see it');
select * from finish();
rollback;
