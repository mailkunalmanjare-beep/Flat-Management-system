-- Demo data for ONE existing organization on a dev project (never prod). Made-up people, +91 98123 400xx numbers,
-- @example.com emails. Set v_org below. Re-running is a no-op (checks for the demo property).
-- Adds: "Rutej Park" (blocks A–C, 4 floors × 3 flats = 36 flats: 30 occupied, 5 vacant, 1 under maintenance),
-- 30 tenants with 12-month leases + deposits, Sep–Dec 2026 invoices (rent + maintenance + water) with payments:
-- Sep/Oct paid, Nov 3 unpaid + 3 part-paid (overdue), Dec 10 paid early and the rest unpaid;
-- expenses, 10 complaints (some with replies), 4 notices.
do $$
declare
  v_org uuid := '3a72bd32-4a6e-4eea-ac89-3506dbf518ef';
  v_prop uuid; v_blk uuid; v_flat uuid; v_occ uuid; v_lease uuid; v_dep uuid; v_inv uuid;
  v_rent numeric; v_maint numeric; v_total numeric; v_paid numeric; v_status text; v_type text;
  v_start date; v_issue date; v_paid_at timestamptz; v_n int; v_fy text; v_mode text;
  names text[] := array[
    'Aarav Mehta','Sneha Kulkarni','Rohit Deshpande','Pooja Nair','Vikram Joshi','Ananya Iyer','Karan Malhotra',
    'Neha Gupta','Siddharth Rao','Kavya Reddy','Aditya Pawar','Ritika Shah','Manish Patil','Divya Menon',
    'Arjun Bhosale','Meera Pillai','Rahul Chavan','Isha Agarwal','Nikhil Jadhav','Tanvi Kapoor','Omkar Gaikwad',
    'Shreya Banerjee','Yash Thakur','Priya Sawant','Harsh Verma','Aditi Kale','Kunal Shinde','Nisha Rane',
    'Saurabh Mishra','Gauri Deshmukh'];
  proofs text[] := array['AADHAAR','PAN','AADHAAR','DRIVING_LICENCE','AADHAAR','PASSPORT'];
  modes text[] := array['UPI','UPI','BANK','CASH','UPI','CHEQUE','ONLINE'];
  b int; fl int; k int; idx int := 0; i int := 0; p int;
