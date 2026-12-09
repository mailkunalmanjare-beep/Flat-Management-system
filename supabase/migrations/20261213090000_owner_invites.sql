-- ADR-042 / P1-OPS-09: only an owner the operator invited can set up an organization.
-- Platform-wide (no org_id, like plans): an exception to rule 2. RLS on, no policies: only Spring reads or writes it.
create table public.owner_invites (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 1 and 120),
  email text check (email = lower(email) and char_length(email) <= 254),
  phone text check (phone ~ '^\+91[6-9][0-9]{9}$'),
  plan_code text not null references public.plans(code),
  plan_valid_till date,
  invited_by uuid references public.users(id),
  created_at timestamptz not null default now(),
  email_sent_at timestamptz,
  accepted_at timestamptz,
  accepted_by uuid references public.users(id),
  org_id uuid references public.organizations(id),
  revoked_at timestamptz,
  check (email is not null or phone is not null)
);
-- one open invite per email / mobile
create unique index owner_invites_email_open_uq on public.owner_invites (email) where accepted_at is null and revoked_at is null;
create unique index owner_invites_phone_open_uq on public.owner_invites (phone) where accepted_at is null and revoked_at is null;

alter table public.owner_invites enable row level security;
