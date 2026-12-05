-- 0011 Phase 2 resident app (PRD §7, database.md §6, ADR-026).
-- New: resident_invites, user_flats, notifications, notice_reads, lease_requests; complaint rating columns.
-- Read rules for RESIDENT on the Phase 1 tables. Writes stay with Spring (CLAUDE.md rule 1);
-- the triggers below only fan out in-app notifications and cut access on move-out.

-- ── Tables ──────────────────────────────────────────────────────────────────────────────

-- P2-RES-01/04/05: one row per invite. relation FAMILY = a family member added by the primary resident.
-- A resident signs in (Google / email / phone) and Spring matches their email or phone to a pending invite.
create table public.resident_invites (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id),
  occupant_id uuid not null references public.occupants(id),
  flat_id uuid not null references public.flats(id),
  relation text not null default 'PRIMARY' check (relation in ('PRIMARY','FAMILY')),
  name text not null,
  family_relation text,                                            -- 'Spouse', 'Son' … (FAMILY only)
  email text check (email is null or email ~ '^[^@\s]+@[^@\s]+\.[^@\s]+$'),
  phone text check (phone is null or phone ~ '^\+91[6-9][0-9]{9}$'),
  expires_at timestamptz not null default now() + interval '7 days',
  sent_count int not null default 1,
  accepted_at timestamptz, accepted_by uuid references public.users(id),
  revoked_at timestamptz,
  created_by uuid, created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  check (email is not null or phone is not null)
);
create index resident_invites_org_idx on public.resident_invites (org_id, created_at desc);
create index resident_invites_email_idx on public.resident_invites (lower(email)) where accepted_at is null and revoked_at is null;
create index resident_invites_phone_idx on public.resident_invites (phone) where accepted_at is null and revoked_at is null;

-- P2-RES-03: which flats a resident user can see. The RLS source for every resident read.
create table public.user_flats (
  user_id uuid not null references public.users(id),
  flat_id uuid not null references public.flats(id),
  org_id uuid not null references public.organizations(id),
  occupant_id uuid not null references public.occupants(id),
  relation text not null check (relation in ('PRIMARY','FAMILY')),
  invite_id uuid references public.resident_invites(id),
  created_at timestamptz not null default now(),
  primary key (user_id, flat_id)
);
create index user_flats_occupant_idx on public.user_flats (occupant_id);

-- P2-RNT-03: in-app notification centre (live via Realtime).
create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id),
  user_id uuid not null references public.users(id),
  type text not null check (type in ('BILL','PAYMENT','REMINDER','NOTICE','COMPLAINT','LEASE','DOCUMENT')),
  title text not null, body text,
  data jsonb not null default '{}',                               -- {"invoice_id": "..."} etc. for deep links
  read_at timestamptz,
  created_at timestamptz not null default now()
);
create index notifications_user_idx on public.notifications (user_id, created_at desc);

-- P2-RNT-01: read status per notice per user.
create table public.notice_reads (
  notice_id uuid not null references public.notices(id) on delete cascade,
  user_id uuid not null references public.users(id),
  org_id uuid not null references public.organizations(id),
  read_at timestamptz not null default now(),
  primary key (notice_id, user_id)
);

-- P2-RNT-05 / P2-ADM-02: renewal and notice-to-vacate requests.
create table public.lease_requests (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id),
  lease_id uuid not null references public.leases(id),
  flat_id uuid not null references public.flats(id),
  requested_by uuid not null references public.users(id),
  type text not null check (type in ('RENEW','VACATE')),
  requested_date date not null,                                    -- new end date (RENEW) or move-out date (VACATE)
  note text check (length(note) <= 1000),
  status text not null default 'PENDING' check (status in ('PENDING','APPROVED','REJECTED','CANCELLED')),
  decision_note text, decided_by uuid references public.users(id), decided_at timestamptz,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index lease_requests_org_idx on public.lease_requests (org_id, status, created_at desc);