begin
  if exists (select 1 from public.properties where org_id = v_org and name = 'Rutej Park') then
    raise notice 'demo data already loaded'; return;
  end if;

  insert into public.properties (org_id, name, address, city, state, pincode)
  values (v_org, 'Rutej Park', 'Survey No. 42, Wakad Road, Wakad', 'Pune', 'Maharashtra', '411057') returning id into v_prop;

  for b in 1..3 loop
    insert into public.blocks (org_id, property_id, name) values (v_org, v_prop, chr(64 + b)) returning id into v_blk;
    for fl in 1..4 loop
      for k in 1..3 loop
        idx := idx + 1;
        v_type := case k when 1 then '1BHK' when 2 then '2BHK' else '3BHK' end;
        -- every 6th flat is empty: 6 of 36 (one of them under maintenance)
        if idx % 6 = 0 then
          insert into public.flats (org_id, property_id, block_id, number, floor, type, area_sqft, status)
          values (v_org, v_prop, v_blk, (fl * 100 + k)::text, fl, v_type, case k when 1 then 600 when 2 then 950 else 1300 end,
                  case when idx = 18 then 'MAINTENANCE' else 'VACANT' end);
          continue;
        end if;

        i := i + 1;
        v_rent := case k when 1 then 12000 + (i % 4) * 1000 when 2 then 19000 + (i % 5) * 1000 else 28000 + (i % 4) * 1500 end;
        v_maint := case k when 1 then 2000 when 2 then 2500 else 3500 end;
        v_start := make_date(2026, 1 + i % 9, 1);   -- Jan–Sep starts → leases end Dec 2026 – Aug 2027

        insert into public.flats (org_id, property_id, block_id, number, floor, type, area_sqft, status)
        values (v_org, v_prop, v_blk, (fl * 100 + k)::text, fl, v_type, case k when 1 then 600 when 2 then 950 else 1300 end, 'OCCUPIED')
        returning id into v_flat;

        insert into public.occupants (org_id, flat_id, name, phone, email, kind, members_count, id_proof_type, id_proof_last4)
        values (v_org, v_flat, names[i], '+91981234' || lpad(i::text, 4, '0'),
                lower(replace(names[i], ' ', '.')) || '@example.com', 'TENANT', 1 + i % 5, proofs[1 + i % 6],
                lpad(((i * 7919) % 10000)::text, 4, '0'))
        returning id into v_occ;

        insert into public.leases (org_id, flat_id, occupant_id, start_date, end_date, monthly_rent, deposit_amount, rent_increase_pct)
        values (v_org, v_flat, v_occ, v_start, (v_start + interval '1 year' - interval '1 day')::date, v_rent, v_rent * 2, 5)
        returning id into v_lease;

        insert into public.flat_charges (org_id, flat_id, charge_type, calc, rate, label, active_from) values
          (v_org, v_flat, 'MAINTENANCE', 'FIXED', v_maint, 'Society maintenance', v_start),
          (v_org, v_flat, 'WATER', 'FIXED', 400, 'Water', v_start);

        -- deposit: 2 months' rent, received by bank transfer on the start date
        insert into public.deposits (org_id, lease_id, amount, received, status)
        values (v_org, v_lease, v_rent * 2, v_rent * 2, 'HELD') returning id into v_dep;
        v_fy := case when extract(month from v_start) >= 4
                     then extract(year from v_start)::int || '-' || lpad(((extract(year from v_start)::int + 1) % 100)::text, 2, '0')
                     else (extract(year from v_start)::int - 1) || '-' || lpad((extract(year from v_start)::int % 100)::text, 2, '0') end;
        v_n := public.next_number(v_org, 'RECEIPT', v_fy);
        insert into public.payments (org_id, deposit_id, occupant_id, flat_id, type, amount, mode, reference, paid_at, receipt_no)
        values (v_org, v_dep, v_occ, v_flat, 'DEPOSIT', v_rent * 2, 'BANK', 'NEFT' || (700000 + i), v_start + time '11:00',
                'RCP/' || v_fy || '/' || lpad(v_n::text, 4, '0'));

        -- monthly invoices Sep–Dec 2026
        for p in 9..12 loop
          v_issue := make_date(2026, p, 1);
          v_total := v_rent + v_maint + 400;
          v_paid := case
            when p in (9, 10) then v_total
            when p = 11 and i % 10 = 3 then 0                              -- unpaid, overdue
            when p = 11 and i % 10 = 6 then round(v_total / 2, -2)        -- half paid, overdue
            when p = 11 then v_total
            when p = 12 and i % 3 = 0 then v_total                         -- paid early
            else 0 end;
          v_status := case
            when v_paid = v_total then 'PAID'
            when p = 11 then 'OVERDUE'
            when v_paid > 0 then 'PARTIAL'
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
            v_mode := modes[1 + i % 7];
            v_paid_at := least(v_issue + (1 + i % 4), current_date - 1) + time '10:30';
            v_n := public.next_number(v_org, 'RECEIPT', '2026-27');
            insert into public.payments (org_id, invoice_id, occupant_id, flat_id, type, amount, mode, reference, paid_at, receipt_no)
            values (v_org, v_inv, v_occ, v_flat, 'INVOICE', v_paid, v_mode,
                    case v_mode when 'CASH' then null when 'CHEQUE' then 'CHQ ' || (340000 + i * 10 + p) else 'UTR' || (912000000 + i * 100 + p) end,
                    v_paid_at, 'RCP/2026-27/' || lpad(v_n::text, 4, '0'));
          end if;
        end loop;
      end loop;
    end loop;
  end loop;

  insert into public.expenses (org_id, property_id, category, amount, expense_date, vendor_name, note) values
    (v_org, v_prop, 'SECURITY',    18000, '2026-09-01', 'Shield Guards',     'Watchmen – September'),
    (v_org, v_prop, 'CLEANING',     8000, '2026-09-05', 'Swachh Services',   'Common area cleaning – September'),
    (v_org, v_prop, 'ELECTRICITY',  9450, '2026-09-12', 'MSEDCL',            'Common lights, lifts and pumps'),
    (v_org, v_prop, 'SECURITY',    18000, '2026-10-01', 'Shield Guards',     'Watchmen – October'),
    (v_org, v_prop, 'CLEANING',     8000, '2026-10-05', 'Swachh Services',   'Common area cleaning – October'),
    (v_org, v_prop, 'ELECTRICITY',  9980, '2026-10-12', 'MSEDCL',            'Common lights, lifts and pumps'),
    (v_org, v_prop, 'REPAIR',      12500, '2026-10-20', 'Otis Elevators',    'Lift B annual service'),
    (v_org, v_prop, 'SECURITY',    18000, '2026-11-01', 'Shield Guards',     'Watchmen – November'),
    (v_org, v_prop, 'CLEANING',     8000, '2026-11-05', 'Swachh Services',   'Common area cleaning – November'),
    (v_org, v_prop, 'ELECTRICITY', 10230, '2026-11-12', 'MSEDCL',            'Common lights, lifts and pumps'),
    (v_org, v_prop, 'WATER',        6500, '2026-11-18', 'Shree Tankers',     '2 water tankers during supply cut'),
    (v_org, v_prop, 'REPAIR',       4200, '2026-11-25', 'Sai Plumbing',      'Terrace tank valve replaced, Block C'),
    (v_org, v_prop, 'SALARY',      14000, '2026-11-30', 'Ramesh (gardener)', 'Gardener + housekeeping helper'),
    (v_org, v_prop, 'SECURITY',    18000, '2026-12-01', 'Shield Guards',     'Watchmen – December'),
    (v_org, v_prop, 'CLEANING',     8000, '2026-12-05', 'Swachh Services',   'Common area cleaning – December');

  with c as (
    insert into public.complaints (org_id, property_id, flat_id, category, priority, title, description, status, resolved_at, created_at)
    select v_org, v_prop, f.id, x.cat, x.pri, x.title, x.descr, x.st,
           case when x.st in ('RESOLVED', 'CLOSED') then now() - interval '1 day' end, now() - x.age
      from (values
        ('A','102','PLUMBING','HIGH','Kitchen sink leaking','Water dripping under the sink since morning.','OPEN', interval '5 hours'),
        ('A','202','ELECTRICAL','MEDIUM','Bedroom fan not working','Fan stopped after last night''s power cut.','IN_PROGRESS', interval '2 days'),
        ('A','401','CARPENTRY','LOW','Wardrobe door hinge loose','Left door of the wardrobe hangs open.','RESOLVED', interval '9 days'),
        ('B','202','APPLIANCE','URGENT','Geyser not heating','No hot water at all since yesterday.','OPEN', interval '3 hours'),
        ('B','103','PAINTING','LOW','Damp patch on living room wall','Paint peeling near the window after rains.','OPEN', interval '6 days'),
        ('B','301','PLUMBING','MEDIUM','Low water pressure in bathroom','Shower and tap pressure very low.','IN_PROGRESS', interval '4 days'),
        ('C','102','ELECTRICAL','HIGH','Sparking from kitchen switch board','Switch board sparks when the mixer is turned on.','RESOLVED', interval '12 days'),
        ('C','201','CLEANING','LOW','Garbage not collected on 3rd floor','Bins outside the flat not cleared for 2 days.','CLOSED', interval '15 days'),
        ('C','302','OTHER','MEDIUM','Parking slot taken by visitor','Visitor car parked in my slot C-302 twice this week.','OPEN', interval '1 day')
      ) x(blk, num, cat, pri, title, descr, st, age)
      join public.flats f on f.property_id = v_prop and f.number = x.num
      join public.blocks bl on bl.id = f.block_id and bl.name = x.blk
    returning id, status
  )
  insert into public.complaint_comments (org_id, complaint_id, body, internal, status_change)
  select v_org, c.id,
         case c.status when 'IN_PROGRESS' then 'Technician booked for tomorrow 11 am.'
                       when 'RESOLVED' then 'Fixed. Please confirm everything works now.'
                       else 'Housekeeping informed; bins cleared.' end,
         false, c.status
    from c where c.status in ('IN_PROGRESS', 'RESOLVED', 'CLOSED');

  insert into public.complaints (org_id, property_id, category, priority, title, description, status, created_at)
  values (v_org, v_prop, 'LIFT', 'HIGH', 'Block B lift stuck between floors', 'Common area: lift stopped between 2nd and 3rd floor.', 'OPEN', now() - interval '1 day');

  insert into public.notices (org_id, title, body, audience, property_id, channels, published_at) values
    (v_org, 'Rent due on the 5th', 'December rent and maintenance are due by 5 Dec. Pay by UPI or bank transfer and keep the reference.', 'ALL', null, '{}', now() - interval '6 days'),
    (v_org, 'Water supply off on Sunday', 'Tank cleaning on Sunday 10 am – 2 pm in all blocks. Please store water the night before.', 'PROPERTY', v_prop, '{}', now() - interval '2 days'),
    (v_org, 'Annual general meeting – 14 Dec', 'AGM at the clubhouse, 6:30 pm. Agenda: parking rules, lift AMC, painting of Block C.', 'PROPERTY', v_prop, '{}', now() - interval '1 day'),
    (v_org, 'Pest control this Saturday', 'Common areas and flats on request, 9 am – 1 pm. Tell the office if you want your flat done.', 'PROPERTY', v_prop, '{}', now() - interval '3 hours');

  raise notice 'demo data loaded: 30 tenants';
end $$;
