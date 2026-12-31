-- 0038 (P1-CTK-01 caretaker login, P1-OCC-12 room photos). Additive.
-- A caretaker is a user of the organization with the role CARETAKER. No policy lets that role read a table: the server answers
-- only what the caretaker's own screens need (ADR-054).
alter table public.users drop constraint users_role_check;
alter table public.users add constraint users_role_check check (role in ('SUPER_ADMIN','OWNER_ADMIN','SUB_ADMIN','CARETAKER','RESIDENT','GUARD'));

create table public.caretakers (
  user_id uuid primary key references public.users(id),
  org_id uuid not null references public.organizations(id),
  property_ids uuid[],                          -- null = all properties
  pin_hash text not null,                       -- salt:hash of the password that was shown once
  failed_logins int not null default 0,
  locked_until timestamptz,
  last_login_at timestamptz,
  created_at timestamptz not null default now(), created_by uuid
);
create index caretakers_org_idx on public.caretakers (org_id);
alter table public.caretakers enable row level security;   -- no policy: only the server reads it (password hashes)
revoke all on public.caretakers from anon, authenticated;

create table public.room_photos (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id),
  lease_id uuid not null references public.leases(id),
  occupant_id uuid not null references public.occupants(id),
  stage text not null check (stage in ('IN','OUT')),
  place text not null check (place in ('WALLS','FLOOR','DOOR','WINDOW','FAN','LIGHTS','KITCHEN','TAPS','BATHROOM','OTHER')),
  file_key text not null,
  created_at timestamptz not null default now(), created_by uuid,
  deleted_at timestamptz
);
create index room_photos_lease_idx on public.room_photos (lease_id) where deleted_at is null;
create index room_photos_org_idx on public.room_photos (org_id);
alter table public.room_photos enable row level security;
create policy room_photos_owner on public.room_photos for select to authenticated
  using (org_id = public.auth_org() and public.auth_role() in ('OWNER_ADMIN','SUB_ADMIN') and deleted_at is null);
-- the tenant sees the same photos, so both agree on how the room looked
create policy room_photos_resident on public.room_photos for select to authenticated
  using (public.is_resident() and org_id = public.auth_org() and deleted_at is null and occupant_id in (select public.my_occupants()));
