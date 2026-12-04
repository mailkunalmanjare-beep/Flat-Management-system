-- 0005 views & functions (database.md §4): balances, defaulters, dashboard, overdue + late fee, audit trigger.
-- Views use security_invoker so the Data API applies the caller's RLS (ADR-012).

-- Due per flat = Σ(total − amount_paid) over non-cancelled invoices -----------------------------
create view public.v_flat_balance with (security_invoker = true) as
select f.id as flat_id, f.org_id, f.property_id,
       coalesce(sum(i.total - i.amount_paid) filter (where i.status <> 'CANCELLED'), 0)::numeric(12,2) as due,
       coalesce(sum(i.total - i.amount_paid) filter (where i.status = 'OVERDUE'), 0)::numeric(12,2) as overdue,
       min(i.due_date) filter (where i.status in ('UNPAID','PARTIAL','OVERDUE')) as next_due_date
  from public.flats f
  left join public.invoices i on i.flat_id = f.id
 where f.deleted_at is null
 group by f.id, f.org_id, f.property_id;

-- Flats with OVERDUE invoices ------------------------------------------------------------------
create view public.v_defaulters with (security_invoker = true) as
select f.org_id, f.property_id, f.id as flat_id, f.number as flat_number,
       (select o.name from public.occupants o
         where o.flat_id = f.id and o.status = 'ACTIVE' and o.kind <> 'FAMILY' and o.deleted_at is null
         order by o.created_at limit 1) as occupant_name,
       sum(i.total - i.amount_paid)::numeric(12,2) as amount,
       count(*)::int as invoices,
       ((now() at time zone 'Asia/Kolkata')::date - min(i.due_date))::int as days_overdue
  from public.invoices i
  join public.flats f on f.id = i.flat_id
 where i.status = 'OVERDUE'
 group by f.org_id, f.property_id, f.id, f.number;

-- Dashboard (P1-RPT-01/02): one call, numbers summed from the same rows the lists show -------------
-- p_month = 'YYYY-MM' (IST); p_property = null for all properties. Security invoker: RLS limits it to the caller's org.
-- ponytail: plain aggregate over indexed tables; switch to the Cron-refreshed mv_monthly_summary if it passes 2 s at 500 flats.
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
    from public.payments p join fl on fl.id = p.flat_id
   where p.type in ('INVOICE','REVERSAL')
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
  'collected', (select coalesce(sum(case when type = 'REVERSAL' then -amount else amount end), 0)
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
                'collected', (select coalesce(sum(case when type = 'REVERSAL' then -amount else amount end), 0)
                                from pay where paid_day >= months.m_start and paid_day < months.m_end),
                'expenses', (select coalesce(sum(amount), 0) from exp where expense_date >= months.m_start and expense_date < months.m_end))
              order by month) from months)
)
from bounds;
$$;
grant execute on function public.dashboard_summary(text, uuid) to authenticated;

-- Overdue + late fee (P1-BILL-07/08), Cron 00:45 IST ------------------------------------------------
-- An unpaid/partial invoice becomes OVERDUE the day after due_date + grace_days (IST).
-- Late fee: once per invoice (unique index invoice_items_one_late_fee), FIXED or % of the unpaid balance, half-up.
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
       and i.due_date + s.grace_days < today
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

-- Audit trigger (P1-SET-04): who changed money / lease data. Spring sets app.user_id per transaction. ----
create or replace function public.audit_trigger() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  row_new jsonb := case when tg_op = 'DELETE' then null else to_jsonb(new) end;
  row_old jsonb := case when tg_op = 'INSERT' then null else to_jsonb(old) end;
  r jsonb := coalesce(row_new, row_old);
begin
  insert into public.audit_logs (org_id, user_id, entity, entity_id, action, before, after)
  values ((r ->> 'org_id')::uuid,
          coalesce(nullif(current_setting('app.user_id', true), '')::uuid, (r ->> 'created_by')::uuid),
          tg_table_name, (r ->> 'id')::uuid, tg_op, row_old, row_new);
  return null;
end $$;

create trigger invoices_audit  after insert or update or delete on public.invoices  for each row execute function public.audit_trigger();
create trigger payments_audit  after insert or update or delete on public.payments  for each row execute function public.audit_trigger();
create trigger leases_audit    after insert or update or delete on public.leases    for each row execute function public.audit_trigger();
create trigger deposits_audit  after insert or update or delete on public.deposits  for each row execute function public.audit_trigger();
create trigger occupants_audit after insert or update or delete on public.occupants for each row execute function public.audit_trigger();
create trigger flat_charges_audit after insert or update or delete on public.flat_charges for each row execute function public.audit_trigger();
