-- 0002b occupants, leases, deposits, occupant_documents (database.md §3; PRD P1-OCC).

create table public.occupants (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id),
  flat_id uuid not null references public.flats(id),
  name text not null,
  phone text check (phone is null or phone ~ '^\+91[6-9][0-9]{9}$'),     -- E.164 Indian mobile (P1-OCC AC)
  email text,
  kind text not null check (kind in ('TENANT','FAMILY','SELF')),
  members_count int not null default 1 check (members_count between 1 and 50),
  id_proof_type text check (id_proof_type in ('AADHAAR','PAN','PASSPORT','DRIVING_LICENCE','VOTER_ID','OTHER')),
  id_proof_last4 text check (id_proof_last4 ~ '^[0-9A-Z]{4}$'),          -- only the last 4 characters, ever
  emergency_contact jsonb,                                                -- {"name": "...", "phone": "+91..."}
  status text not null default 'ACTIVE' check (status in ('ACTIVE','MOVED_OUT')),
  moved_out_on date,
  user_id uuid references public.users(id),                               -- P2: linked resident login
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  created_by uuid, deleted_at timestamptz, version int not null default 0
);
create index occupants_org_idx on public.occupants (org_id) where deleted_at is null;
create index occupants_flat_idx on public.occupants (flat_id, status);
create index occupants_search_idx on public.occupants
  using gin (to_tsvector('simple', coalesce(name,'') || ' ' || coalesce(phone,'')));

create table public.leases (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id),
  flat_id uuid not null references public.flats(id),
  occupant_id uuid not null references public.occupants(id),
  start_date date not null, end_date date,
  monthly_rent numeric(12,2) not null check (monthly_rent >= 0),
  deposit_amount numeric(12,2) not null default 0 check (deposit_amount >= 0),
  rent_increase_pct numeric(5,2) not null default 0 check (rent_increase_pct between 0 and 100),
  status text not null default 'ACTIVE' check (status in ('ACTIVE','ENDED','TERMINATED')),
  ended_on date,                                                          -- move-out date (P1-OCC-06)
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  created_by uuid, deleted_at timestamptz, version int not null default 0,
  check (end_date is null or end_date >= start_date),
  check (ended_on is null or ended_on >= start_date)
);
-- P1-OCC-03: only one ACTIVE lease per flat.
create unique index leases_one_active on public.leases (flat_id) where status = 'ACTIVE' and deleted_at is null;
create index leases_org_idx on public.leases (org_id, status);

create table public.deposits (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id),
  lease_id uuid not null unique references public.leases(id),
  amount numeric(12,2) not null check (amount >= 0),
  received numeric(12,2) not null default 0 check (received >= 0),
  refunded numeric(12,2) not null default 0 check (refunded >= 0),
  deductions jsonb not null default '[]',                                 -- [{"label": "Paint", "amount": 1500.00}]
  status text not null default 'PENDING' check (status in ('PENDING','HELD','SETTLED')),
  updated_at timestamptz not null default now(), version int not null default 0,
  check (refunded <= received)
);
create index deposits_org_idx on public.deposits (org_id);

create table public.occupant_documents (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id),
  occupant_id uuid not null references public.occupants(id),
  doc_type text not null check (doc_type in ('AGREEMENT','ID_PROOF','POLICE_VERIFICATION','PHOTO','OTHER')),
  file_key text not null,                                                 -- R2 object key, never a URL
  file_name text,
  status text not null default 'APPROVED' check (status in ('PENDING','APPROVED','REJECTED')),
  uploaded_by uuid, created_at timestamptz not null default now(), deleted_at timestamptz
);
create index occupant_documents_occupant_idx on public.occupant_documents (occupant_id) where deleted_at is null;

create trigger occupants_updated_at before update on public.occupants for each row execute function public.set_updated_at();
create trigger leases_updated_at    before update on public.leases    for each row execute function public.set_updated_at();
create trigger deposits_updated_at  before update on public.deposits  for each row execute function public.set_updated_at();

-- RLS: admins read their org; residents get policies in Phase 2 (through user_flats). Spring is the only writer.
alter table public.occupants          enable row level security;
alter table public.leases             enable row level security;
alter table public.deposits           enable row level security;
alter table public.occupant_documents enable row level security;

create policy occupants_admin_read on public.occupants for select to authenticated
  using (org_id = public.auth_org() and public.auth_role() in ('OWNER_ADMIN','SUB_ADMIN') and deleted_at is null);
create policy leases_admin_read on public.leases for select to authenticated
  using (org_id = public.auth_org() and public.auth_role() in ('OWNER_ADMIN','SUB_ADMIN') and deleted_at is null);
create policy deposits_admin_read on public.deposits for select to authenticated
  using (org_id = public.auth_org() and public.auth_role() in ('OWNER_ADMIN','SUB_ADMIN'));
create policy occupant_documents_admin_read on public.occupant_documents for select to authenticated
  using (org_id = public.auth_org() and public.auth_role() in ('OWNER_ADMIN','SUB_ADMIN') and deleted_at is null);
