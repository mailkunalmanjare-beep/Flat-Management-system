# Database

> **Living doc.** Every new migration in `supabase/migrations/` must update this file in the same PR: the table section **and** the Migration log at the bottom. The SQL files are the source of truth; this doc is the map.
>
> Last updated: 2026-12-03 · Engine: Supabase Postgres 15+ (Mumbai) · Requirements: [PRD.md](PRD.md) · Architecture: [architecture.md](architecture.md)

---

## 1. Conventions

| Rule | Detail |
|---|---|
| Schema | `public` for app tables; Supabase-managed: `auth`, `storage` (unused), `cron`, `pgmq`, `vault` |
| Primary key | `id uuid primary key default gen_random_uuid()` |
| Tenant key | `org_id uuid not null references organizations(id)` on every business table + index |
| Standard columns | `created_at timestamptz default now()`, `updated_at timestamptz default now()`, `created_by uuid`, `deleted_at timestamptz`, `version int default 0` |
| Money | `numeric(12,2)` with `check (x >= 0)` where it applies |
| Enums | `text` + `check (col in (...))` (easier to evolve than Postgres enums) |
| Files | `*_key text` = Supabase Storage object key in bucket `files`, never a URL |
| Soft delete | `deleted_at is not null` = deleted; unique indexes use `where deleted_at is null` |
| Naming | snake_case, plural tables, `fk_col` = `<singular>_id` |
| RLS | `enable row level security` on **every** table, no exceptions |
| `updated_at` | trigger `set_updated_at()` on every table |
| Migrations | `supabase migration new <name>` → `YYYYMMDDHHMMSS_<name>.sql`; additive only; drop a column one release after code stops using it |

## 2. Entity map

```text
organizations ─< users
organizations ─< properties ─< blocks ─< flats
flats ─< occupants ─< leases ── deposits
flats ─< flat_charges
flats ─< invoices ─< invoice_items
invoices ─< payments            invoices ─< payment_links
properties ─< expenses
flats ─< complaints ─< complaint_attachments
notices ─< notice_targets >─ flats
message_logs, audit_logs, number_sequences, org_settings, plans, plan_features
-- P2
users >─< flats (user_flats)    complaints ─< complaint_comments, complaint_ratings
users ─< device_tokens, notifications   leases ─< lease_requests   invoices ─< payment_orders
-- P3
flats ─< visitor_entries >─ visitors    gate: passes, daily helps, parcels, sos, patrol
staff, vendors, vehicles, parking, meter_readings, shared_bills, lease docs, amenities
```

## 3. Phase 1 tables (DDL)

