-- P1-NOT-04: each flat can have its own reminder days (null = the organization's org_settings.reminder_offsets).
alter table public.flats
  add column if not exists reminder_offsets int[]
  check (reminder_offsets is null or (cardinality(reminder_offsets) between 1 and 8
         and -30 <= all (reminder_offsets) and 30 >= all (reminder_offsets)));

comment on column public.flats.reminder_offsets is
  'Days from the due date to send reminders for this flat (-3 = 3 days before); null = organization default';