-- one open request per lease at a time
create unique index lease_requests_open_uq on public.lease_requests (lease_id) where status = 'PENDING';

-- P2-RCM-03: rating after resolution (one per complaint, so columns instead of a table).
alter table public.complaints
  add column rating int check (rating between 1 and 5),
  add column feedback text check (length(feedback) <= 1000);

create trigger resident_invites_updated_at before update on public.resident_invites for each row execute function public.set_updated_at();
create trigger lease_requests_updated_at  before update on public.lease_requests  for each row execute function public.set_updated_at();

-- ── Helpers: the caller's flats / occupants / properties ───────────────────────────────
-- security definer: user_flats has RLS of its own; these return only the caller's rows.

create or replace function public.my_flats() returns setof uuid
language sql stable security definer set search_path = '' as $$
  select flat_id from public.user_flats where user_id = auth.uid() $$;

create or replace function public.my_occupants() returns setof uuid
language sql stable security definer set search_path = '' as $$
  select occupant_id from public.user_flats where user_id = auth.uid() $$;

create or replace function public.my_properties() returns setof uuid
language sql stable security definer set search_path = '' as $$
  select f.property_id from public.user_flats uf join public.flats f on f.id = uf.flat_id where uf.user_id = auth.uid() $$;

create or replace function public.is_resident() returns boolean
language sql stable set search_path = '' as $$ select public.auth_role() = 'RESIDENT' $$;

-- ── RLS ─────────────────────────────────────────────────────────────────────────────────

alter table public.resident_invites enable row level security;
alter table public.user_flats       enable row level security;
alter table public.notifications    enable row level security;
alter table public.notice_reads     enable row level security;
alter table public.lease_requests   enable row level security;

-- admins: their org (same pattern as Phase 1)
create policy resident_invites_admin_read on public.resident_invites for select to authenticated
  using (org_id = public.auth_org() and public.auth_role() in ('OWNER_ADMIN','SUB_ADMIN'));
create policy user_flats_admin_read on public.user_flats for select to authenticated
  using (org_id = public.auth_org() and public.auth_role() in ('OWNER_ADMIN','SUB_ADMIN'));
create policy notice_reads_admin_read on public.notice_reads for select to authenticated
  using (org_id = public.auth_org() and public.auth_role() in ('OWNER_ADMIN','SUB_ADMIN'));
create policy lease_requests_admin_read on public.lease_requests for select to authenticated
  using (org_id = public.auth_org() and public.auth_role() in ('OWNER_ADMIN','SUB_ADMIN'));

-- everyone: their own notifications
create policy notifications_own_read on public.notifications for select to authenticated
  using (user_id = auth.uid());

-- residents: own rows / own flats (database.md §5)
create policy user_flats_resident_read on public.user_flats for select to authenticated
  using (user_id = auth.uid());
create policy resident_invites_family_read on public.resident_invites for select to authenticated
  using (public.is_resident() and org_id = public.auth_org() and relation = 'FAMILY'
         and occupant_id in (select public.my_occupants()));
create policy notice_reads_resident_read on public.notice_reads for select to authenticated
  using (user_id = auth.uid());
create policy lease_requests_resident_read on public.lease_requests for select to authenticated
  using (public.is_resident() and org_id = public.auth_org() and flat_id in (select public.my_flats()));

create policy properties_resident_read on public.properties for select to authenticated
  using (public.is_resident() and org_id = public.auth_org() and id in (select public.my_properties()));
create policy blocks_resident_read on public.blocks for select to authenticated
  using (public.is_resident() and org_id = public.auth_org() and property_id in (select public.my_properties()));
create policy flats_resident_read on public.flats for select to authenticated
  using (public.is_resident() and org_id = public.auth_org() and id in (select public.my_flats()));
create policy org_settings_resident_read on public.org_settings for select to authenticated
  using (public.is_resident() and org_id = public.auth_org());   -- UPI / bank details to pay, partial payments flag

