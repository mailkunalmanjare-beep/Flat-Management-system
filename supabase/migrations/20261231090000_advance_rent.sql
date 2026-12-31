-- 0037 (P1-PAY-11 advance rent, P1-RPT-06 "To do today"). Additive.
-- Advance rent: type ADVANCE = money the tenant gave, with one receipt. Each bill it pays is an INVOICE row with mode ADVANCE and
-- advance_id (no receipt, no new income). What is left at move-out is a REFUND row with advance_id.
alter table public.payments add column advance_id uuid references public.payments(id);
do $$ declare c text; begin   -- the unnamed check "deposits and refunds belong to a deposit"
  select conname into strict c from pg_constraint
   where conrelid = 'public.payments'::regclass and contype = 'c' and pg_get_constraintdef(oid) like '%deposit_id IS NOT NULL%';
  execute format('alter table public.payments drop constraint %I', c);
end $$;
alter table public.payments
  drop constraint payments_type_check, drop constraint payments_mode_check,
  add constraint payments_type_check check (type in ('INVOICE','DEPOSIT','REFUND','REVERSAL','ADVANCE')),
  add constraint payments_mode_check check (mode in ('CASH','UPI','CHEQUE','BANK','ONLINE','DEPOSIT','ADVANCE')),
  add constraint payments_deposit_link check (type not in ('DEPOSIT','REFUND') or deposit_id is not null or (type = 'REFUND' and advance_id is not null)),
  add constraint payments_advance_link check (mode <> 'ADVANCE' or advance_id is not null),
  add constraint payments_advance_whose check (type <> 'ADVANCE' or (occupant_id is not null and flat_id is not null and invoice_id is null));
create index payments_advance_use_idx on public.payments (advance_id) where advance_id is not null;
create index payments_advance_idx on public.payments (occupant_id) where type = 'ADVANCE';

-- What is still left of each advance. The caller's RLS applies: owners see their organization, tenants their own.
create view public.v_advance with (security_invoker = true) as
select a.id, a.org_id, a.flat_id, a.occupant_id, a.paid_at,
       (a.amount - coalesce((select sum(case when u.type = 'REVERSAL' then -u.amount else u.amount end)
                               from public.payments u where u.advance_id = a.id), 0))::numeric(12,2) as left_amount
  from public.payments a
 where a.type = 'ADVANCE' and not exists (select 1 from public.payments r where r.reverses_payment_id = a.id);

-- Money received as income, signed, each rupee once: an advance counts on the day it is given, not again when it pays a bill.
create view public.v_income with (security_invoker = true) as
select p.id, p.org_id, p.flat_id, p.occupant_id, p.type, p.mode, p.receipt_no, p.paid_at, p.created_at,
       case when p.type in ('REVERSAL','REFUND') then -p.amount else p.amount end as amount
  from public.payments p
 where p.mode <> 'ADVANCE'
   and (p.type in ('INVOICE','ADVANCE') or (p.type = 'REVERSAL' and p.deposit_id is null) or (p.type = 'REFUND' and p.advance_id is not null));

create or replace function public.fn_notify_payment() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.type in ('INVOICE','DEPOSIT','ADVANCE') and new.flat_id is not null then
    perform public.notify_flat(new.flat_id, 'PAYMENT',
      case when new.mode = 'ADVANCE' then 'Bill paid from your advance rent' when new.type = 'ADVANCE' then 'Advance rent received'
           when new.type = 'DEPOSIT' then 'Deposit received' else 'Payment received' end,
      '₹' || new.amount || coalesce(' · receipt ' || new.receipt_no, ''),
      jsonb_build_object('payment_id', new.id, 'invoice_id', new.invoice_id, 'deposit_id', new.deposit_id), new.occupant_id);
  end if;
  return new;
end $$;

