-- 0003 billing & payments (database.md §3; PRD P1-BILL, P1-PAY).
-- Additions to the database.md DDL: payments.deposit_id (deposit/refund link, P1-PAY-07),
-- payments.idempotency_key (ADR-023), one reversal per payment, org_settings.late_fee + reminder flag per flat.

create table public.flat_charges (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id),
  flat_id uuid not null references public.flats(id),
  charge_type text not null check (charge_type in ('MAINTENANCE','WATER','ELECTRICITY','PARKING','OTHER')),
  calc text not null check (calc in ('FIXED','PER_SQFT','PER_UNIT')),
  rate numeric(12,2) not null check (rate >= 0),
  label text,
  active_from date not null, active_to date,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  check (active_to is null or active_to >= active_from)
);
create index flat_charges_flat_idx on public.flat_charges (flat_id) where deleted_at is null;
create index flat_charges_org_idx on public.flat_charges (org_id);

create table public.invoices (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id),
  flat_id uuid not null references public.flats(id),
  occupant_id uuid references public.occupants(id),
  lease_id uuid references public.leases(id),
  invoice_no text not null,
  kind text not null check (kind in ('MONTHLY','ADHOC','FINAL')),
  period text check (period ~ '^\d{4}-\d{2}$'),
  issue_date date not null, due_date date not null,
  subtotal numeric(12,2) not null default 0 check (subtotal >= 0),
  late_fee numeric(12,2) not null default 0 check (late_fee >= 0),
  discount numeric(12,2) not null default 0 check (discount >= 0),
  total numeric(12,2) not null default 0 check (total >= 0),
  amount_paid numeric(12,2) not null default 0 check (amount_paid >= 0),
  status text not null default 'UNPAID' check (status in ('UNPAID','PARTIAL','PAID','OVERDUE','CANCELLED')),
  pdf_key text, cancel_reason text, cancelled_at timestamptz,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  created_by uuid, version int not null default 0,
  check (amount_paid <= total),
  check (kind <> 'MONTHLY' or period is not null),
  check (status <> 'CANCELLED' or cancel_reason is not null)
);
-- P1-BILL rule: one monthly invoice per flat per month, even if cancelled (replacement = ADHOC).
create unique index invoices_monthly_uq on public.invoices (flat_id, period) where kind = 'MONTHLY';
create unique index invoices_no_uq on public.invoices (org_id, invoice_no);
create index invoices_status_idx on public.invoices (org_id, status, due_date);
create index invoices_flat_idx on public.invoices (flat_id, issue_date desc);

create table public.invoice_items (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id),
  invoice_id uuid not null references public.invoices(id) on delete cascade,
  charge_type text not null check (charge_type in ('RENT','MAINTENANCE','WATER','ELECTRICITY','PARKING','OTHER','LATE_FEE')),
  description text not null,
  qty numeric(12,3) not null default 1 check (qty > 0),
  rate numeric(12,2) not null check (rate >= 0),
  amount numeric(12,2) not null check (amount >= 0)
);
-- P1-BILL-08: one late-fee line per invoice, ever.
create unique index invoice_items_one_late_fee on public.invoice_items (invoice_id) where charge_type = 'LATE_FEE';
create index invoice_items_invoice_idx on public.invoice_items (invoice_id);

create table public.payments (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id),
  invoice_id uuid references public.invoices(id),
  occupant_id uuid references public.occupants(id),
  flat_id uuid references public.flats(id),
  deposit_id uuid references public.deposits(id),
  type text not null default 'INVOICE' check (type in ('INVOICE','DEPOSIT','REFUND','REVERSAL')),
  amount numeric(12,2) not null check (amount > 0),
  mode text not null check (mode in ('CASH','UPI','CHEQUE','BANK','ONLINE','DEPOSIT')),   -- DEPOSIT = dues paid from the deposit at move-out
  reference text, note text,
  paid_at timestamptz not null default now(),
  receipt_no text, receipt_key text,
  source text not null default 'MANUAL' check (source in ('MANUAL','RAZORPAY')),
  gateway_payment_id text,
  reverses_payment_id uuid references public.payments(id),
  idempotency_key text,
  created_at timestamptz not null default now(), created_by uuid,
  check (type <> 'INVOICE' or invoice_id is not null),
  check (type not in ('DEPOSIT','REFUND') or deposit_id is not null),
  check (type <> 'REVERSAL' or reverses_payment_id is not null)
);
create unique index payments_gateway_uq on public.payments (gateway_payment_id) where gateway_payment_id is not null;
create unique index payments_idem_uq on public.payments (org_id, idempotency_key) where idempotency_key is not null;
create unique index payments_receipt_uq on public.payments (org_id, receipt_no) where receipt_no is not null;
create unique index payments_one_reversal on public.payments (reverses_payment_id) where reverses_payment_id is not null;
create index payments_org_date_idx on public.payments (org_id, paid_at desc);
create index payments_invoice_idx on public.payments (invoice_id);
create index payments_flat_idx on public.payments (flat_id, paid_at desc);

create table public.payment_links (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations(id),
  invoice_id uuid not null references public.invoices(id),
  gateway_link_id text not null unique, short_url text not null,
  amount numeric(12,2) not null check (amount > 0),
  status text not null default 'CREATED' check (status in ('CREATED','PAID','EXPIRED','CANCELLED')),
  created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create index payment_links_invoice_idx on public.payment_links (invoice_id);

-- P1-NOT-04: reminders on/off per flat (org switch is org_settings.reminders_enabled).
alter table public.flats add column reminders_enabled boolean not null default true;
-- P1-BILL-02 extras not in 0001: allow partial online payments (P2-RBL-04).
alter table public.org_settings add column allow_partial_payments boolean not null default true;

create trigger flat_charges_updated_at  before update on public.flat_charges  for each row execute function public.set_updated_at();
create trigger invoices_updated_at      before update on public.invoices      for each row execute function public.set_updated_at();
create trigger payment_links_updated_at before update on public.payment_links for each row execute function public.set_updated_at();

alter table public.flat_charges  enable row level security;
alter table public.invoices      enable row level security;
alter table public.invoice_items enable row level security;
alter table public.payments      enable row level security;
alter table public.payment_links enable row level security;

create policy flat_charges_admin_read on public.flat_charges for select to authenticated
  using (org_id = public.auth_org() and public.auth_role() in ('OWNER_ADMIN','SUB_ADMIN') and deleted_at is null);
create policy invoices_admin_read on public.invoices for select to authenticated
  using (org_id = public.auth_org() and public.auth_role() in ('OWNER_ADMIN','SUB_ADMIN'));
create policy invoice_items_admin_read on public.invoice_items for select to authenticated
  using (org_id = public.auth_org() and public.auth_role() in ('OWNER_ADMIN','SUB_ADMIN'));
create policy payments_admin_read on public.payments for select to authenticated
  using (org_id = public.auth_org() and public.auth_role() in ('OWNER_ADMIN','SUB_ADMIN'));
create policy payment_links_admin_read on public.payment_links for select to authenticated
  using (org_id = public.auth_org() and public.auth_role() in ('OWNER_ADMIN','SUB_ADMIN'));
