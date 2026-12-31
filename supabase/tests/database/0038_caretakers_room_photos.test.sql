-- 0038: a caretaker reads nothing by themselves, whatever table; room photos belong to one organization and one tenant.
begin;
create extension if not exists pgtap with schema extensions;
select plan(7);
insert into public.plans (code, name) values ('FREE', 'Free') on conflict do nothing;
insert into auth.users (id) values ('00000000-0000-0000-0000-0000000000c1');
insert into public.organizations (id, name, plan_code) values ('00000000-0000-0000-0000-0000000000a1', 'A', 'FREE'), ('00000000-0000-0000-0000-0000000000b1', 'B', 'FREE');
insert into public.org_settings (org_id) values ('00000000-0000-0000-0000-0000000000a1') on conflict do nothing;
insert into public.users (id, org_id, role, name, auth_method) values ('00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-0000000000a1', 'CARETAKER', 'Raju', 'PHONE');
insert into public.caretakers (user_id, org_id, pin_hash) values ('00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-0000000000a1', 'x:y');
insert into public.properties (id, org_id, name) values ('00000000-0000-0000-0000-0000000000a2', '00000000-0000-0000-0000-0000000000a1', 'PA');
insert into public.flats (id, org_id, property_id, number, type) values ('00000000-0000-0000-0000-0000000000a3', '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a2', '1', '1BHK');
insert into public.occupants (id, org_id, flat_id, kind, name) values ('00000000-0000-0000-0000-0000000000a4', '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a3', 'TENANT', 'Ravi');
insert into public.leases (id, org_id, flat_id, occupant_id, start_date, due_day, grace_days, monthly_rent, deposit_amount) values ('00000000-0000-0000-0000-0000000000a7', '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a3', '00000000-0000-0000-0000-0000000000a4', '2026-01-01', 5, 3, 100, 0);
insert into public.invoices (id, org_id, flat_id, occupant_id, invoice_no, kind, issue_date, due_date, total) values ('00000000-0000-0000-0000-0000000000a5', '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a3', '00000000-0000-0000-0000-0000000000a4', 'I1', 'ADHOC', '2026-01-01', '2026-01-05', 100);
insert into public.payments (org_id, flat_id, invoice_id, type, mode, amount) values ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a3', '00000000-0000-0000-0000-0000000000a5', 'INVOICE', 'CASH', 50);
insert into public.expenses (org_id, property_id, category, amount, expense_date) values ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a2', 'REPAIR', 10, '2026-01-01');
insert into public.room_photos (org_id, lease_id, occupant_id, stage, place, file_key) values ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a7', '00000000-0000-0000-0000-0000000000a4', 'IN', 'FAN', 'rooms/a/1.jpg');
select throws_ok($$insert into public.room_photos (org_id, lease_id, occupant_id, stage, place, file_key) values ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000a7', '00000000-0000-0000-0000-0000000000a4', 'IN', 'CAR', 'k')$$, '23514', null, 'only known places');

-- every table and view with org_id that the apps may read
create function pg_temp.readable() returns text language plpgsql as $$
declare t text; n bigint; out text := '';
begin
  for t in select c.relname from pg_class c join pg_attribute a on a.attrelid = c.oid and a.attname = 'org_id' and not a.attisdropped
            where c.relnamespace = 'public'::regnamespace and c.relkind in ('r','v') and c.relname <> 'users' and has_table_privilege('authenticated', c.oid, 'select') order by 1 loop
    execute format('select count(*) from public.%I', t) into n;
    if n > 0 then out := out || t || ' '; end if;
  end loop;
  return out;
end $$;
grant execute on function pg_temp.readable() to authenticated;
set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-0000-0000-0000000000c1', 'role', 'authenticated', 'org_id', '00000000-0000-0000-0000-0000000000a1', 'app_role', 'CARETAKER')::text, true);
select is(pg_temp.readable(), '', 'a caretaker cannot read any table of the organization');
select is((select count(*)::int from public.users), 1, 'only their own name');
select is((select (public.dashboard_summary('2026-01') ->> 'collected')::numeric), 0::numeric, 'and no income');
select set_config('request.jwt.claims', json_build_object('sub', gen_random_uuid(), 'role', 'authenticated', 'org_id', '00000000-0000-0000-0000-0000000000a1', 'app_role', 'OWNER_ADMIN')::text, true);
select is((select count(*)::int from public.room_photos), 1, 'the owner sees the photos');
select throws_ok('select * from public.caretakers', '42501', null, 'password hashes are for the server only');
select set_config('request.jwt.claims', json_build_object('sub', gen_random_uuid(), 'role', 'authenticated', 'org_id', '00000000-0000-0000-0000-0000000000b1', 'app_role', 'OWNER_ADMIN')::text, true);
select is((select count(*)::int from public.room_photos), 0, 'another owner does not');
select * from finish();
rollback;
