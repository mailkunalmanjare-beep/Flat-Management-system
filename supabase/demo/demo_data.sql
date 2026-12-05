-- Demo data for ONE existing organization on a dev project (never prod). Made-up people, +91 98xxx numbers.
-- Adds: 1 property (2 blocks, 8 flats), 6 tenants with leases + deposits, Oct–Dec 2026 invoices
-- (paid / partial / overdue / unpaid), payments with receipt numbers, expenses, complaints, notices.
-- Re-running is a no-op (checks for the demo property). Set the org id below.
do $$
declare
  v_org uuid := '400ff838-d5bb-45ea-aedc-4e53c7b96907';
  v_prop uuid; v_blk_a uuid; v_blk_b uuid;
  v_flat uuid; v_occ uuid; v_lease uuid; v_dep uuid; v_inv uuid;
  v_rent numeric; v_maint numeric; v_total numeric; v_paid numeric; v_status text;
  v_issue date; v_paid_at timestamptz; v_n int; v_fy text;
  modes text[] := array['UPI','BANK','CASH','UPI','CHEQUE','UPI'];
  t record; p int; i int;
begin
  if exists (select 1 from public.properties where org_id = v_org and name = 'Sunrise Residency') then
    raise notice 'demo data already loaded'; return;
  end if;

  insert into public.properties (org_id, name, address, city, state, pincode)
  values (v_org, 'Sunrise Residency', '14 Baner Road, Baner', 'Pune', 'Maharashtra', '411045') returning id into v_prop;
  insert into public.blocks (org_id, property_id, name) values (v_org, v_prop, 'A') returning id into v_blk_a;
  insert into public.blocks (org_id, property_id, name) values (v_org, v_prop, 'B') returning id into v_blk_b;

  -- vacant flats first (no tenant)
  insert into public.flats (org_id, property_id, block_id, number, floor, type, area_sqft, status) values
    (v_org, v_prop, v_blk_b, '201', 2, '2BHK', 900, 'VACANT'),
    (v_org, v_prop, v_blk_b, '202', 2, '3BHK', 1250, 'VACANT');

  i := 0;
  for t in select * from (values
      ('A','101',1,'1BHK', 600,'Rohan Kulkarni','+919812340001', 14000, date '2026-04-01', date '2027-03-31'),
      ('A','102',1,'2BHK', 950,'Priya Sharma',  '+919812340002', 22000, date '2026-01-01', date '2026-12-24'),
      ('A','201',2,'2BHK', 950,'Amit Deshmukh', '+919812340003', 21000, date '2026-06-01', date '2027-05-31'),
      ('A','202',2,'3BHK',1300,'Sneha Patil',   '+919812340004', 30000, date '2026-02-01', date '2027-01-25'),
      ('B','101',1,'2BHK', 900,'Vikram Joshi',  '+919812340005', 20000, date '2026-08-01', date '2027-07-31'),
      ('B','102',1,'1BHK', 580,'Neha Iyer',     '+919812340006', 13500, date '2026-09-01', date '2027-08-31')
    ) v(blk, num, floor, typ, area, name, phone, rent, start_d, end_d)
  loop
    i := i + 1;
    v_rent := t.rent;
    v_maint := case when t.typ = '3BHK' then 3500 else 2500 end;

    insert into public.flats (org_id, property_id, block_id, number, floor, type, area_sqft, status)
    values (v_org, v_prop, case t.blk when 'A' then v_blk_a else v_blk_b end, t.num, t.floor, t.typ, t.area, 'OCCUPIED')
    returning id into v_flat;

    insert into public.occupants (org_id, flat_id, name, phone, email, kind, members_count, id_proof_type, id_proof_last4)
    values (v_org, v_flat, t.name, t.phone, lower(replace(t.name, ' ', '.')) || '@example.com', 'TENANT', 1 + i % 4, 'AADHAAR',
            lpad((1000 + i * 1111)::text, 4, '0'))
    returning id into v_occ;

    insert into public.leases (org_id, flat_id, occupant_id, start_date, end_date, monthly_rent, deposit_amount, rent_increase_pct)
    values (v_org, v_flat, v_occ, t.start_d, t.end_d, v_rent, v_rent * 2, 5)
    returning id into v_lease;

    insert into public.flat_charges (org_id, flat_id, charge_type, calc, rate, label, active_from) values
      (v_org, v_flat, 'MAINTENANCE', 'FIXED', v_maint, 'Society maintenance', t.start_d),
      (v_org, v_flat, 'WATER', 'FIXED', 400, 'Water', t.start_d);

    -- deposit, fully received by bank transfer on the start date
    insert into public.deposits (org_id, lease_id, amount, received, status)
    values (v_org, v_lease, v_rent * 2, v_rent * 2, 'HELD') returning id into v_dep;
    v_fy := case when extract(month from t.start_d) >= 4
                 then extract(year from t.start_d)::int || '-' || lpad(((extract(year from t.start_d)::int + 1) % 100)::text, 2, '0')
                 else (extract(year from t.start_d)::int - 1) || '-' || lpad((extract(year from t.start_d)::int % 100)::text, 2, '0') end;
    v_n := public.next_number(v_org, 'RECEIPT', v_fy);
    insert into public.payments (org_id, deposit_id, occupant_id, flat_id, type, amount, mode, reference, paid_at, receipt_no)
    values (v_org, v_dep, v_occ, v_flat, 'DEPOSIT', v_rent * 2, 'BANK', 'NEFT' || (700000 + i), t.start_d + time '11:00',
            'RCP/' || v_fy || '/' || lpad(v_n::text, 4, '0'));

    -- monthly invoices Oct, Nov, Dec 2026
    for p in 10..12 loop
      v_issue := make_date(2026, p, 1);
      v_total := v_rent + v_maint + 400;
      v_paid := case
        when p = 10 then v_total
        when p = 11 and i = 2 then 10000            -- partial, now overdue
        when p = 11 and i = 5 then 0                -- unpaid, overdue
        when p = 11 then v_total
        when p = 12 and i in (1, 6) then v_total    -- paid early
        else 0 end;
      v_status := case
        when v_paid = v_total then 'PAID'
        when p = 11 then 'OVERDUE'
        else 'UNPAID' end;
      v_n := public.next_number(v_org, 'INVOICE', '2026-27');
      insert into public.invoices (org_id, flat_id, occupant_id, lease_id, invoice_no, kind, period, issue_date, due_date,
                                   subtotal, total, amount_paid, status)
      values (v_org, v_flat, v_occ, v_lease, 'INV/2026-27/' || lpad(v_n::text, 4, '0'), 'MONTHLY', to_char(v_issue, 'YYYY-MM'),
              v_issue, v_issue + 4, v_total, v_total, v_paid, v_status)
      returning id into v_inv;
      insert into public.invoice_items (org_id, invoice_id, charge_type, description, rate, amount) values
        (v_org, v_inv, 'RENT', 'Rent ' || to_char(v_issue, 'Mon YYYY'), v_rent, v_rent),
        (v_org, v_inv, 'MAINTENANCE', 'Society maintenance', v_maint, v_maint),
        (v_org, v_inv, 'WATER', 'Water', 400, 400);

      if v_paid > 0 then
        v_paid_at := least(v_issue + (1 + i % 4), date '2026-12-03') + time '10:30';
        v_n := public.next_number(v_org, 'RECEIPT', '2026-27');
        insert into public.payments (org_id, invoice_id, occupant_id, flat_id, type, amount, mode, reference, paid_at, receipt_no)
        values (v_org, v_inv, v_occ, v_flat, 'INVOICE', v_paid, modes[i],
                case modes[i] when 'CASH' then null when 'CHEQUE' then 'CHQ ' || (340000 + i * 10 + p) else 'UTR' || (912000000 + i * 100 + p) end,
                v_paid_at, 'RCP/2026-27/' || lpad(v_n::text, 4, '0'));
      end if;
    end loop;
  end loop;

  insert into public.expenses (org_id, property_id, category, amount, expense_date, vendor_name, note) values
    (v_org, v_prop, 'CLEANING',     6000, '2026-10-05', 'Swachh Services', 'Common area cleaning – October'),
    (v_org, v_prop, 'ELECTRICITY',  4820, '2026-10-12', 'MSEDCL',          'Common lights and lift'),
    (v_org, v_prop, 'REPAIR',       3500, '2026-11-08', 'Sai Plumbing',    'Terrace tank valve replaced'),
    (v_org, v_prop, 'SECURITY',    15000, '2026-11-01', 'Shield Guards',   'Watchman – November'),
    (v_org, v_prop, 'ELECTRICITY',  5110, '2026-11-12', 'MSEDCL',          'Common lights and lift'),
    (v_org, v_prop, 'SECURITY',    15000, '2026-12-01', 'Shield Guards',   'Watchman – December');

  with c as (
    insert into public.complaints (org_id, property_id, flat_id, category, priority, title, description, status, resolved_at, created_at)
    select v_org, v_prop, f.id, x.cat, x.pri, x.title, x.descr, x.st,
           case when x.st = 'RESOLVED' then now() - interval '1 day' end, now() - x.age
      from (values
        ('A','102','PLUMBING','HIGH','Kitchen sink leaking','Water dripping under the sink since morning.','OPEN', interval '1 day'),
        ('A','201','ELECTRICAL','MEDIUM','Bedroom fan not working','Fan stopped after a power cut.','IN_PROGRESS', interval '3 days'),
        ('B','101','CARPENTRY','LOW','Wardrobe door hinge loose','','RESOLVED', interval '9 days'),
        ('A','202','APPLIANCE','URGENT','Geyser not heating','No hot water at all.','OPEN', interval '4 hours')
      ) x(blk, num, cat, pri, title, descr, st, age)
      join public.flats f on f.property_id = v_prop and f.number = x.num
      join public.blocks b on b.id = f.block_id and b.name = x.blk
    returning id, status
  )
  insert into public.complaint_comments (org_id, complaint_id, body, internal, status_change)
  select v_org, c.id,
         case c.status when 'IN_PROGRESS' then 'Electrician booked for tomorrow 11 am.' else 'Hinge replaced and door aligned.' end,
         false, c.status
    from c where c.status in ('IN_PROGRESS', 'RESOLVED');

  insert into public.complaints (org_id, property_id, category, priority, title, description, status, created_at)
  values (v_org, v_prop, 'LIFT', 'HIGH', 'Lift stuck on 2nd floor', 'Common area: lift stops between floors.', 'OPEN', now() - interval '2 days');

  insert into public.notices (org_id, title, body, audience, property_id, channels, published_at) values
    (v_org, 'Water supply off on Sunday', 'Tank cleaning on Sunday 10 am – 2 pm. Please store water.', 'PROPERTY', v_prop, '{}', now() - interval '2 days'),
    (v_org, 'Rent due on the 5th', 'December rent and maintenance are due by 5 Dec. Pay by UPI or bank transfer.', 'ALL', null, '{}', now() - interval '3 days');

  raise notice 'demo data loaded';
end $$;
