-- P1-SET-05: the owner's own brand name in place of "FlatDesk" (logo_key already exists).
-- Empty = the organization's name. Read by the apps through the existing org_settings RLS.
alter table public.org_settings
  add column brand_name text check (char_length(brand_name) between 1 and 60);
