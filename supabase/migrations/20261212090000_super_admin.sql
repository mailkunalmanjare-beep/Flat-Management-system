-- ADR-041 Super Admin (P1-OPS-02, 05..08): reasons for suspend / disable, audit of operator changes, owner announcements.

-- why an organization was suspended / a login disabled (shown to the operator; users.active already exists)
alter table public.organizations add column status_reason text check (char_length(status_reason) <= 300);
alter table public.users add column status_reason text check (char_length(status_reason) <= 300);

-- Operator actions are written to audit_logs by Spring with only {op, reason} (no trigger: a users trigger would copy
-- phone numbers into the log and outlive the anonymise-deleted-users job).

-- Platform-wide messages from the operator to owners (no org_id, like plans: ADR-041).
create table public.announcements (
  id uuid primary key default gen_random_uuid(),
  message text not null check (char_length(message) between 1 and 500),
  plan_code text references public.plans(code),          -- null = every owner
  starts_at timestamptz not null default now(),
  ends_at timestamptz not null,
  created_by uuid references public.users(id),
  created_at timestamptz not null default now(),
  check (ends_at > starts_at)
);
create index announcements_live_idx on public.announcements (ends_at);

create table public.announcement_dismissals (
  announcement_id uuid not null references public.announcements(id) on delete cascade,
  user_id uuid not null references public.users(id),
  dismissed_at timestamptz not null default now(),
  primary key (announcement_id, user_id)
);

alter table public.announcements enable row level security;
alter table public.announcement_dismissals enable row level security;

-- owners and admins read what is live now for their plan; nobody writes (Spring only, rule 1)
create policy announcements_read on public.announcements for select to authenticated
  using (public.auth_role() in ('OWNER_ADMIN', 'SUB_ADMIN')
         and now() >= starts_at and now() < ends_at
         and (plan_code is null or plan_code = (select o.plan_code from public.organizations o where o.id = public.auth_org())));
create policy announcement_dismissals_read on public.announcement_dismissals for select to authenticated
  using (user_id = auth.uid());
