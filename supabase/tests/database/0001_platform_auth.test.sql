-- pgTAP for migration 0001: org isolation, app roles cannot write, token hook claims.
-- Run: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
select plan(11);

-- fixtures (as postgres) ----------------------------------------------------
insert into public.plans (code, name) values ('FREE', 'Free') on conflict do nothing;
insert into public.organizations (id, name) values
  ('00000000-0000-0000-0000-00000000000a', 'Org A'),
  ('00000000-0000-0000-0000-00000000000b', 'Org B');
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'owner-a@test.local'),
  ('00000000-0000-0000-0000-0000000000b1', 'owner-b@test.local');
insert into public.users (id, org_id, role, name, email, auth_method) values
  ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-00000000000a', 'OWNER_ADMIN', 'Owner A', 'owner-a@test.local', 'EMAIL'),
  ('00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-00000000000b', 'OWNER_ADMIN', 'Owner B', 'owner-b@test.local', 'EMAIL');
insert into public.org_settings (org_id) values
  ('00000000-0000-0000-0000-00000000000a'), ('00000000-0000-0000-0000-00000000000b');

-- token hook ------------------------------------------------------------------
select is(
  public.custom_access_token_hook(jsonb_build_object(
    'user_id', '00000000-0000-0000-0000-0000000000a1',
    'claims', jsonb_build_object('role', 'authenticated'))) -> 'claims',
  jsonb_build_object('role', 'authenticated', 'org_id', '00000000-0000-0000-0000-00000000000a',
                     'app_role', 'OWNER_ADMIN', 'user_id', '00000000-0000-0000-0000-0000000000a1'),
  'hook adds org_id, app_role, user_id and keeps role = authenticated');

select is(
  public.custom_access_token_hook(jsonb_build_object(
    'user_id', gen_random_uuid(), 'claims', jsonb_build_object('role', 'authenticated'))) -> 'claims',
  jsonb_build_object('role', 'authenticated'),
  'user without a public.users row gets no business claims');

select is(public.next_number('00000000-0000-0000-0000-00000000000a', 'INVOICE', '2026-27'), 1, 'first invoice number is 1');
select is(public.next_number('00000000-0000-0000-0000-00000000000a', 'INVOICE', '2026-27'), 2, 'next invoice number is 2');

-- act as owner A -------------------------------------------------------------
set local role authenticated;
select set_config('request.jwt.claims', json_build_object(
  'sub', '00000000-0000-0000-0000-0000000000a1', 'role', 'authenticated',
  'org_id', '00000000-0000-0000-0000-00000000000a', 'app_role', 'OWNER_ADMIN')::text, true);

select results_eq('select name from public.organizations', $$values ('Org A')$$, 'owner A sees only org A');
select results_eq('select name from public.users', $$values ('Owner A')$$, 'owner A sees only org A users');
select results_eq('select org_id from public.org_settings',
  $$values ('00000000-0000-0000-0000-00000000000a'::uuid)$$, 'owner A sees only org A settings');
select throws_ok('select * from public.number_sequences', '42501', null, 'apps cannot read number sequences');

select throws_ok($$insert into public.organizations (name) values ('Hack')$$, '42501', null, 'apps cannot insert');
select throws_ok($$update public.users set name = 'x' returning id$$, '42501', null, 'apps cannot update');
select throws_ok($$select public.next_number('00000000-0000-0000-0000-00000000000a', 'INVOICE', '2026-27')$$,
  '42501', null, 'apps cannot call next_number');

select * from finish();
rollback;