-- Dashboard: income from v_income, and `todo` = what waits for the owner now (not for the chosen month).
create or replace function public.dashboard_summary(p_month text, p_property uuid default null)
returns jsonb language sql stable security invoker set search_path = '' as $$
with bounds as (
  select to_date(p_month || '-01', 'YYYY-MM-DD') as m_start,
         (to_date(p_month || '-01', 'YYYY-MM-DD') + interval '1 month')::date as m_end,
         (now() at time zone 'Asia/Kolkata')::date as today
), fl as (
  select f.* from public.flats f where f.deleted_at is null and (p_property is null or f.property_id = p_property)
), inv as (
  select i.* from public.invoices i join fl on fl.id = i.flat_id where i.status <> 'CANCELLED'
), pay as (
  select p.*, (p.paid_at at time zone 'Asia/Kolkata')::date as paid_day
    from public.v_income p join fl on fl.id = p.flat_id
), exp as (
  select e.* from public.expenses e
   where e.deleted_at is null and (p_property is null or e.property_id = p_property)
), months as (
  select to_char(m, 'YYYY-MM') as month, m::date as m_start, (m + interval '1 month')::date as m_end
    from bounds, generate_series(bounds.m_start - interval '5 months', bounds.m_start, interval '1 month') m
)
select jsonb_build_object(
  'properties', (select count(*) from public.properties p
                  where p.deleted_at is null and (p_property is null or p.id = p_property)),
  'flats', (select count(*) from fl),
  'occupied', (select count(*) from fl where status = 'OCCUPIED'),
  'vacant', (select count(*) from fl where status = 'VACANT'),
  'billed', (select coalesce(sum(total), 0) from inv, bounds where due_date >= m_start and due_date < m_end),
  'pending', (select coalesce(sum(total - amount_paid), 0) from inv, bounds where due_date >= m_start and due_date < m_end),
  'collected', (select coalesce(sum(amount), 0)
                  from pay, bounds where paid_day >= m_start and paid_day < m_end),
  'overdue', (select coalesce(sum(total - amount_paid), 0) from inv where status = 'OVERDUE'),
  'overdueFlats', (select count(distinct flat_id) from inv where status = 'OVERDUE'),
  'expenses', (select coalesce(sum(amount), 0) from exp, bounds where expense_date >= m_start and expense_date < m_end),
  'openComplaints', (select jsonb_object_agg(priority, n) from (
                       select c.priority, count(*) n from public.complaints c
                        where c.deleted_at is null and c.status in ('OPEN','IN_PROGRESS','REOPENED')
                          and (p_property is null or c.property_id = p_property)
                        group by c.priority) x),
  'leasesEnding30', (select count(*) from public.leases l join fl on fl.id = l.flat_id, bounds
                      where l.status = 'ACTIVE' and l.deleted_at is null
                        and l.end_date between today and today + 30),
  'byMonth', (select jsonb_agg(jsonb_build_object(
                'month', month,
                'billed', (select coalesce(sum(total), 0) from inv where due_date >= months.m_start and due_date < months.m_end),
                'collected', (select coalesce(sum(amount), 0)
                                from pay where paid_day >= months.m_start and paid_day < months.m_end),
                'expenses', (select coalesce(sum(amount), 0) from exp where expense_date >= months.m_start and expense_date < months.m_end))
              order by month) from months),
  'todo', jsonb_build_object(
    'late', (select coalesce(jsonb_agg(distinct flat_id), '[]') from inv where status = 'OVERDUE'),
    'approve', (select count(*) from public.payment_proofs p join fl on fl.id = p.flat_id where p.status = 'PENDING'),
    -- the same count as "To read" on Light bills; 0 for an owner who does not use light bills
    'meters', (select case when exists (select 1 from public.meter_readings m join fl on fl.id = m.flat_id where m.deleted_at is null) then (
                 select count(*) from fl, bounds
                  where exists (select 1 from public.leases l where l.flat_id = fl.id and l.status = 'ACTIVE' and l.deleted_at is null)
                    and not exists (select 1 from public.meter_readings m
                                     where m.flat_id = fl.id and m.deleted_at is null and m.read_on >= date_trunc('month', today)::date)) else 0 end))
)
from bounds;
$$;
