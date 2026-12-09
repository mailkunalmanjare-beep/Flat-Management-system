-- pgTAP for 20261212090000: announcements are read-only, live, per plan; dismissals are private.
begin;
create extension if not exists pgtap with schema extensions;
select plan(5);

insert into public.plans (code, name) values ('FREE', 'Free'), ('PRO', 'Pro') on conflict do nothing;
insert into public.organizations (id, name, plan_code) values ('00000000-0000-0000-0000-0000000000a1', 'Org A', 'FREE');
insert into public.announcements (message, plan_code, ends_at) values
  ('everyone', null, now() + interval '1 day'),
  ('pro only', 'PRO', now() + interval '1 day'),
  ('ended', null, now() - interval '1 second');
update public.announcements set starts_at = now() - interval '2 days' where message = 'ended';

set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', gen_random_uuid(), 'role', 'authenticated',
  'org_id', '00000000-0000-0000-0000-0000000000a1', 'app_role', 'OWNER_ADMIN')::text, true);
select results_eq('select message from public.announcements', $$values ('everyone')$$, 'an owner sees live ones for their plan only');
select throws_ok($$insert into public.announcements (message, ends_at) values ('x', now() + interval '1 day')$$,
  '42501', null, 'apps cannot write announcements');
select is_empty('select * from public.announcement_dismissals', 'no one else''s dismissals');

select set_config('request.jwt.claims', json_build_object('sub', gen_random_uuid(), 'role', 'authenticated',
  'org_id', '00000000-0000-0000-0000-0000000000a1', 'app_role', 'RESIDENT')::text, true);
select is_empty('select * from public.announcements', 'residents do not see owner announcements');
reset role;
select throws_ok($$insert into public.announcements (message, ends_at, starts_at) values ('x', now(), now())$$,
  '23514', null, 'an announcement must end after it starts');

select * from finish();
rollback;
