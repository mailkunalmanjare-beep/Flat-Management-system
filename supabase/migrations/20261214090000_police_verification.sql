-- ADR-043 / P2-RNT-10, P1-ADM-12, P1-OPS-10: the main tenant applies for police verification (form + photo + ID scan).
-- The owner only watches; the operator (Super Admin) submits it on the state police portal by hand, then approves
-- with the police certificate or rejects with a reason (the tenant fixes and resubmits the same application).
create table public.police_verifications (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  flat_id uuid not null references public.flats (id),
  occupant_id uuid not null references public.occupants (id),
  status text not null default 'SUBMITTED' check (status in ('SUBMITTED', 'APPROVED', 'REJECTED')),
  details jsonb not null,      -- personal, addresses (present / previous / permanent), family, id; validated by Spring
  photo_key text not null,     -- Storage police/<org>/...
  id_doc_key text not null,
  reject_reason text check (char_length(reject_reason) <= 300),
  certificate_key text,
  certificate_uploaded_at timestamptz,
  owner_seen_at timestamptz,   -- the owner downloaded the certificate (clears their badge)
  submitted_by uuid not null references public.users (id),
  submitted_at timestamptz not null default now(),
  reviewed_by uuid references public.users (id),
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (status <> 'REJECTED' or reject_reason is not null),
  check (status <> 'APPROVED' or certificate_key is not null)
);
-- one open application per tenant (approved ones are history)
create unique index police_verifications_open_uq on public.police_verifications (occupant_id) where status <> 'APPROVED';
create index police_verifications_org on public.police_verifications (org_id, submitted_at desc);
create index police_verifications_submitted on public.police_verifications (submitted_at) where status = 'SUBMITTED';
create trigger police_verifications_updated_at before update on public.police_verifications
  for each row execute function public.set_updated_at();

-- read only (rule 1): Spring writes; the operator reads through Spring
alter table public.police_verifications enable row level security;
create policy police_verifications_admin_read on public.police_verifications for select to authenticated
  using (org_id = public.auth_org() and public.auth_role() in ('OWNER_ADMIN', 'SUB_ADMIN'));
create policy police_verifications_resident_read on public.police_verifications for select to authenticated
  using (public.is_resident() and org_id = public.auth_org() and occupant_id in (select public.my_occupants()));
