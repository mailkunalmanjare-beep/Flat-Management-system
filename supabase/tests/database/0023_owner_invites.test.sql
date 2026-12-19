-- pgTAP for 20261213090000: owner invites are invisible to app users; one open invite per email / mobile.
begin;
create extension if not exists pgtap with schema extensions;
select plan(3);

insert into public.plans (code, name) values ('PRO', 'Pro') on conflict do nothing;
insert into public.owner_invites (name, email, plan_code) values ('Asha', 'asha@test.local', 'PRO');

set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', gen_random_uuid(), 'role', 'authenticated',
  'org_id', gen_random_uuid(), 'app_role', 'OWNER_ADMIN')::text, true);
select throws_ok('select * from public.owner_invites', '42501', null, 'owners cannot read invites');
reset role;
select throws_ok($$insert into public.owner_invites (name, email, plan_code) values ('Asha 2', 'asha@test.local', 'PRO')$$,
  '23505', null, 'one open invite per email');
select throws_ok($$insert into public.owner_invites (name, plan_code) values ('Nobody', 'PRO')$$,
  '23514', null, 'an invite needs an email or a mobile');

select * from finish();
rollback;
