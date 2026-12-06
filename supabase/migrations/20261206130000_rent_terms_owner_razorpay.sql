-- P1-OCC-02 / P1-BILL-03 / P1-BILL-07: payment day and grace days live on the lease (a new lease can have new terms);
-- each bill keeps the grace it was made with, so changing a lease never re-dates old bills.
-- P1-PAY-04/05, P2-RBL-03 (ADR-030): rent is paid into the owner's own Razorpay account.
alter table public.leases
  add column due_day int check (due_day between 1 and 28),
  add column grace_days int check (grace_days between 0 and 15);
update public.leases l set due_day = s.due_day, grace_days = least(s.grace_days, 15)
  from public.org_settings s where s.org_id = l.org_id;
update public.leases set due_day = coalesce(due_day, 5), grace_days = coalesce(grace_days, 3);
alter table public.leases alter column due_day set not null, alter column grace_days set not null;

alter table public.invoices add column grace_days int not null default 3 check (grace_days between 0 and 30);
update public.invoices i set grace_days = s.grace_days from public.org_settings s where s.org_id = i.org_id;
update public.invoices i set grace_days = l.grace_days from public.leases l where l.id = i.lease_id;

-- Owner's Razorpay: key id is public (Checkout needs it); key secret + webhook secret are one Vault secret
-- (JSON) whose id is the existing org_settings.razorpay_secret_id (ADR-011).
alter table public.org_settings add column razorpay_key_id text check (razorpay_key_id ~ '^rzp_(test|live)_[A-Za-z0-9]+$');

-- One online payment may now pay several bills (oldest first): one payments row per bill, same gateway id.
drop index public.payments_gateway_uq;
create unique index payments_gateway_uq on public.payments (gateway_payment_id, invoice_id) where gateway_payment_id is not null;

-- Overdue uses the bill's own grace days.
create or replace function public.fn_apply_overdue_and_late_fees() returns int
language plpgsql security definer set search_path = '' as $$
declare
  today date := (now() at time zone 'Asia/Kolkata')::date;
  r record;
  fee numeric(12,2);
  n int := 0;
begin
  for r in
    select i.id, i.org_id, i.total, i.amount_paid, s.late_fee_type, s.late_fee_value
      from public.invoices i
      join public.org_settings s on s.org_id = i.org_id
     where i.status in ('UNPAID','PARTIAL')
       and i.due_date + i.grace_days < today
     for update of i skip locked
  loop
    fee := case r.late_fee_type
             when 'FIXED' then r.late_fee_value
             when 'PERCENT' then round((r.total - r.amount_paid) * r.late_fee_value / 100, 2)
             else 0 end;
    if fee > 0 and not exists (select 1 from public.invoice_items where invoice_id = r.id and charge_type = 'LATE_FEE') then
      insert into public.invoice_items (org_id, invoice_id, charge_type, description, qty, rate, amount)
      values (r.org_id, r.id, 'LATE_FEE', 'Late fee', 1, fee, fee);
      update public.invoices set late_fee = fee, total = total + fee, status = 'OVERDUE', version = version + 1 where id = r.id;
    else
      update public.invoices set status = 'OVERDUE', version = version + 1 where id = r.id;
    end if;
    n := n + 1;
  end loop;
  return n;
end $$;
revoke execute on function public.fn_apply_overdue_and_late_fees() from public, anon, authenticated;

-- Server-only Vault access for the owner's Razorpay secrets (Spring runs as postgres; apps never call these).
create or replace function public.fn_set_razorpay_secret(p_org uuid, p_secret text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare v_id uuid;
begin
  select razorpay_secret_id into v_id from public.org_settings where org_id = p_org for update;
  if v_id is null then
    v_id := vault.create_secret(p_secret, 'razorpay:' || p_org::text, 'Owner Razorpay key secret + webhook secret');
    update public.org_settings set razorpay_secret_id = v_id where org_id = p_org;
  else
    perform vault.update_secret(v_id, p_secret);
  end if;
  return v_id;
end $$;
create or replace function public.fn_get_razorpay_secret(p_org uuid) returns text
language sql security definer set search_path = '' stable as $$
  select d.decrypted_secret from public.org_settings s join vault.decrypted_secrets d on d.id = s.razorpay_secret_id
   where s.org_id = p_org
$$;
revoke execute on function public.fn_set_razorpay_secret(uuid, text) from public, anon, authenticated;
revoke execute on function public.fn_get_razorpay_secret(uuid) from public, anon, authenticated;