-- only the resident's own occupancy, not earlier tenants of the same flat
create policy occupants_resident_read on public.occupants for select to authenticated
  using (public.is_resident() and org_id = public.auth_org() and id in (select public.my_occupants()));
create policy leases_resident_read on public.leases for select to authenticated
  using (public.is_resident() and org_id = public.auth_org() and occupant_id in (select public.my_occupants()));
create policy deposits_resident_read on public.deposits for select to authenticated
  using (public.is_resident() and org_id = public.auth_org() and lease_id in (select id from public.leases));
create policy occupant_documents_resident_read on public.occupant_documents for select to authenticated
  using (public.is_resident() and org_id = public.auth_org() and deleted_at is null
         and occupant_id in (select public.my_occupants()));

create policy invoices_resident_read on public.invoices for select to authenticated
  using (public.is_resident() and org_id = public.auth_org() and status <> 'CANCELLED'
         and occupant_id in (select public.my_occupants()));
create policy invoice_items_resident_read on public.invoice_items for select to authenticated
  using (public.is_resident() and org_id = public.auth_org() and invoice_id in (select id from public.invoices));
create policy payments_resident_read on public.payments for select to authenticated
  using (public.is_resident() and org_id = public.auth_org() and occupant_id in (select public.my_occupants()));

create policy complaints_resident_read on public.complaints for select to authenticated
  using (public.is_resident() and org_id = public.auth_org() and deleted_at is null
         and (raised_by = auth.uid() or flat_id in (select public.my_flats())));
create policy complaint_attachments_resident_read on public.complaint_attachments for select to authenticated
  using (public.is_resident() and org_id = public.auth_org() and complaint_id in (select id from public.complaints));
-- admin-only notes (internal) stay hidden
create policy complaint_comments_resident_read on public.complaint_comments for select to authenticated
  using (public.is_resident() and org_id = public.auth_org() and not internal
         and complaint_id in (select id from public.complaints));

create policy notices_resident_read on public.notices for select to authenticated
  using (public.is_resident() and org_id = public.auth_org() and deleted_at is null and published_at is not null
         and (audience = 'ALL'
              or (audience = 'PROPERTY' and property_id in (select public.my_properties()))
              or (audience = 'FLATS' and exists (select 1 from public.notice_targets t
                                                 where t.notice_id = notices.id and t.flat_id in (select public.my_flats())))));

-- ── Triggers ────────────────────────────────────────────────────────────────────────────

-- P2-RES-06: moving out removes app access to that flat immediately, and open invites die with it.
create or replace function public.fn_occupant_moved_out() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.status = 'MOVED_OUT' and old.status <> 'MOVED_OUT' then
    delete from public.user_flats where occupant_id = new.id;
    update public.resident_invites set revoked_at = now()
     where occupant_id = new.id and accepted_at is null and revoked_at is null;
  end if;
  return new;
end $$;
create trigger occupants_moved_out after update of status on public.occupants
  for each row execute function public.fn_occupant_moved_out();

-- P2-RNT-02/03, P2-ADM-05: one notification row per linked resident of a flat.
-- p_occupant: only that occupant's logins (a bill of an earlier tenant does not reach the new one)
create or replace function public.notify_flat(p_flat uuid, p_type text, p_title text, p_body text, p_data jsonb, p_occupant uuid default null)
returns void language sql security definer set search_path = '' as $$
  insert into public.notifications (org_id, user_id, type, title, body, data)
  select uf.org_id, uf.user_id, p_type, p_title, p_body, p_data from public.user_flats uf
   where uf.flat_id = p_flat and (p_occupant is null or uf.occupant_id = p_occupant) $$;

create or replace function public.fn_notify_invoice() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform public.notify_flat(new.flat_id, 'BILL', 'New bill ' || new.invoice_no,
    'Amount ₹' || new.total || ', due ' || to_char(new.due_date, 'DD Mon YYYY'), jsonb_build_object('invoice_id', new.id), new.occupant_id);
  return new;
