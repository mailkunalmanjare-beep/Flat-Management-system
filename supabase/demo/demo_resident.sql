-- Dev-only resident demo on top of demo_30_tenants.sql. Run it twice:
--   1st run (before sign-in): invites tenant Meera Pillai (B-301) with v_email, adds 2 family invites, complaint chat
--     from the owner and a resolved complaint waiting for a rating.
--   2nd run (after v_email signed in on the resident web and the invite was accepted): notifications, one notice
--     marked read, the resident's own chat messages, a pending lease-renewal request.
-- Each part runs once; re-running is safe.
do $$
declare
  v_org uuid := '3a72bd32-4a6e-4eea-ac89-3506dbf518ef';
  v_email text := 'resident@example.com';  -- set to the resident's real sign-in email before running
  v_occ uuid; v_flat uuid; v_lease uuid; v_owner uuid; v_user uuid; v_cmp uuid; v_inv_nov uuid; v_inv_dec uuid; v_pay uuid;
begin
  select o.id, o.flat_id into v_occ, v_flat
    from public.occupants o join public.flats f on f.id = o.flat_id join public.blocks b on b.id = f.block_id
   where o.org_id = v_org and o.name = 'Meera Pillai' and b.name = 'B' and f.number = '301';
  if v_occ is null then raise exception 'run demo_30_tenants.sql first'; end if;
  select id into v_lease from public.leases where occupant_id = v_occ and status = 'ACTIVE';
  select id into v_owner from public.users where org_id = v_org and role = 'OWNER_ADMIN' order by created_at limit 1;
  select id into v_cmp from public.complaints where flat_id = v_flat and title = 'Low water pressure in bathroom';

  -- ── Part 1 ──────────────────────────────────────────────────────────────────────────────
  if not exists (select 1 from public.resident_invites where occupant_id = v_occ and relation = 'PRIMARY') then
    update public.occupants set email = v_email where id = v_occ;
    insert into public.resident_invites (org_id, occupant_id, flat_id, relation, name, email, phone, created_by)
    select v_org, v_occ, v_flat, 'PRIMARY', name, v_email, phone, v_owner from public.occupants where id = v_occ;
    insert into public.resident_invites (org_id, occupant_id, flat_id, relation, name, family_relation, email, phone, created_by) values
      (v_org, v_occ, v_flat, 'FAMILY', 'Suresh Pillai', 'Spouse', 'suresh.pillai@example.com', '+919812349101', v_owner),
      (v_org, v_occ, v_flat, 'FAMILY', 'Lakshmi Pillai', 'Parent', null, '+919812349102', v_owner);

    update public.complaints set preferred_visit = 'Weekdays after 6 pm' where id = v_cmp;
    insert into public.complaint_comments (org_id, complaint_id, author_id, body, internal, created_at) values
      (v_org, v_cmp, v_owner, 'Thanks Meera. Plumber Sunil will check the pressure valve.', false, now() - interval '3 days 20 hours'),
      (v_org, v_cmp, v_owner, 'Valve is fine; the bathroom line needs a new pressure pump. Part ordered.', false, now() - interval '1 day 4 hours'),
      (v_org, v_cmp, v_owner, 'Pump cost ₹3,800 — society pays, not the tenant.', true, now() - interval '1 day 3 hours');

    insert into public.complaints (org_id, property_id, flat_id, category, priority, title, description, status, resolved_at, created_at)
    select v_org, f.property_id, v_flat, 'ELECTRICAL', 'MEDIUM', 'Balcony light not working', 'Tube light in the balcony does not switch on.',
           'RESOLVED', now() - interval '2 days', now() - interval '8 days'
      from public.flats f where f.id = v_flat
    returning id into v_cmp;
    insert into public.complaint_comments (org_id, complaint_id, author_id, body, internal, status_change, created_at) values
      (v_org, v_cmp, v_owner, 'Electrician replaced the choke and tube. Please confirm and rate.', false, 'RESOLVED', now() - interval '2 days');
    raise notice 'part 1 done: invite for % created; sign in on the resident web with it, then run this again', v_email;
  end if;

  -- ── Part 2 ──────────────────────────────────────────────────────────────────────────────
  select uf.user_id into v_user from public.user_flats uf where uf.occupant_id = v_occ and uf.relation = 'PRIMARY';
  if v_user is null then
    raise notice 'part 2 waits: % has not signed in on the resident web yet', v_email; return;
  end if;
  if exists (select 1 from public.notifications where user_id = v_user) then
    raise notice 'part 2 already done'; return;
  end if;

  select id into v_inv_nov from public.invoices where occupant_id = v_occ and period = '2026-11';
  select id into v_inv_dec from public.invoices where occupant_id = v_occ and period = '2026-12';
  select id into v_pay from public.payments where invoice_id = v_inv_nov;
  select id into v_cmp from public.complaints where flat_id = v_flat and title = 'Low water pressure in bathroom';

  update public.complaints set raised_by = v_user where flat_id = v_flat;
  insert into public.complaint_comments (org_id, complaint_id, author_id, body, internal, created_at) values
    (v_org, v_cmp, v_user, 'Bathroom shower and tap have very low pressure since Monday.', false, now() - interval '4 days'),
    (v_org, v_cmp, v_user, 'Okay, I am home after 6 pm on weekdays.', false, now() - interval '3 days 18 hours'),
    (v_org, v_cmp, v_user, 'Any update on the pump? Still very slow.', false, now() - interval '5 hours');

  insert into public.notifications (org_id, user_id, type, title, body, data, read_at, created_at) values
    (v_org, v_user, 'BILL', 'November bill', '₹14,400 due by 5 Nov · INV for B-301', jsonb_build_object('invoice_id', v_inv_nov), now() - interval '34 days', now() - interval '35 days'),
    (v_org, v_user, 'PAYMENT', 'Payment received', '₹7,200 received for the November bill. Thank you!', jsonb_build_object('payment_id', v_pay), now() - interval '30 days', now() - interval '31 days'),
    (v_org, v_user, 'REMINDER', 'November bill overdue', '₹7,200 is still due for November. Please pay soon.', jsonb_build_object('invoice_id', v_inv_nov), null, now() - interval '20 days'),
    (v_org, v_user, 'BILL', 'December bill', '₹14,400 due by 5 Dec', jsonb_build_object('invoice_id', v_inv_dec), null, now() - interval '5 days'),
    (v_org, v_user, 'COMPLAINT', 'Balcony light fixed', 'Your complaint was marked resolved. Rate the work.', '{}'::jsonb, null, now() - interval '2 days'),
    (v_org, v_user, 'COMPLAINT', 'Update on low water pressure', 'New pressure pump ordered.', jsonb_build_object('complaint_id', v_cmp), null, now() - interval '1 day 4 hours'),
    (v_org, v_user, 'NOTICE', 'Annual general meeting – 14 Dec', 'AGM at the clubhouse, 6:30 pm.', '{}'::jsonb, null, now() - interval '1 day');

  insert into public.notice_reads (notice_id, user_id, org_id)
  select id, v_user, v_org from public.notices where org_id = v_org and title = 'Rent due on the 5th';

  insert into public.lease_requests (org_id, lease_id, flat_id, requested_by, type, requested_date, note, created_at)
  select v_org, v_lease, v_flat, v_user, 'RENEW', (end_date + interval '1 year')::date,
         'We would like to stay one more year. Please share the new rent.', now() - interval '3 days'
    from public.leases where id = v_lease;

  raise notice 'part 2 done';
end $$;
