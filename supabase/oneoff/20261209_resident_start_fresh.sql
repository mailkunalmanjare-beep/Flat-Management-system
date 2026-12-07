-- ADR-033 "start fresh" (owner decision 2026-12-08), run ONCE on production after migration 20261209090000.
-- Old resident logins (Google / email / SMS code) stop; owners re-invite with name + mobile + PIN.
-- Bills, payments, occupants and documents are not touched.
begin;
update public.resident_invites i set revoked_at = now(), updated_at = now()
where i.revoked_at is null and not exists (select 1 from public.resident_invite_pins p where p.invite_id = i.id);
delete from public.user_flats uf using public.users u where u.id = uf.user_id and u.role = 'RESIDENT';
update public.occupants o set user_id = null from public.users u where u.id = o.user_id and u.role = 'RESIDENT';
update public.users set active = false, deleted_at = now() where role = 'RESIDENT' and deleted_at is null;
commit;