end $$;
create trigger invoices_notify after insert on public.invoices
  for each row execute function public.fn_notify_invoice();

create or replace function public.fn_notify_payment() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.type = 'INVOICE' and new.flat_id is not null then
    perform public.notify_flat(new.flat_id, 'PAYMENT', 'Payment received',
      '₹' || new.amount || coalesce(' · receipt ' || new.receipt_no, ''), jsonb_build_object('payment_id', new.id, 'invoice_id', new.invoice_id), new.occupant_id);
  end if;
  return new;
end $$;
create trigger payments_notify after insert on public.payments
  for each row execute function public.fn_notify_payment();

-- notices: fire when published (insert with published_at, or later update setting it)
create or replace function public.fn_notify_notice() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.published_at is null or (tg_op = 'UPDATE' and old.published_at is not null) or new.deleted_at is not null then
    return new;
  end if;
  insert into public.notifications (org_id, user_id, type, title, body, data)
  select distinct uf.org_id, uf.user_id, 'NOTICE', new.title, left(new.body, 140), jsonb_build_object('notice_id', new.id)
    from public.user_flats uf join public.flats f on f.id = uf.flat_id
   where uf.org_id = new.org_id
     and (new.audience = 'ALL'
          or (new.audience = 'PROPERTY' and f.property_id = new.property_id)
          or (new.audience = 'FLATS' and exists (select 1 from public.notice_targets t where t.notice_id = new.id and t.flat_id = uf.flat_id)));
  return new;
end $$;
-- FLATS notices insert their targets after the notice row, so also fire on target insert.
create trigger notices_notify after insert or update of published_at on public.notices
  for each row when (new.audience <> 'FLATS') execute function public.fn_notify_notice();
create or replace function public.fn_notify_notice_target() returns trigger
language plpgsql security definer set search_path = '' as $$
declare n public.notices;
begin
  select * into n from public.notices where id = new.notice_id and published_at is not null and deleted_at is null;
  if found then
    perform public.notify_flat(new.flat_id, 'NOTICE', n.title, left(n.body, 140), jsonb_build_object('notice_id', n.id));
  end if;
  return new;
end $$;
create trigger notice_targets_notify after insert on public.notice_targets
  for each row execute function public.fn_notify_notice_target();

-- complaint status changes and admin replies reach the residents of the flat (not the author of the reply)
create or replace function public.fn_notify_complaint() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.flat_id is not null and new.status is distinct from old.status then
    perform public.notify_flat(new.flat_id, 'COMPLAINT', 'Complaint ' || replace(lower(new.status), '_', ' '),
      new.title, jsonb_build_object('complaint_id', new.id));
  end if;
  return new;
end $$;
create trigger complaints_notify after update of status on public.complaints
  for each row execute function public.fn_notify_complaint();

create or replace function public.fn_notify_comment() returns trigger
language plpgsql security definer set search_path = '' as $$
declare c public.complaints;
begin
  if new.internal then return new; end if;
  select * into c from public.complaints where id = new.complaint_id;
  insert into public.notifications (org_id, user_id, type, title, body, data)
  select uf.org_id, uf.user_id, 'COMPLAINT', 'New reply: ' || c.title, left(new.body, 140), jsonb_build_object('complaint_id', c.id)
    from public.user_flats uf
   where uf.flat_id = c.flat_id and uf.user_id is distinct from new.author_id;
  return new;
end $$;
create trigger complaint_comments_notify after insert on public.complaint_comments
  for each row execute function public.fn_notify_comment();

-- ── Realtime (P2-RCM-02 chat, P2-RNT-03 badge) ─────────────────────────────────────────
do $$ begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    alter publication supabase_realtime add table public.notifications, public.complaint_comments, public.complaints;
  end if;
end $$;
