-- 0031 (P3-OPR-06): the owner's main meter. Tenants have sub-meters; the main meter counts everything, so main − tenants = what the owner used.
alter table public.properties add column main_meter boolean not null default false;  -- switched on in Settings, per property

create table public.main_meter_readings (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  property_id uuid not null references public.properties (id),
  read_on date not null,
  reading numeric(12,2) not null check (reading >= 0),
  previous numeric(12,2),                                  -- null = first reading, or a new meter
  units numeric(12,2) check (units >= 0),
  created_by uuid references public.users (id),
  created_at timestamptz not null default now(),
  deleted_at timestamptz,
  check ((previous is null) = (units is null))
);
create index main_meter_readings_property on public.main_meter_readings (property_id, created_at desc) where deleted_at is null;
create trigger main_meter_readings_audit after insert or update or delete on public.main_meter_readings for each row execute function public.audit_trigger();

-- read only (rule 1): the Edge Functions write. Owners and sub-admins only; tenants never see the owner's meter.
alter table public.main_meter_readings enable row level security;
create policy main_meter_readings_admin_read on public.main_meter_readings for select to authenticated
  using (org_id = public.auth_org() and public.auth_role() in ('OWNER_ADMIN', 'SUB_ADMIN'));
revoke all on public.main_meter_readings from anon, authenticated;
grant select on public.main_meter_readings to authenticated;
