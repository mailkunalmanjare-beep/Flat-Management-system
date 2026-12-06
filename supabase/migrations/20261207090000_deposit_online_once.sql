-- P2-RBL deposit "Pay now" (deposit paid online through the owner's Razorpay, ADR-030).
-- payments_gateway_uq is (gateway_payment_id, invoice_id); a deposit payment has invoice_id null and Postgres treats
-- nulls as distinct, so a repeated webhook could record one deposit payment twice. This index stops that.
create unique index payments_gateway_deposit_uq on public.payments (gateway_payment_id)
  where gateway_payment_id is not null and invoice_id is null;

-- Deposit payments notify the resident too (the dashboard reloads on BILL / PAYMENT notifications, Realtime).
create or replace function public.fn_notify_payment() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.type in ('INVOICE','DEPOSIT') and new.flat_id is not null then
    perform public.notify_flat(new.flat_id, 'PAYMENT',
      case new.type when 'DEPOSIT' then 'Deposit received' else 'Payment received' end,
      '₹' || new.amount || coalesce(' · receipt ' || new.receipt_no, ''),
      jsonb_build_object('payment_id', new.id, 'invoice_id', new.invoice_id, 'deposit_id', new.deposit_id), new.occupant_id);
  end if;
  return new;
end $$;
