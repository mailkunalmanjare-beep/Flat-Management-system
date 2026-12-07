-- P1-NOT-01 / P2-RNT: notice category, shown as a chip and a filter on the resident Notices page (RWNotices design).
alter table public.notices add column category text not null default 'GENERAL'
  check (category in ('GENERAL','MAINTENANCE','MEETING','BILLING'));