```sql
-- extensions (migration 0001) -------------------------------------------
create extension if not exists pgcrypto;
create extension if not exists pg_trgm;
-- pg_cron, pgmq, supabase_vault, pgtap: enable from Dashboard → Database → Extensions
-- (or in migration 0006), Supabase installs them in their own schemas.

-- helpers -------------------------------------------------------------
create or replace function set_updated_at() returns trigger language plpgsql as $$
begin new.updated_at = now(); return new; end $$;

create or replace function auth_org()  returns uuid language sql stable as $$ select (auth.jwt() ->> 'org_id')::uuid $$;
-- NOTE: the app role is in the custom claim 'app_role'. The standard 'role' claim must stay
-- 'authenticated' — PostgREST/Realtime use it to pick the database role (see decisions.md ADR-016).
create or replace function auth_role() returns text language sql stable as $$ select auth.jwt() ->> 'app_role' $$;

-- platform ------------------------------------------------------------
create table plans (
  code text primary key,                       -- FREE, BASIC, PRO, PREMIUM
  name text not null,
  price_per_flat numeric(12,2) not null default 0,
  max_flats int,                               -- null = unlimited
  monthly_messages int not null default 0
);
create table plan_features (
  plan_code text references plans(code),
  feature text not null,                       -- AUTO_INVOICE, REMINDERS, RESIDENT_APP, GATE, ...
  primary key (plan_code, feature)
);
create table organizations (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  plan_code text not null references plans(code) default 'FREE',
  plan_valid_till date,
  status text not null default 'ACTIVE' check (status in ('ACTIVE','SUSPENDED','CLOSED')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table users (
  id uuid primary key references auth.users(id),
  org_id uuid references organizations(id),    -- null only for SUPER_ADMIN
  role text not null check (role in ('SUPER_ADMIN','OWNER_ADMIN','SUB_ADMIN','RESIDENT','GUARD')),
  name text not null,
  email text, phone text,
  auth_method text not null check (auth_method in ('EMAIL','PHONE')),
  photo_key text,
  active boolean not null default true,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  deleted_at timestamptz
);
create unique index users_email_uq on users (lower(email)) where email is not null and deleted_at is null;
create unique index users_phone_uq on users (phone) where phone is not null and deleted_at is null;

create table org_settings (
  org_id uuid primary key references organizations(id),
  due_day int not null default 5 check (due_day between 1 and 28),
  lead_days int not null default 5 check (lead_days between 0 and 20),
  grace_days int not null default 3 check (grace_days between 0 and 30),
  late_fee_type text not null default 'NONE' check (late_fee_type in ('NONE','FIXED','PERCENT')),
  late_fee_value numeric(12,2) not null default 0,
  reminder_offsets int[] not null default '{-3,0,3,7}',
  reminders_enabled boolean not null default true,
  reminder_offsets int[],  -- 0016: this flat's own reminder days (−30…30, ≤ 8); null = org_settings.reminder_offsets
  invoice_prefix text not null default 'INV',
  receipt_prefix text not null default 'RCP',
  upi_id text, bank_details jsonb, logo_key text,
  brand_name text check (char_length(brand_name) between 1 and 60), -- P1-SET-05; null = organizations.name (20261208090000)
  razorpay_secret_id uuid,                     -- vault.secrets id, never the secret itself (key secret + webhook secret JSON, ADR-030)
  razorpay_key_id text,                        -- owner's rzp_live_/rzp_test_ key id (0015)
  updated_at timestamptz not null default now()
);
create table number_sequences (
  org_id uuid references organizations(id),
  seq_type text check (seq_type in ('INVOICE','RECEIPT')),
  fy text,                                     -- '2026-27'
  next_value int not null default 1,
  primary key (org_id, seq_type, fy)
);
create or replace function next_number(p_org uuid, p_type text, p_fy text) returns int
language plpgsql as $$
declare v int;
begin
  insert into number_sequences(org_id, seq_type, fy) values (p_org, p_type, p_fy)
  on conflict do nothing;
  update number_sequences set next_value = next_value + 1
   where org_id = p_org and seq_type = p_type and fy = p_fy
  returning next_value - 1 into v;
  return v;
end $$;

-- property ------------------------------------------------------------
create table properties (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references organizations(id),
  name text not null, address text, city text, state text, pincode text, photo_key text,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  created_by uuid, deleted_at timestamptz, version int not null default 0
);
create table blocks (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references organizations(id),
  property_id uuid not null references properties(id),
  name text not null,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  deleted_at timestamptz
);
create unique index blocks_uq on blocks (property_id, name) where deleted_at is null;

create table flats (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references organizations(id),
  property_id uuid not null references properties(id),
  block_id uuid references blocks(id),
  number text not null,
  floor int,
  type text not null check (type in ('ROOM','1RK','1BHK','2BHK','3BHK','4BHK','SHOP','OFFICE','OTHER')),
  area_sqft numeric(10,2) check (area_sqft > 0),
  status text not null default 'VACANT' check (status in ('VACANT','OCCUPIED','MAINTENANCE')),
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  created_by uuid, deleted_at timestamptz, version int not null default 0
);
create unique index flats_uq on flats (property_id, coalesce(block_id, '00000000-0000-0000-0000-000000000000'::uuid), number)
  where deleted_at is null;
create index flats_number_trgm on flats using gin (number gin_trgm_ops);

-- occupant ------------------------------------------------------------
create table occupants (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references organizations(id),
  flat_id uuid not null references flats(id),
  name text not null, phone text, email text,
  kind text not null check (kind in ('TENANT','FAMILY','SELF')),
  members_count int not null default 1,
  id_proof_type text, id_proof_last4 text check (id_proof_last4 ~ '^[0-9A-Z]{4}$'),
  emergency_contact jsonb,
  status text not null default 'ACTIVE' check (status in ('ACTIVE','MOVED_OUT')),
  user_id uuid references users(id),           -- P2
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  created_by uuid, deleted_at timestamptz, version int not null default 0
);
create index occupants_flat_idx on occupants (flat_id, status);
create index occupants_search_idx on occupants
  using gin (to_tsvector('simple', coalesce(name,'') || ' ' || coalesce(phone,'')));

create table leases (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references organizations(id),
  flat_id uuid not null references flats(id),
  occupant_id uuid not null references occupants(id),
  start_date date not null, end_date date,
  monthly_rent numeric(12,2) not null check (monthly_rent >= 0),
  deposit_amount numeric(12,2) not null default 0,
  rent_increase_pct numeric(5,2) not null default 0,
  due_day int not null check (due_day between 1 and 28),    -- payment day (0015); default from org_settings
  grace_days int not null check (grace_days between 0 and 15),
  status text not null default 'ACTIVE' check (status in ('ACTIVE','ENDED','TERMINATED')),
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  created_by uuid, deleted_at timestamptz, version int not null default 0,
  check (end_date is null or end_date >= start_date)
);
create unique index leases_one_active on leases (flat_id) where status = 'ACTIVE' and deleted_at is null;

create table deposits (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references organizations(id),
  lease_id uuid not null unique references leases(id),
  amount numeric(12,2) not null, received numeric(12,2) not null default 0,
  refunded numeric(12,2) not null default 0, deductions jsonb not null default '[]',
  status text not null default 'PENDING' check (status in ('PENDING','HELD','SETTLED')),
  updated_at timestamptz not null default now(), version int not null default 0
);
create table occupant_documents (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references organizations(id),
  occupant_id uuid not null references occupants(id),
  doc_type text not null check (doc_type in ('AGREEMENT','ID_PROOF','POLICE_VERIFICATION','PHOTO','OTHER')),
  file_key text not null,
  status text not null default 'APPROVED' check (status in ('PENDING','APPROVED','REJECTED')),
  uploaded_by uuid, created_at timestamptz not null default now(), deleted_at timestamptz
);

-- billing -------------------------------------------------------------
create table flat_charges (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references organizations(id),
  flat_id uuid not null references flats(id),
  charge_type text not null check (charge_type in ('MAINTENANCE','WATER','ELECTRICITY','PARKING','OTHER')),
  calc text not null check (calc in ('FIXED','PER_SQFT','PER_UNIT')),
  rate numeric(12,2) not null check (rate >= 0),
  label text,
  active_from date not null, active_to date,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  deleted_at timestamptz
);
create table invoices (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references organizations(id),
  flat_id uuid not null references flats(id),
  occupant_id uuid references occupants(id),
  lease_id uuid references leases(id),
  invoice_no text not null,
  kind text not null check (kind in ('MONTHLY','ADHOC','FINAL')),
  period text check (period ~ '^\d{4}-\d{2}$'),          -- '2026-12'
  issue_date date not null, due_date date not null,
  subtotal numeric(12,2) not null default 0,
  late_fee numeric(12,2) not null default 0,
  grace_days int not null default 3,                       -- copied from the lease (0015); OVERDUE after due_date + grace_days
  discount numeric(12,2) not null default 0,
  total numeric(12,2) not null default 0,
  amount_paid numeric(12,2) not null default 0 check (amount_paid >= 0),
  status text not null default 'UNPAID' check (status in ('UNPAID','PARTIAL','PAID','OVERDUE','CANCELLED')),
  pdf_key text, cancel_reason text,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  created_by uuid, version int not null default 0,
  check (amount_paid <= total)
);
-- one monthly invoice per flat per month, even if cancelled; a replacement after cancelling is an ADHOC invoice.
-- generation inserts with: on conflict (flat_id, period) where kind = 'MONTHLY' do nothing
create unique index invoices_monthly_uq on invoices (flat_id, period) where kind = 'MONTHLY';
create unique index invoices_no_uq on invoices (org_id, invoice_no);
create index invoices_status_idx on invoices (org_id, status, due_date);

create table invoice_items (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references organizations(id),
  invoice_id uuid not null references invoices(id) on delete cascade,
  charge_type text not null,                    -- RENT, MAINTENANCE, ..., LATE_FEE
  description text not null,
  qty numeric(12,3) not null default 1, rate numeric(12,2) not null, amount numeric(12,2) not null
);
create unique index invoice_items_one_late_fee on invoice_items (invoice_id) where charge_type = 'LATE_FEE';

-- payment -------------------------------------------------------------
create table payments (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references organizations(id),
  invoice_id uuid references invoices(id),
  occupant_id uuid references occupants(id),
  type text not null default 'INVOICE' check (type in ('INVOICE','DEPOSIT','REFUND','REVERSAL','ADVANCE')), -- 0037
  amount numeric(12,2) not null check (amount > 0),
  mode text not null check (mode in ('CASH','UPI','CHEQUE','BANK','ONLINE')),
  reference text, note text,
  paid_at timestamptz not null default now(),
  receipt_no text, receipt_key text,
  source text not null default 'MANUAL' check (source in ('MANUAL','RAZORPAY')),
  gateway_payment_id text,
  reverses_payment_id uuid references payments(id),
  advance_id uuid references payments(id), -- 0037: the advance a bill was paid from
  created_at timestamptz not null default now(), created_by uuid
);
create unique index payments_gateway_uq on payments (gateway_payment_id, invoice_id) where gateway_payment_id is not null; -- 0015: one online payment may pay several bills
create unique index payments_gateway_deposit_uq on payments (gateway_payment_id) where gateway_payment_id is not null and invoice_id is null; -- 0017: nulls are distinct, so deposits need their own
create index payments_org_date_idx on payments (org_id, paid_at);

create table payment_links (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references organizations(id),
  invoice_id uuid not null references invoices(id),
  gateway_link_id text not null unique, short_url text not null,
  status text not null default 'CREATED' check (status in ('CREATED','PAID','EXPIRED','CANCELLED')),
  created_at timestamptz not null default now()
);

-- expense / complaint / notice ---------------------------------------
create table expenses (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references organizations(id),
  property_id uuid not null references properties(id),
  category text not null, amount numeric(12,2) not null check (amount > 0),
  expense_date date not null, vendor_name text, note text, bill_key text,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  created_by uuid, deleted_at timestamptz
);
create index expenses_org_date_idx on expenses (org_id, expense_date);

create table complaints (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references organizations(id),
  property_id uuid not null references properties(id),
  flat_id uuid references flats(id),            -- null = common area
  raised_by uuid references users(id),
  category text not null,
  priority text not null default 'MEDIUM' check (priority in ('LOW','MEDIUM','HIGH','URGENT')),
  title text not null, description text,
  status text not null default 'OPEN' check (status in ('OPEN','IN_PROGRESS','RESOLVED','CLOSED','REOPENED')),
  assigned_to uuid, resolved_at timestamptz,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  deleted_at timestamptz, version int not null default 0
);
create index complaints_status_idx on complaints (org_id, status);
create table complaint_attachments (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references organizations(id),
  complaint_id uuid not null references complaints(id),
  file_key text not null, created_at timestamptz not null default now()
);
create table notices (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references organizations(id),
  title text not null, body text not null,     -- body may be '' when voice_key is set
  voice_key text,                               -- P1-VOICE-01: a voice notice, notices/<org>/...
  audience text not null check (audience in ('ALL','PROPERTY','FLATS')),
  property_id uuid references properties(id),
  channels text[] not null default '{}',        -- SMS, WHATSAPP, PUSH
  published_at timestamptz,
  created_at timestamptz not null default now(), created_by uuid, deleted_at timestamptz
);
create table notice_targets (
  notice_id uuid references notices(id) on delete cascade,
  flat_id uuid references flats(id),
  org_id uuid not null references organizations(id),
  primary key (notice_id, flat_id)
);

-- logs ------------------------------------------------------------------
create table message_logs (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references organizations(id),
  channel text not null check (channel in ('SMS','WHATSAPP','PUSH','EMAIL')),
  recipient text not null, template text not null,
  status text not null default 'QUEUED' check (status in ('QUEUED','SENT','DELIVERED','FAILED')),
  provider_msg_id text, related_type text, related_id uuid, error text,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index message_logs_org_idx on message_logs (org_id, created_at desc);
create table audit_logs (
  id bigint generated always as identity primary key,
  org_id uuid, user_id uuid, entity text not null, entity_id uuid,
  action text not null check (action in ('INSERT','UPDATE','DELETE')),
  before jsonb, after jsonb, at timestamptz not null default now()
);
```

