-- 0034 (P1-NOT-07): messages to tenants in English, Hindi or Marathi: the organization's choice, or the tenant's own (null = the organization's).
alter table public.org_settings add column message_language text not null default 'en' check (message_language in ('en','hi','mr'));
alter table public.occupants add column message_language text check (message_language in ('en','hi','mr'));
