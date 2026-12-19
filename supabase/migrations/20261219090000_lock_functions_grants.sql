-- 0026 (ADR-048): privileges stated explicitly, so a new project behaves the same whatever its defaults are.

-- Security fix: notify_flat is SECURITY DEFINER and was callable through the Data API by anyone, who could then send
-- a made-up notification to the residents of any flat. Only the triggers (which run as the owner) need it.
revoke execute on function public.notify_flat(uuid, text, text, text, jsonb, uuid) from public, anon, authenticated;

-- Visitors who are not signed in read nothing and call nothing of ours.
revoke execute on function public.dashboard_summary(text, uuid) from public, anon;
grant execute on function public.dashboard_summary(text, uuid) to authenticated;
revoke all on all tables in schema public from anon;

-- Signed-in users read what RLS allows and never write (rule 1: only the Edge Functions write).
revoke all on all tables in schema public from authenticated;
grant select on all tables in schema public to authenticated;
revoke all on public.resident_invite_pins, public.owner_invites, public.number_sequences from authenticated;

-- The same for tables added later.
alter default privileges for role postgres in schema public revoke all on tables from anon, authenticated;
alter default privileges for role postgres in schema public grant select on tables to authenticated;
alter default privileges for role postgres in schema public revoke execute on functions from public, anon, authenticated;