## 4. Phase 1 views & functions

| Object | Purpose |
|---|---|
| `next_number(org, type, fy)` | Gap-safe invoice/receipt numbers |
| `custom_access_token_hook(event jsonb)` | Adds `org_id`, `app_role`, `user_id` claims from `public.users` (never overwrites the standard `role` claim) |
| `v_flat_balance` | Due per flat = Σ(invoice total − amount_paid) for non-cancelled invoices |
| `v_defaulters` | Flats with OVERDUE invoices, amount and days overdue |
| `v_advance` | What is left of each advance (ADR-053) |
| `v_income` | Money received, signed, each rupee once (ADR-053) |
| `dashboard_summary(p_month, p_property)` | Dashboard numbers + 6-month series in one call (security invoker). Replaces the planned `mv_monthly_summary` until it is too slow |
| `fn_apply_overdue_and_late_fees()` | Cron 01:00 IST |
| Cron `due-reminders` | 09:00 IST → `pgmq.send('jobs', SEND_REMINDERS)` → Spring `NoticeService` |
| Cron `keep-api-awake` | Every 10 min → `net.http_get` on the API health check (pg_net), so Render's free plan never sleeps. Production only: `supabase/oneoff/20261208_keep_api_awake.sql` (ADR-035) |
| `audit_trigger()` | On invoices, invoice_items, payments, leases, deposits, occupants |

