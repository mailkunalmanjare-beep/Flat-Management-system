-- 0030 (P3-OPR-06, ADR-049): light bills. The owner photographs each flat's meter; units × price becomes the tenant's bill.
alter table public.org_settings add column electricity_rate numeric(8,2) check (electricity_rate >= 0);  -- ₹ per unit, filled in on every reading

-- The number on the sticker beside the meter: 5 random digits + a check digit, so one misread digit never points to another flat.
alter table public.flats add column meter_code text check (meter_code ~ '^[0-9]{6}$');
create unique index flats_meter_code_uq on public.flats (org_id, meter_code) where meter_code is not null;

create table public.meter_readings (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  flat_id uuid not null references public.flats (id),
  occupant_id uuid references public.occupants (id),       -- the tenant at that time; null = vacant
  read_on date not null,
  reading numeric(12,2) not null check (reading >= 0),
  previous numeric(12,2),                                  -- null = first reading, or a new meter: nothing to bill
  units numeric(12,2) check (units >= 0),
  rate numeric(8,2) check (rate >= 0),
  amount numeric(12,2) check (amount >= 0),
  photo_key text,                                          -- Storage key meters/<org>/...
  ai_reading numeric(12,2),                                -- what the photo reading said, when the owner changed it or not
  invoice_id uuid references public.invoices (id),
  created_by uuid references public.users (id),
  created_at timestamptz not null default now(),
  deleted_at timestamptz,
  check ((previous is null) = (units is null))
);
create index meter_readings_flat on public.meter_readings (flat_id, created_at desc) where deleted_at is null;
create index meter_readings_org on public.meter_readings (org_id, read_on desc) where deleted_at is null;
create trigger meter_readings_audit after insert or update or delete on public.meter_readings for each row execute function public.audit_trigger();

-- read only (rule 1): the Edge Functions write
alter table public.meter_readings enable row level security;
create policy meter_readings_admin_read on public.meter_readings for select to authenticated
  using (org_id = public.auth_org() and public.auth_role() in ('OWNER_ADMIN', 'SUB_ADMIN'));
create policy meter_readings_resident_read on public.meter_readings for select to authenticated
  using (public.is_resident() and org_id = public.auth_org() and deleted_at is null and occupant_id in (select public.my_occupants()));
revoke all on public.meter_readings from anon, authenticated;
grant select on public.meter_readings to authenticated;
