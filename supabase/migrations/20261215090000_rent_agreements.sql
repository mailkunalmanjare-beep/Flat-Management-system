-- ADR-044 / P1-ADM-13, P2-RNT-11, P1-OPS-11: rent (Leave & License) agreement.
-- The owner starts it for a flat (owner part copied from the saved profile + terms), the main tenant adds their part,
-- the operator (Super Admin) registers it on the state portal by hand and uploads the registered agreement,
-- or rejects it with a reason and says who must fix it.
create table public.rent_agreements (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  flat_id uuid not null references public.flats (id),
  lease_id uuid not null references public.leases (id),
  occupant_id uuid not null references public.occupants (id),
  status text not null default 'WAITING_TENANT'
    check (status in ('WAITING_TENANT', 'SUBMITTED', 'IN_PROCESS', 'REGISTERED', 'REJECTED', 'CANCELLED')),
  owner_part jsonb not null,   -- terms, owner, witness 1, owner + property doc keys (copied when sent); validated by Spring
  tenant_part jsonb,           -- tenant, witness 2, tenant doc keys
  reject_reason text check (char_length(reject_reason) <= 300),
  fix_by text check (fix_by in ('OWNER', 'TENANT')),
  agreement_key text,          -- Storage agreements/<org>/... (the registered agreement)
  registered_at timestamptz,
  owner_seen_at timestamptz,   -- reset on every change the owner should notice (menu badge)
  created_by uuid not null references public.users (id),
  sent_at timestamptz not null default now(),
  submitted_at timestamptz,
  reviewed_by uuid references public.users (id),
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (status <> 'REJECTED' or (reject_reason is not null and fix_by is not null)),
  check (status <> 'REGISTERED' or agreement_key is not null),
  check (status not in ('SUBMITTED', 'IN_PROCESS', 'REGISTERED') or tenant_part is not null)
);
-- one open request per lease (registered and cancelled ones are history)
create unique index rent_agreements_open_uq on public.rent_agreements (lease_id) where status not in ('REGISTERED', 'CANCELLED');
create index rent_agreements_org on public.rent_agreements (org_id, sent_at desc);
create index rent_agreements_submitted on public.rent_agreements (submitted_at) where status = 'SUBMITTED';
create trigger rent_agreements_updated_at before update on public.rent_agreements
  for each row execute function public.set_updated_at();

-- The owner's details, witness 1 and per-property documents, filled once and reused for every agreement.
create table public.agreement_profiles (
  org_id uuid primary key references public.organizations (id),
  owner jsonb,                              -- typed details + Aadhaar / PAN / photo keys
  witness jsonb,                            -- witness 1 + Aadhaar / photo keys
  property_docs jsonb not null default '{}', -- {propertyId: {proofType, ownershipKey, electricityKey}}
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create trigger agreement_profiles_updated_at before update on public.agreement_profiles
  for each row execute function public.set_updated_at();

-- read only (rule 1): Spring writes. Residents read through Spring, which hides the owner's document keys.
alter table public.rent_agreements enable row level security;
create policy rent_agreements_admin_read on public.rent_agreements for select to authenticated
  using (org_id = public.auth_org() and public.auth_role() in ('OWNER_ADMIN', 'SUB_ADMIN'));
alter table public.agreement_profiles enable row level security;
create policy agreement_profiles_admin_read on public.agreement_profiles for select to authenticated
  using (org_id = public.auth_org() and public.auth_role() in ('OWNER_ADMIN', 'SUB_ADMIN'));

alter table public.notifications drop constraint notifications_type_check;
alter table public.notifications add constraint notifications_type_check
  check (type in ('BILL', 'PAYMENT', 'REMINDER', 'NOTICE', 'COMPLAINT', 'LEASE', 'DOCUMENT', 'AGREEMENT'));
