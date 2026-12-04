-- Local / CI demo data only (`supabase db reset`). Never run against staging or prod. No real people.
-- A login is not seeded: sign up in the admin website, then (local only) attach yourself to the demo org with
--   update public.users set org_id = '00000000-0000-4000-8000-000000000001', role = 'OWNER_ADMIN' where id = auth.uid-of-you;

insert into public.organizations (id, name, plan_code, plan_valid_till)
values ('00000000-0000-4000-8000-000000000001', 'Demo Rentals', 'PRO', current_date + 14)
on conflict (id) do nothing;

insert into public.org_settings (org_id, due_day, lead_days, grace_days, late_fee_type, late_fee_value, upi_id)
values ('00000000-0000-4000-8000-000000000001', 5, 5, 3, 'PERCENT', 2, 'demo@upi')
on conflict (org_id) do nothing;

insert into public.properties (id, org_id, name, address, city, state, pincode)
values ('00000000-0000-4000-8000-000000000101', '00000000-0000-4000-8000-000000000001',
        'Sunrise Apartments', '12 Demo Road', 'Pune', 'Maharashtra', '411001')
on conflict (id) do nothing;

insert into public.blocks (id, org_id, property_id, name)
values ('00000000-0000-4000-8000-000000000201', '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000101', 'A')
on conflict (id) do nothing;

insert into public.flats (org_id, property_id, block_id, number, floor, type, area_sqft)
select '00000000-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000101', '00000000-0000-4000-8000-000000000201',
       n::text, n / 100, t, a
  from (values (101, '1BHK', 550), (102, '2BHK', 850), (201, '2BHK', 850), (202, '3BHK', 1200)) v(n, t, a)
on conflict do nothing;
