-- Dashboard call / WhatsApp buttons (P1-RPT-02): v_defaulters also returns the occupant's phone.
-- create or replace may only append columns; everything above occupant_phone is unchanged.
create or replace view public.v_defaulters with (security_invoker = true) as
select f.org_id, f.property_id, f.id as flat_id, f.number as flat_number,
       (select o.name from public.occupants o
         where o.flat_id = f.id and o.status = 'ACTIVE' and o.kind <> 'FAMILY' and o.deleted_at is null
         order by o.created_at limit 1) as occupant_name,
       sum(i.total - i.amount_paid)::numeric(12,2) as amount,
       count(*)::int as invoices,
       ((now() at time zone 'Asia/Kolkata')::date - min(i.due_date))::int as days_overdue,
       (select o.phone from public.occupants o
         where o.flat_id = f.id and o.status = 'ACTIVE' and o.kind <> 'FAMILY' and o.deleted_at is null
         order by o.created_at limit 1) as occupant_phone
  from public.invoices i
  join public.flats f on f.id = i.flat_id
 where i.status = 'OVERDUE'
 group by f.org_id, f.property_id, f.id, f.number;
