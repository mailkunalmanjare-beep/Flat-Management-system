-- pgTAP for 0011 (Phase 2): a resident sees only their own flat and occupancy, never another flat,
-- an earlier tenant of the same flat, or another org; admin notes stay hidden; move-out cuts access;
-- invoices, replies and notices land in the notification centre.
begin;
create extension if not exists pgtap with schema extensions;
select plan(19);

-- ids: org A …a, org B …b; flat a1 (Priya, resident user …e1), flat a4 (Amit); earlier tenant Old on a1
insert into public.plans (code, name) values ('FREE', 'Free') on conflict do nothing;
insert into public.organizations (id, name) values
  ('00000000-0000-0000-0000-00000000000a', 'Org A'), ('00000000-0000-0000-0000-00000000000b', 'Org B');
insert into public.properties (id, org_id, name) values
  ('00000000-0000-0000-0000-0000000000a0', '00000000-0000-0000-0000-00000000000a', 'Tower A'),
  ('00000000-0000-0000-0000-0000000000b0', '00000000-0000-0000-0000-00000000000b', 'Tower B');
insert into public.flats (id, org_id, property_id, number, type) values
  ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a0', '101', '2BHK'),
  ('00000000-0000-0000-0000-0000000000a4', '00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a0', '102', '2BHK'),
  ('00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-00000000000b', '00000000-0000-0000-0000-0000000000b0', '101', '2BHK');
insert into public.occupants (id, org_id, flat_id, name, kind, status) values
  ('00000000-0000-0000-0000-0000000000a2', '00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a1', 'Priya', 'TENANT', 'ACTIVE'),
  ('00000000-0000-0000-0000-0000000000a9', '00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a1', 'Old', 'TENANT', 'MOVED_OUT'),
  ('00000000-0000-0000-0000-0000000000a5', '00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a4', 'Amit', 'TENANT', 'ACTIVE'),
  ('00000000-0000-0000-0000-0000000000b2', '00000000-0000-0000-0000-00000000000b', '00000000-0000-0000-0000-0000000000b1', 'Ravi', 'TENANT', 'ACTIVE');
insert into public.leases (org_id, flat_id, occupant_id, start_date, monthly_rent, due_day, grace_days) values
  ('00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a2', '2026-01-01', 15000, 5, 3),
  ('00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a4', '00000000-0000-0000-0000-0000000000a5', '2026-01-01', 12000, 5, 3);

insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000e1', 'priya@example.com');
insert into public.users (id, org_id, role, name, email, auth_method) values
  ('00000000-0000-0000-0000-0000000000e1', '00000000-0000-0000-0000-00000000000a', 'RESIDENT', 'Priya', 'priya@example.com', 'EMAIL');
insert into public.user_flats (user_id, flat_id, org_id, occupant_id, relation) values
  ('00000000-0000-0000-0000-0000000000e1', '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-00000000000a',
   '00000000-0000-0000-0000-0000000000a2', 'PRIMARY');

-- triggers: a new bill for Priya's flat notifies her; Amit's does not
insert into public.invoices (org_id, flat_id, occupant_id, invoice_no, kind, period, issue_date, due_date, subtotal, total) values
  ('00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a2', 'INV/1', 'MONTHLY', '2026-04', '2026-03-31', '2026-04-05', 15000, 15000),
  ('00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a9', 'INV/0', 'MONTHLY', '2025-12', '2025-11-30', '2025-12-05', 9000, 9000),
  ('00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a4', '00000000-0000-0000-0000-0000000000a5', 'INV/2', 'MONTHLY', '2026-04', '2026-03-31', '2026-04-05', 12000, 12000),
  ('00000000-0000-0000-0000-00000000000b', '00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-0000000000b2', 'INV/1', 'MONTHLY', '2026-04', '2026-03-31', '2026-04-05', 9000, 9000);
select is((select count(*)::int from public.notifications where type = 'BILL' and org_id = '00000000-0000-0000-0000-00000000000a'), 1,
  'P2-RNT-02: only the bill of Priya notifies her (not the earlier tenant, not flat 102)');

insert into public.complaints (id, org_id, property_id, flat_id, category, title) values
  ('00000000-0000-0000-0000-0000000000a6', '00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a0', '00000000-0000-0000-0000-0000000000a1', 'PLUMBING', 'Leak'),
  ('00000000-0000-0000-0000-0000000000a7', '00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a0', '00000000-0000-0000-0000-0000000000a4', 'PLUMBING', 'Other flat');
