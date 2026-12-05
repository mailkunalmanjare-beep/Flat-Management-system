-- 0012 P2-RNT-07: a deleted resident account loses access at once (Spring); 30 days later its personal
-- details are anonymised. Runs nightly at 02:00 IST (20:30 UTC).
create or replace function public.fn_anonymise_deleted_users() returns int
language sql security definer set search_path = '' as $$
  with done as (
    update public.users set name = 'Deleted user', email = null, phone = null, photo_key = null
     where deleted_at < now() - interval '30 days' and name <> 'Deleted user'
    returning 1)
  select count(*)::int from done $$;
revoke execute on function public.fn_anonymise_deleted_users() from public, anon, authenticated;

select cron.schedule('anonymise-deleted-users', '30 20 * * *', 'select public.fn_anonymise_deleted_users()');