## 5. RLS policy patterns

```sql
alter table invoices enable row level security;

-- admins (owner + sub-admin) read their org
create policy admin_read on invoices for select
  using (org_id = auth_org() and auth_role() in ('OWNER_ADMIN','SUB_ADMIN'));

-- residents read their flats (P2)
create policy resident_read on invoices for select
  using (auth_role() = 'RESIDENT'
         and flat_id in (select flat_id from user_flats where user_id = auth.uid()));

-- no insert/update/delete policies: Spring (bypass role) is the only writer
```

| Table group | Admin | Resident (P2) | Guard (P3) |
|---|---|---|---|
| properties, flats, blocks | org | own flats | own properties |
| invoices, invoice_items, payments | org | own flats | — |
| complaints, comments | org | own flats / raised_by | — |
| notices | org | targeted to own flats | — |
| notifications | own user_id | own user_id | own user_id |
| visitor_entries, parcels, passes | org | own flats | own properties |
| sos_alerts | org | own | own properties |
| message_logs, audit_logs | org (OWNER_ADMIN) | — | — |
| plans, plan_features | read all | read all | — |

**Every table must have a pgTAP test** in `supabase/tests/` proving a user from org A cannot read org B, and app roles cannot write.

## 6. Phase 2 tables

| Table | Key columns | Notes |
|---|---|---|
| `resident_invites` | occupant_id, flat_id, relation (PRIMARY, FAMILY), name, email, phone, expires_at, sent_count, accepted_at, revoked_at, failed_logins, locked_until | ADR-033: name (case-sensitive) + phone + PIN sign-in; no expiry (expires_at unused); `locked_until = 'infinity'` until Reset PIN; FAMILY rows are the family members |
| `resident_invite_pins` | invite_id (pk), org_id, pin_hash (scrypt, `salt:hash`), created_at | The tenant's password (ADR-050). RLS on, **no policies**: only the server reads it |
| `user_flats` | user_id, flat_id, relation (PRIMARY, FAMILY) | PK (user_id, flat_id); RLS source for residents |
| `complaint_comments` | complaint_id, author_id, body, file_keys text[] | Realtime |
| ~~`complaint_ratings`~~ | — | columns `complaints.rating`, `complaints.feedback` instead (ADR-026) |
| `device_tokens` | user_id, fcm_token unique, platform, last_seen | deferred until FCM keys exist |
| `notifications` | user_id, type, title, body, data jsonb, read_at | Realtime |
| `notice_reads` | notice_id, user_id, read_at | PK (notice_id, user_id) |
| `lease_requests` | lease_id, type (RENEW, VACATE), requested_date, status, decided_by | |
| ~~`payment_orders`~~ | — | not needed: Razorpay order notes carry org + invoice (ADR-026) |

