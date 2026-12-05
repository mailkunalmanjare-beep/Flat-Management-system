-- pgTAP for 0009 (ADR-025): no org claims in the token → RLS uses the caller's own users row.
begin;
create extension if not exists pgtap with schema extensions;
select plan(4);

insert into public.plans (code, name) values ('FREE', 'Free') on conflict do nothing;
insert into public.organizations (id, name) values
  ('00000000-0000-0000-0000-00000000000a', 'Org A'), ('00000000-0000-0000-0000-00000000000b', 'Org B');
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a9', 'fallback-a@example.test'),
  ('00000000-0000-0000-0000-0000000000c9', 'fallback-off@example.test');
insert into public.users (id, org_id, role, name, auth_method, active) values
  ('00000000-0000-0000-0000-0000000000a9', '00000000-0000-0000-0000-00000000000a', 'OWNER_ADMIN', 'A', 'EMAIL', true),
  ('00000000-0000-0000-0000-0000000000c9', '00000000-0000-0000-0000-00000000000a', 'OWNER_ADMIN', 'Off', 'EMAIL', false);
insert into public.properties (org_id, name) values
  ('00000000-0000-0000-0000-00000000000a', 'Tower A'), ('00000000-0000-0000-0000-00000000000b', 'Tower B');

set local role authenticated;
-- token without org_id / app_role (hook not enabled)
select set_config('request.jwt.claims', json_build_object(
  'sub', '00000000-0000-0000-0000-0000000000a9', 'role', 'authenticated')::text, true);
select is(public.auth_org(), '00000000-0000-0000-0000-00000000000a'::uuid, 'org comes from the users row');
select results_eq('select name from public.properties', $$values ('Tower A')$$, 'owner A still sees only org A');

-- a claim always wins over the row
select set_config('request.jwt.claims', json_build_object(
  'sub', '00000000-0000-0000-0000-0000000000a9', 'role', 'authenticated',
  'org_id', '00000000-0000-0000-0000-00000000000b', 'app_role', 'OWNER_ADMIN')::text, true);
select is(public.auth_org(), '00000000-0000-0000-0000-00000000000b'::uuid, 'claim wins over the row');

-- deactivated user: nothing
select set_config('request.jwt.claims', json_build_object(
  'sub', '00000000-0000-0000-0000-0000000000c9', 'role', 'authenticated')::text, true);
select is_empty('select * from public.properties', 'a deactivated user sees nothing');

select * from finish();
rollback;
