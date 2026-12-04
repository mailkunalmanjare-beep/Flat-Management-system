-- 0002a properties, blocks, flats (database.md §3; PRD P1-PROP). Rest of 0002 (occupants … notices) follows.

create table public.properties (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id),
  name text not null, address text, city text, state text, pincode text, photo_key text,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  created_by uuid, deleted_at timestamptz, version int not null default 0,
  check (pincode is null or pincode ~ '^[1-9][0-9]{5}$')
);
create index properties_org_idx on public.properties (org_id) where deleted_at is null;

create table public.blocks (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id),
  property_id uuid not null references public.properties(id),
  name text not null,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  deleted_at timestamptz
);
create unique index blocks_uq on public.blocks (property_id, name) where deleted_at is null;
create index blocks_org_idx on public.blocks (org_id);

create table public.flats (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id),
  property_id uuid not null references public.properties(id),
  block_id uuid references public.blocks(id),
  number text not null,
  floor int,
  type text not null check (type in ('1RK','1BHK','2BHK','3BHK','4BHK','SHOP','OFFICE','OTHER')),
  area_sqft numeric(10,2) check (area_sqft > 0),
  status text not null default 'VACANT' check (status in ('VACANT','OCCUPIED','MAINTENANCE')),
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  created_by uuid, deleted_at timestamptz, version int not null default 0
);
-- P1-PROP AC: flat number unique within property + block.
create unique index flats_uq on public.flats
  (property_id, coalesce(block_id, '00000000-0000-0000-0000-000000000000'::uuid), number)
  where deleted_at is null;
create index flats_org_idx on public.flats (org_id) where deleted_at is null;
create index flats_property_idx on public.flats (property_id) where deleted_at is null;
create index flats_number_trgm on public.flats using gin (number gin_trgm_ops);

create trigger properties_updated_at before update on public.properties
  for each row execute function public.set_updated_at();
create trigger blocks_updated_at before update on public.blocks
  for each row execute function public.set_updated_at();
create trigger flats_updated_at before update on public.flats
  for each row execute function public.set_updated_at();

-- RLS: admins read their org; residents (P2) and guards (P3) get their own policies later.
-- No write policies: Spring is the only writer.
alter table public.properties enable row level security;
alter table public.blocks     enable row level security;
alter table public.flats      enable row level security;

create policy properties_admin_read on public.properties for select to authenticated
  using (org_id = public.auth_org() and public.auth_role() in ('OWNER_ADMIN','SUB_ADMIN') and deleted_at is null);
create policy blocks_admin_read on public.blocks for select to authenticated
  using (org_id = public.auth_org() and public.auth_role() in ('OWNER_ADMIN','SUB_ADMIN') and deleted_at is null);
create policy flats_admin_read on public.flats for select to authenticated
  using (org_id = public.auth_org() and public.auth_role() in ('OWNER_ADMIN','SUB_ADMIN') and deleted_at is null);
