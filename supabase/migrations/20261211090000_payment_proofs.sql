-- ADR-037 / P2-RBL-03, P1-PAY-01: no payment gateway. The resident pays the owner's UPI ID / QR with any UPI app,
-- then uploads the screenshot with the UTR and amount for ONE bill (or the deposit). The owner approves (Spring then
-- records a normal UPI payment, reference = UTR) or rejects with a reason (the resident can upload again).
alter table public.org_settings add column upi_qr_key text;   -- the owner's UPI QR image (Storage key qr/<org>/...)

create table public.payment_proofs (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.organizations (id),
  flat_id uuid not null references public.flats (id),
  occupant_id uuid not null references public.occupants (id),
  invoice_id uuid references public.invoices (id),
  deposit_id uuid references public.deposits (id),
  amount numeric(12,2) not null check (amount > 0),
  utr text not null check (utr ~ '^[0-9]{12}$'),
  file_key text not null,
  status text not null default 'PENDING' check (status in ('PENDING', 'APPROVED', 'REJECTED')),
  reject_reason text check (char_length(reject_reason) <= 300),
  payment_id uuid references public.payments (id),
  ai_read jsonb,   -- ADR-038: what OpenAI read from the screenshot {ok, status, utr, amount, paidAt, payeeUpi, payeeName, app}
  ai_flags text[] not null default '{}',   -- READ_FAILED, NOT_SUCCESS, UTR_CHANGED, AMOUNT_CHANGED, PAYEE_MISMATCH, AMOUNT_NOT_BILL, DATE_OLD
  submitted_by uuid not null references public.users (id),
  reviewed_by uuid references public.users (id),
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  check ((invoice_id is null) <> (deposit_id is null)),
  check (status <> 'REJECTED' or reject_reason is not null),
  check (status <> 'APPROVED' or payment_id is not null)
);
-- one UTR is one payment (a rejected one may be sent again); one proof waiting per bill
create unique index payment_proofs_utr_uq on public.payment_proofs (org_id, utr) where status <> 'REJECTED';
create unique index payment_proofs_one_pending_inv on public.payment_proofs (invoice_id) where status = 'PENDING';
create unique index payment_proofs_one_pending_dep on public.payment_proofs (deposit_id) where status = 'PENDING';
create index payment_proofs_org_pending on public.payment_proofs (org_id) where status = 'PENDING';
create index payment_proofs_occupant on public.payment_proofs (occupant_id);

-- read only (rule 1): Spring writes
alter table public.payment_proofs enable row level security;
create policy payment_proofs_admin_read on public.payment_proofs for select to authenticated
  using (org_id = public.auth_org() and public.auth_role() in ('OWNER_ADMIN', 'SUB_ADMIN'));
create policy payment_proofs_resident_read on public.payment_proofs for select to authenticated
  using (public.is_resident() and org_id = public.auth_org() and occupant_id in (select public.my_occupants()));