insert into public.complaint_comments (org_id, complaint_id, body, internal) values
  ('00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a6', 'Plumber coming at 5', false),
  ('00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a6', 'Charge tenant for this', true);
select is((select count(*)::int from public.notifications where type = 'COMPLAINT' and org_id = '00000000-0000-0000-0000-00000000000a'), 1, 'admin reply notifies; internal note does not');

insert into public.notices (id, org_id, title, body, audience, published_at) values
  ('00000000-0000-0000-0000-0000000000a8', '00000000-0000-0000-0000-00000000000a', 'Water cut', 'Tomorrow 10–2', 'ALL', now()),
  ('00000000-0000-0000-0000-0000000000b8', '00000000-0000-0000-0000-00000000000b', 'Org B news', 'x', 'ALL', now());
insert into public.notices (id, org_id, title, body, audience, published_at) values
  ('00000000-0000-0000-0000-0000000000a3', '00000000-0000-0000-0000-00000000000a', 'Flat 102 only', 'x', 'FLATS', now());
insert into public.notice_targets (notice_id, flat_id, org_id) values
  ('00000000-0000-0000-0000-0000000000a3', '00000000-0000-0000-0000-0000000000a4', '00000000-0000-0000-0000-00000000000a');
select is((select count(*)::int from public.notifications where type = 'NOTICE' and org_id = '00000000-0000-0000-0000-00000000000a'), 1, 'P2-ADM-05: org-wide notice notifies; a notice for flat 102 does not');

-- RLS as the resident ------------------------------------------------------------------------
set local role authenticated;
select set_config('request.jwt.claims', json_build_object(
  'sub', '00000000-0000-0000-0000-0000000000e1', 'role', 'authenticated',
  'org_id', '00000000-0000-0000-0000-00000000000a', 'app_role', 'RESIDENT')::text, true);

select results_eq('select number from public.flats', $$values ('101')$$, 'resident sees only their flat');
select results_eq('select name from public.occupants', $$values ('Priya')$$, 'resident sees only their own occupancy, not earlier tenants');
select results_eq('select invoice_no from public.invoices', $$values ('INV/1')$$, 'P2-RBL AC: only own bills (not other flats, earlier tenants or org B)');
select results_eq('select count(*)::int from public.leases', $$values (1)$$, 'only own lease');
select results_eq('select title from public.complaints', $$values ('Leak')$$, 'only complaints of own flat');
select results_eq('select body from public.complaint_comments', $$values ('Plumber coming at 5')$$, 'admin-only notes stay hidden');
select results_eq('select title from public.notices', $$values ('Water cut')$$, 'only notices addressed to them');
select results_eq('select count(*)::int from public.notifications', $$values (3)$$, 'own notifications');
select results_eq('select count(*)::int from public.properties', $$values (1)$$, 'own property');
select is_empty('select * from public.resident_invites', 'no admin read of invites');
select throws_ok($$insert into public.complaints (org_id, property_id, category, title) values
  ('00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-0000000000a0', 'OTHER', 'x')$$,
  '42501', null, 'apps cannot write complaints (Spring only)');
select throws_ok($$update public.notifications set read_at = now() returning id$$, '42501', null, 'apps cannot mark notifications read directly');

-- another resident of org A without linked flats sees nothing
select set_config('request.jwt.claims', json_build_object(
  'sub', gen_random_uuid(), 'role', 'authenticated',
  'org_id', '00000000-0000-0000-0000-00000000000a', 'app_role', 'RESIDENT')::text, true);
select is_empty('select * from public.invoices', 'unlinked resident sees no bills');

-- P2-RES-06: move-out removes access immediately --------------------------------------------
reset role;
update public.occupants set status = 'MOVED_OUT', moved_out_on = current_date where id = '00000000-0000-0000-0000-0000000000a2';
select is((select count(*)::int from public.user_flats where org_id = '00000000-0000-0000-0000-00000000000a'), 0, 'P2-RES-06: move-out deletes the flat link');
set local role authenticated;
select set_config('request.jwt.claims', json_build_object(
  'sub', '00000000-0000-0000-0000-0000000000e1', 'role', 'authenticated',
  'org_id', '00000000-0000-0000-0000-00000000000a', 'app_role', 'RESIDENT')::text, true);
select is_empty('select * from public.invoices', 'after move-out the resident sees no bills');
select is_empty('select * from public.flats', 'after move-out the resident sees no flat');

select * from finish();
rollback;
