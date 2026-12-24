-- 0033: a flat can be a single room; unknown types are still refused.
begin;
create extension if not exists pgtap with schema extensions;
select plan(2);
insert into public.plans (code, name) values ('FREE', 'Free') on conflict do nothing;
insert into public.organizations (id, name, plan_code) values ('00000000-0000-0000-0000-0000000000f0', 'Rooms', 'FREE');
insert into public.properties (id, org_id, name) values ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-0000000000f0', 'Chawl');
select lives_ok($$insert into public.flats (org_id, property_id, number, type)
  values ('00000000-0000-0000-0000-0000000000f0', '00000000-0000-0000-0000-0000000000f1', 'S1', 'ROOM')$$, 'a single room is saved');
select throws_ok($$insert into public.flats (org_id, property_id, number, type)
  values ('00000000-0000-0000-0000-0000000000f0', '00000000-0000-0000-0000-0000000000f1', 'S2', 'VILLA')$$, '23514', null, 'an unknown type is refused');
select * from finish();
rollback;