## 7. Phase 3 tables

| Group | Tables | Notes |
|---|---|---|
| Access | `user_permissions(user_id, permission)`, `user_properties(user_id, property_id)` | |
| Gate | `guard_shifts`, `visitors`, `visitor_entries`, `preapproved_passes`, `daily_helps`, `daily_help_flats`, `daily_help_attendance`, `parcels`, `sos_alerts`, `patrol_checkpoints`, `patrol_logs` | offline tables have `client_uuid uuid unique`; `visitor_entries` + `sos_alerts` in Realtime publication |
| Staff | `staff`, `staff_attendance`, `vendors`, `complaint_assignments` | |
| Parking | `vehicles` (unique org + number), `parking_slots`, `vehicle_logs` | |
| Utilities | `meter_readings` ✅ built (flat_id, occupant_id, read_on, reading, previous, units, rate, amount, photo_key, ai_reading, invoice_id, deleted_at; the newest row per flat is its last reading; resident reads own), `shared_bills`, `shared_bill_splits` | |
| Utilities | `main_meter_readings` ✅ built (property_id, read_on, reading, previous, units): the owner's main meter over the tenants' sub-meters; `properties.main_meter` switches it on |
| Lease | `autopay_mandates`, `lease_templates`, `lease_documents`, `move_checklists`, `checklist_items` | |
| Amenities | `amenities`, `amenity_bookings` | exclusion constraint on `tstzrange(start_at, end_at)` per amenity |

## 8. Supabase extensions & config

