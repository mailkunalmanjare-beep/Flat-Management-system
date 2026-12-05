-- ADR-025: RLS works even when the token has no org claims (hook not enabled yet, or a token
-- issued before onboarding). The claim wins; otherwise read the caller's own active users row.
-- security definer: users has RLS that itself calls auth_org() (would recurse).

create or replace function public.auth_org() returns uuid
language sql stable security definer set search_path = '' as $$
  select coalesce(
    (auth.jwt() ->> 'org_id')::uuid,
    (select u.org_id from public.users u where u.id = auth.uid() and u.active and u.deleted_at is null)
  ) $$;

create or replace function public.auth_role() returns text
language sql stable security definer set search_path = '' as $$
  select coalesce(
    auth.jwt() ->> 'app_role',
    (select u.role from public.users u where u.id = auth.uid() and u.active and u.deleted_at is null)
  ) $$;

-- Returns only the caller's own org/role, so it stays executable by every role (as before).
