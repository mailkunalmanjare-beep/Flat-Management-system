-- 0001 platform & auth (database.md §3, §4, §5; ADR-016)
-- Tables: plans, plan_features, organizations, users, org_settings, number_sequences
-- Functions: set_updated_at, auth_org, auth_role, next_number, custom_access_token_hook
-- pg_cron, pgmq, supabase_vault, pgtap are enabled in later migrations / Dashboard (database.md §8).

create extension if not exists pgcrypto;
create extension if not exists pg_trgm;

-- helpers -----------------------------------------------------------------
create or replace function public.set_updated_at() returns trigger
language plpgsql set search_path = '' as $$
begin new.updated_at = now(); return new; end $$;

create or replace function public.auth_org() returns uuid
language sql stable set search_path = '' as $$ select (auth.jwt() ->> 'org_id')::uuid $$;

-- Business role lives in the custom claim 'app_role'; the standard 'role' claim stays
-- 'authenticated' because PostgREST/Realtime use it to pick the database role (ADR-016).
create or replace function public.auth_role() returns text
language sql stable set search_path = '' as $$ select auth.jwt() ->> 'app_role' $$;

-- platform ----------------------------------------------------------------
create table public.plans (
  code text primary key,                       -- FREE, BASIC, PRO, PREMIUM
  name text not null,
  price_per_flat numeric(12,2) not null default 0 check (price_per_flat >= 0),
  max_flats int,                               -- null = unlimited
  monthly_messages int not null default 0
);

create table public.plan_features (
  plan_code text references public.plans(code),
  feature text not null,                       -- AUTO_INVOICE, REMINDERS, RESIDENT_APP, GATE, ...
  primary key (plan_code, feature)
);

create table public.organizations (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  plan_code text not null default 'FREE' references public.plans(code),
  plan_valid_till date,
  status text not null default 'ACTIVE' check (status in ('ACTIVE','SUSPENDED','CLOSED')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.users (
  id uuid primary key references auth.users(id),
  org_id uuid references public.organizations(id),   -- null only for SUPER_ADMIN
  role text not null check (role in ('SUPER_ADMIN','OWNER_ADMIN','SUB_ADMIN','RESIDENT','GUARD')),
  name text not null,
  email text, phone text,
  auth_method text not null check (auth_method in ('EMAIL','PHONE')),
  photo_key text,
  active boolean not null default true,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  check (org_id is not null or role = 'SUPER_ADMIN')
);
create index users_org_idx on public.users (org_id);
create unique index users_email_uq on public.users (lower(email)) where email is not null and deleted_at is null;
create unique index users_phone_uq on public.users (phone) where phone is not null and deleted_at is null;

create table public.org_settings (
  org_id uuid primary key references public.organizations(id),
  due_day int not null default 5 check (due_day between 1 and 28),
  lead_days int not null default 5 check (lead_days between 0 and 20),
  grace_days int not null default 3 check (grace_days between 0 and 30),
  late_fee_type text not null default 'NONE' check (late_fee_type in ('NONE','FIXED','PERCENT')),
  late_fee_value numeric(12,2) not null default 0 check (late_fee_value >= 0),
  reminder_offsets int[] not null default '{-3,0,3,7}',
  reminders_enabled boolean not null default true,
  invoice_prefix text not null default 'INV',
  receipt_prefix text not null default 'RCP',
  upi_id text, bank_details jsonb, logo_key text,
  razorpay_secret_id uuid,                     -- vault.secrets id, never the secret itself
  updated_at timestamptz not null default now()
);

create table public.number_sequences (
  org_id uuid references public.organizations(id),
  seq_type text check (seq_type in ('INVOICE','RECEIPT')),
  fy text,                                     -- '2026-27'
  next_value int not null default 1,
  primary key (org_id, seq_type, fy)
);

-- Gap-safe numbers: the UPDATE row-locks the sequence until the caller's transaction ends.
create or replace function public.next_number(p_org uuid, p_type text, p_fy text) returns int
language plpgsql set search_path = '' as $$
declare v int;
begin
  insert into public.number_sequences(org_id, seq_type, fy) values (p_org, p_type, p_fy)
  on conflict do nothing;
  update public.number_sequences set next_value = next_value + 1
   where org_id = p_org and seq_type = p_type and fy = p_fy
  returning next_value - 1 into v;
  return v;
end $$;
-- Only Spring (database owner role) calls it; apps never write.
revoke execute on function public.next_number(uuid, text, text) from public, anon, authenticated;

create trigger organizations_updated_at before update on public.organizations
  for each row execute function public.set_updated_at();
create trigger users_updated_at before update on public.users
  for each row execute function public.set_updated_at();
create trigger org_settings_updated_at before update on public.org_settings
  for each row execute function public.set_updated_at();

-- RLS: read-only for app users; no insert/update/delete policies (Spring is the only writer) --
alter table public.plans            enable row level security;
alter table public.plan_features    enable row level security;
alter table public.organizations    enable row level security;
alter table public.users            enable row level security;
alter table public.org_settings     enable row level security;
alter table public.number_sequences enable row level security;   -- no policy: apps never read it

create policy plans_read on public.plans for select to authenticated using (true);
create policy plan_features_read on public.plan_features for select to authenticated using (true);

create policy organizations_read_own on public.organizations for select to authenticated
  using (id = public.auth_org());

-- admins see their org's users; everyone sees their own row
create policy users_read on public.users for select to authenticated
  using (id = auth.uid()
         or (org_id = public.auth_org() and public.auth_role() in ('OWNER_ADMIN','SUB_ADMIN')));

create policy org_settings_read on public.org_settings for select to authenticated
  using (org_id = public.auth_org() and public.auth_role() in ('OWNER_ADMIN','SUB_ADMIN'));

-- Custom Access Token Hook (ADR-016) ---------------------------------------
-- Adds org_id, app_role, user_id from public.users. Never touches the standard 'role' claim.
-- Register in supabase/config.toml ([auth.hook.custom_access_token]) and in Dashboard → Auth → Hooks.
create or replace function public.custom_access_token_hook(event jsonb) returns jsonb
language plpgsql stable set search_path = '' as $$
declare
  claims jsonb := event -> 'claims';
  u record;
begin
  select org_id, role into u
    from public.users
   where id = (event ->> 'user_id')::uuid and active and deleted_at is null;

  if found then
    claims := claims
      || jsonb_build_object('org_id', u.org_id, 'app_role', u.role, 'user_id', event ->> 'user_id');
  end if;
  -- not found = signed up but not onboarded yet: no business claims, Spring sends them to onboarding.

  return jsonb_set(event, '{claims}', claims);
end $$;

grant usage on schema public to supabase_auth_admin;
grant execute on function public.custom_access_token_hook(jsonb) to supabase_auth_admin;
revoke execute on function public.custom_access_token_hook(jsonb) from public, anon, authenticated;
grant select on table public.users to supabase_auth_admin;
create policy users_read_auth_hook on public.users for select to supabase_auth_admin using (true);