| Extension / feature | Why |
|---|---|
| `pgcrypto` | `gen_random_uuid()` |
| `pg_trgm` | fuzzy search on flat numbers, names, phones |
| `pg_cron` | Supabase Cron |
| `pgmq` | Supabase Queues (`jobs`, `notify`, `documents`, `gate_timeouts` + DLQs) |
| `supabase_vault` | per-org secrets |
| `pgtap` | RLS tests |
| Realtime publication | `notifications`, `complaint_comments` (P2), `visitor_entries`, `sos_alerts` (P3) |

## 9. Seed data (`supabase/seed.sql`)

- Plans: FREE (25 flats, 0 msgs), BASIC (₹9, 150 flats, 500 msgs), PRO (₹19, unlimited, 2,000), PREMIUM (₹29, unlimited, 5,000) + plan_features.
- Demo org "Sunrise Rentals": 2 properties, 3 blocks, 40 flats, 30 active leases, 3 months of invoices and payments, 10 complaints.
- Test users (dev/staging only): owner, sub-admin, 2 residents, 1 guard — credentials only in `.env.example`, never real people.

---

## Migration log

> Add one row per migration, newest first. Status: ⬜ planned · ⏳ in PR · ✅ applied to prod.

| # | File | Phase | What it does | Status |
|---|---|---|---|---|
| 0029 | `20261220090000_meter_readings.sql` | 3 | `meter_readings` (RLS: admin, resident own), `flats.meter_code`, `org_settings.electricity_rate`; test `0030_meter_readings.test.sql` (ADR-049) | ✅ new project 2026-12-20 |
| 0031 | `20261222090000_main_meter.sql` | 3 | `main_meter_readings` (RLS: admin read only), `properties.main_meter` |
| 0032 | `20261222100000_voice.sql` | 2 | `notices.voice_key`; bucket `files` also takes audio/webm, audio/mp4, audio/ogg, audio/mpeg | ✅ prod 2026-12-22 |
| 0033 | `20261224090000_single_room.sql` | 2 | `flats.type` also takes `ROOM` (single room) | ✅ prod 2026-12-24 |
| 0034 | `20261227090000_message_language.sql` | 3 | `org_settings.message_language` (default `en`), `occupants.message_language` (null = the organization's); both only en/hi/mr; test `0034_message_language.test.sql` | ✅ prod 2026-12-27 |
| 0035 | `20261228090000_household.sql` | 3 | `leases.household` (`FAMILY`, `BACHELORS`, null = not asked), document type `FAMILY_PHOTO`; the payer is `leases.occupant_id`, the other bachelors are `TENANT` occupants of the flat without a lease; test `0035_household.test.sql` | ✅ prod 2026-12-27 |
| 0036 | `20261228120000_family_relation.sql` | 3 | `occupants.relation` (WIFE, SON, MOTHER, … OTHER; null = not asked), for occupants of kind `FAMILY`; test `0036_family_relation.test.sql` | ✅ prod 2026-12-28 |
| 0037 | `20261231090000_advance_rent.sql` | 1 | `payments.advance_id`, type and mode `ADVANCE`; views `v_advance`, `v_income`; `dashboard_summary` counts from `v_income` and returns `todo`; `fn_notify_payment` texts (ADR-053); test `0037_advance_rent.test.sql` | ✅ prod 2026-12-31 |
| 0038 | `20270101090000_caretakers_room_photos.sql` | 1 | role `CARETAKER`; tables `caretakers` (server only: RLS without a policy, no grants) and `room_photos` (owner and the tenant of the lease read) (ADR-054); test `0038_caretakers_room_photos.test.sql` | ✅ prod 2026-12-31 |
| 0028 | `20261219110000_worker_cron.sql` | 2 | `pg_net` + Cron job `queue-worker`: every 10 s calls the `worker` Edge Function while a queue has a due message (address and key in Vault: `worker_url`, `worker_key`); cron history purge (ADR-048) | ✅ new project 2026-12-19 |
| 0027 | `20261219100000_rate_hits.sql` | 2 | `rate_hits` (key, at): hourly limits shared by all function instances; server only, no policies (ADR-048) | ✅ new project 2026-12-19 |
| 0026 | `20261219090000_lock_functions_grants.sql` | 2 | Explicit privileges: `notify_flat` no longer callable by app users, visitors read nothing, signed-in users only read under RLS (ADR-048) | ✅ new project 2026-12-19 |
| 0025 | `20261215090000_rent_agreements.sql` | 2 | `rent_agreements` (org, flat, lease, occupant, WAITING_TENANT/SUBMITTED/IN_PROCESS/REGISTERED/REJECTED/CANCELLED, `owner_part` + `tenant_part` jsonb, reject reason + `fix_by`, `agreement_key`, `owner_seen_at`; one open per lease; SUBMITTED needs the tenant part, REGISTERED the file, REJECTED a reason and who fixes it) and `agreement_profiles` (one per org: owner, witness 1, property documents); admin read RLS only, residents read through Spring; notification type AGREEMENT; test `0025_rent_agreements.test.sql` (ADR-044) | ✅ prod 2026-12-12 |
| 0024 | `20261214090000_police_verification.sql` | 2 | `police_verifications` (org, flat, occupant, SUBMITTED/APPROVED/REJECTED, `details` jsonb, photo / ID / certificate keys, reject reason, `owner_seen_at`; one open per occupant; APPROVED needs a certificate, REJECTED a reason; admin + own-resident read RLS, no app writes); test `0024_police_verification.test.sql` (ADR-043) | ✅ prod 2026-12-09 |
| 0023 | `20261213090000_owner_invites.sql` | OPS | `owner_invites` (platform-wide, no org_id like `plans`; RLS on, no policies: Spring only); one open invite per email / mobile; email or mobile required; test `0023_owner_invites.test.sql` (ADR-042) | ✅ prod 2026-12-09 |
| 0022 | `20261212090000_super_admin.sql` | OPS | `organizations.status_reason`, `users.status_reason` (≤ 300); `announcements` (platform-wide, no org_id like `plans`: owners/staff read live rows for their plan) + `announcement_dismissals` (own rows); no app writes. Operator actions logged by Spring in `audit_logs` with only `{op, reason}`; test `0022_super_admin.test.sql` (ADR-041) | ✅ prod 2026-12-09 |
| 0021 | `20261211090000_payment_proofs.sql` | 2 | `org_settings.upi_qr_key`; `payment_proofs` (one bill or deposit, amount, 12-digit UTR, screenshot key, PENDING/APPROVED/REJECTED + reason, payment_id, `ai_read` jsonb + `ai_flags` text[] (ADR-038); unique UTR per org unless rejected, one PENDING per bill/deposit; admin + own-resident read RLS); test `0021_payment_proofs.test.sql` (ADR-037) | ✅ prod 2026-12-08 |
| 0020 | `20261210090000_kyc_review.sql` | 2 | `occupants.kyc_status` (NOT_SUBMITTED/SUBMITTED/APPROVED/REJECTED), `kyc_reviewed_at`, `kyc_reviewed_by` → users, `kyc_reject_reason` (≤ 300); backfill SUBMITTED; partial index `occupants_kyc_review`; test `0020_kyc_review.test.sql` (ADR-036) | ✅ prod 2026-12-08 |
| 0019 | `20261209090000_resident_pin_login.sql` | 2 | `resident_invites.failed_logins/locked_until`; `resident_invite_pins` (no app access); test `0019_resident_pin_login.test.sql`. One-off after it: `supabase/oneoff/20261209_resident_start_fresh.sql` | ⏳ |
| 0018 | `20261208090000_branding.sql` | 1 | `org_settings.brand_name` (P1-SET-05 white-label; null = organization name) | ✅ prod 2026-12-08 |
| 0008 | `20261205090000_storage_bucket.sql` | 1 | Supabase Storage bucket `files` (private, 10 MB, PDF/JPG/PNG); replaces R2 (ADR-024) | ⏳ |
| 0009 | `20261205100000_claims_fallback.sql` | 1 | `auth_org()`/`auth_role()` fall back to the caller's users row when the token has no claims (ADR-025) | ✅ dev |
| 0010 | `20261205110000_defaulters_phone.sql` | 1 | `v_defaulters` gains `occupant_phone` (dashboard call / WhatsApp) | ✅ dev |
| 0011 | `20261206090000_resident_app.sql` | 2 | resident_invites, user_flats, notifications, notice_reads, lease_requests; `complaints.rating/feedback`; `my_flats()`, `my_occupants()`, `my_properties()`; resident read RLS on flats, occupancy, leases, deposits, documents, invoices, payments, complaints, comments (not internal), notices; triggers: notifications on bill / payment / notice / complaint reply or status, move-out deletes `user_flats`; Realtime on notifications, complaint_comments, complaints; test `0011_resident_app.test.sql` (19 checks) | ✅ dev |
| 0012 | `20261206100000_account_anonymise.sql` | 2 | `fn_anonymise_deleted_users()` + Cron 20:30 UTC (P2-RNT-07) | ✅ dev |
| 0013 | `20261206110000_tenant_kyc.sql` | 2 | `occupant_documents` types AADHAAR, PAN, SIGNATURE + `id_last4` (last 4 only, never the full number); `occupants.permanent_address`, `occupation`, `profile_submitted_at`; test `0013_tenant_kyc.test.sql` (4 checks) | ✅ dev |
| 0014 | `20261206120000_occupant_full_profile.sql` | 2 | document type PASSPORT; `occupants.date_of_birth`, `gender` (M/F/T), `police_station`, `police_verification_ref`, `police_verification_status` (NOT_STARTED, APPLIED, VERIFIED, REJECTED), `police_verified_on`; test `0014_occupant_full_profile.test.sql` (4 checks) | ✅ dev |
| 0017 | `20261207090000_deposit_online_once.sql` | 2 | `payments_gateway_deposit_uq` (gateway_payment_id) where invoice_id is null: one Razorpay payment records a deposit once; `fn_notify_payment` also notifies DEPOSIT payments | ⏳ in PR (not applied: hosted DB is production) |
| 0016 | `20261206150000_flat_reminder_offsets.sql` | 1 | `flats.reminder_offsets int[]` (null = organization default), P1-NOT-04 | ✅ dev |
| 0015 | `20261206130000_rent_terms_owner_razorpay.sql` | 1/2 | `leases.due_day/grace_days` (backfilled from org_settings), `invoices.grace_days`, `org_settings.razorpay_key_id`; `payments_gateway_uq` now (gateway_payment_id, invoice_id); `fn_apply_overdue_and_late_fees` uses the bill's grace; server-only `fn_set/get_razorpay_secret` (Vault, ADR-030) | ✅ dev |
| 0007 | `20261204140000_cron_queues.sql` | 1 | pg_cron + pgmq; queues jobs/notify + DLQs; Cron (UTC): invoice-generation 19:00, overdue-late-fees 19:15, due-reminders 03:30, razorpay-reconcile 21:30, plan-expiry 18:35, weekly message-log purge | ⏳ |
| 0006 | `20261204130000_views_functions.sql` | 1 | `v_flat_balance`, `v_defaulters` (security_invoker), `dashboard_summary(month, property)` (plain function instead of `mv_monthly_summary` — refresh-free; switch if > 2 s at 500 flats), `fn_apply_overdue_and_late_fees()`, `audit_trigger()` on money tables | ⏳ |
| 0005 | `20261204120000_expenses_complaints_notices.sql` | 1 | expenses, complaints, complaint_attachments, **complaint_comments created now** (`internal` flag: admin notes P1 + resident chat P2 in one thread), notices, notice_targets, message_logs (unique reminder per invoice+template+channel), audit_logs | ⏳ |
| 0004 | `20261204110000_billing_payments.sql` | 1 | flat_charges, invoices (one MONTHLY per flat+period), invoice_items (one late-fee line), payments (+ `flat_id`, `deposit_id`, `idempotency_key`, mode `DEPOSIT`, one reversal per payment — ADR-023), payment_links; `flats.reminders_enabled`, `org_settings.allow_partial_payments` | ⏳ |
| 0003 | `20261204100000_occupants_leases.sql` | 1 | occupants (E.164 phone, ID last 4 only), leases (one ACTIVE per flat, `ended_on`), deposits (refunded ≤ received), occupant_documents; test `0003_phase1_tables.test.sql` (20 checks: constraints, late fee once, balances, org isolation, no app writes) | ⏳ |
| 0002a | `20261204090000_properties.sql` | 1 | properties, blocks, flats (unique number per property + block, pincode check), admin read RLS; test `tests/database/0002a_properties.test.sql` | ⏳ |
| 0001b | `20261203140100_plans.sql` | 1 | 4 plans + plan_features from PRD §9 (upsert, re-runnable) | ⏳ |
| 0006 | `…_cron_jobs.sql` | 1 | Cron schedules + queues | ⬜ |
| 0005 | `…_views_functions.sql` | 1 | next_number, balances, summaries, overdue, reminders, audit trigger | ⬜ |
| 0004 | `…_rls_policies.sql` | 1 | RLS on all P1 tables | ⬜ |
| 0003 | `…_billing_payments.sql` | 1 | flat_charges → payment_links | ⬜ |
| 0002 | `…_core_tables.sql` | 1 | occupants → occupant_documents, expenses, complaints, notices, logs (properties/blocks/flats moved to 0002a) | ⬜ |
| 0001 | `20261203140000_platform_auth.sql` | 1 | extensions, plans, organizations, users, settings, sequences, `next_number`, token hook, RLS read policies for these tables; test `tests/database/0001_platform_auth.test.sql` | ⏳ not yet run (needs Supabase CLI + Docker) |
