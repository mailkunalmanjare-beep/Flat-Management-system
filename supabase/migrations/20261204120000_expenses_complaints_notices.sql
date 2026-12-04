-- 0002c expenses, complaints, notices, message & audit logs (database.md §3; PRD P1-EXP, P1-CMP, P1-NOT, P1-SET-04).
-- complaint_comments (database.md §6, P2) is created now: Phase 1 admin notes (P1-CMP-03) are comments with
-- internal = true, Phase 2 resident chat uses the same table (internal = false), so both apps share one thread.

create table public.expenses (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id),
  property_id uuid not null references public.properties(id),
  category text not null check (category in ('REPAIR','ELECTRICITY','WATER','SALARY','TAX','CLEANING','SECURITY','OTHER')),
  amount numeric(12,2) not null check (amount > 0),
  expense_date date not null, vendor_name text, note text,
  bill_key text,                                                  -- R2 object key
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  created_by uuid, deleted_at timestamptz
);
create index expenses_org_date_idx on public.expenses (org_id, expense_date) where deleted_at is null;

create table public.complaints (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id),
  property_id uuid not null references public.properties(id),
  flat_id uuid references public.flats(id),                       -- null = common area
  raised_by uuid references public.users(id),
  category text not null check (category in ('PLUMBING','ELECTRICAL','CARPENTRY','CLEANING','SECURITY','LIFT','PAINTING','APPLIANCE','OTHER')),
  priority text not null default 'MEDIUM' check (priority in ('LOW','MEDIUM','HIGH','URGENT')),
  title text not null, description text,
  status text not null default 'OPEN' check (status in ('OPEN','IN_PROGRESS','RESOLVED','CLOSED','REOPENED')),
  preferred_visit text,                                           -- P2-RCM-01, free text from the resident
  assigned_to uuid, resolved_at timestamptz,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  deleted_at timestamptz, version int not null default 0
);
create index complaints_status_idx on public.complaints (org_id, status) where deleted_at is null;
create index complaints_flat_idx on public.complaints (flat_id);

create table public.complaint_attachments (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id),
  complaint_id uuid not null references public.complaints(id),
  file_key text not null, created_at timestamptz not null default now()
);
create index complaint_attachments_idx on public.complaint_attachments (complaint_id);

create table public.complaint_comments (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id),
  complaint_id uuid not null references public.complaints(id),
  author_id uuid references public.users(id),
  body text not null check (length(body) between 1 and 2000),
  internal boolean not null default false,                       -- true = admin-only note (P1-CMP-03)
  status_change text,                                             -- e.g. 'IN_PROGRESS' when the note came with a status change
  file_keys text[] not null default '{}',
  created_at timestamptz not null default now()
);
create index complaint_comments_idx on public.complaint_comments (complaint_id, created_at);

create table public.notices (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id),
  title text not null, body text not null,
  audience text not null check (audience in ('ALL','PROPERTY','FLATS')),
  property_id uuid references public.properties(id),
  channels text[] not null default '{}' check (channels <@ array['SMS','WHATSAPP','PUSH']),
  published_at timestamptz,
  created_at timestamptz not null default now(), created_by uuid, deleted_at timestamptz,
  check (audience <> 'PROPERTY' or property_id is not null)
);
create index notices_org_idx on public.notices (org_id, created_at desc) where deleted_at is null;

create table public.notice_targets (
  notice_id uuid references public.notices(id) on delete cascade,
  flat_id uuid references public.flats(id),
  org_id uuid not null references public.organizations(id),
  primary key (notice_id, flat_id)
);

create table public.message_logs (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id),
  channel text not null check (channel in ('SMS','WHATSAPP','PUSH','EMAIL')),
  recipient text not null, template text not null, body text,
  status text not null default 'QUEUED' check (status in ('QUEUED','SENT','DELIVERED','FAILED')),
  attempts int not null default 0,
  provider_msg_id text, related_type text, related_id uuid, error text,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index message_logs_org_idx on public.message_logs (org_id, created_at desc);
-- P1-NOT-03: one reminder per invoice per offset per channel, even if the cron runs twice.
create unique index message_logs_reminder_uq on public.message_logs (related_id, template, channel)
  where related_type = 'INVOICE' and template like 'REMINDER%';

create table public.audit_logs (
  id bigint generated always as identity primary key,
  org_id uuid, user_id uuid, entity text not null, entity_id uuid,
  action text not null check (action in ('INSERT','UPDATE','DELETE')),
  before jsonb, after jsonb, at timestamptz not null default now()
);
create index audit_logs_org_idx on public.audit_logs (org_id, at desc);

create trigger expenses_updated_at     before update on public.expenses     for each row execute function public.set_updated_at();
create trigger complaints_updated_at   before update on public.complaints   for each row execute function public.set_updated_at();
create trigger message_logs_updated_at before update on public.message_logs for each row execute function public.set_updated_at();

alter table public.expenses              enable row level security;
alter table public.complaints            enable row level security;
alter table public.complaint_attachments enable row level security;
alter table public.complaint_comments    enable row level security;
alter table public.notices               enable row level security;
alter table public.notice_targets        enable row level security;
alter table public.message_logs          enable row level security;
alter table public.audit_logs            enable row level security;

create policy expenses_admin_read on public.expenses for select to authenticated
  using (org_id = public.auth_org() and public.auth_role() in ('OWNER_ADMIN','SUB_ADMIN') and deleted_at is null);
create policy complaints_admin_read on public.complaints for select to authenticated
  using (org_id = public.auth_org() and public.auth_role() in ('OWNER_ADMIN','SUB_ADMIN') and deleted_at is null);
create policy complaint_attachments_admin_read on public.complaint_attachments for select to authenticated
  using (org_id = public.auth_org() and public.auth_role() in ('OWNER_ADMIN','SUB_ADMIN'));
create policy complaint_comments_admin_read on public.complaint_comments for select to authenticated
  using (org_id = public.auth_org() and public.auth_role() in ('OWNER_ADMIN','SUB_ADMIN'));
create policy notices_admin_read on public.notices for select to authenticated
  using (org_id = public.auth_org() and public.auth_role() in ('OWNER_ADMIN','SUB_ADMIN') and deleted_at is null);
create policy notice_targets_admin_read on public.notice_targets for select to authenticated
  using (org_id = public.auth_org() and public.auth_role() in ('OWNER_ADMIN','SUB_ADMIN'));
-- database.md §5: message and audit logs are for the owner only.
create policy message_logs_owner_read on public.message_logs for select to authenticated
  using (org_id = public.auth_org() and public.auth_role() = 'OWNER_ADMIN');
create policy audit_logs_owner_read on public.audit_logs for select to authenticated
  using (org_id = public.auth_org() and public.auth_role() = 'OWNER_ADMIN');
