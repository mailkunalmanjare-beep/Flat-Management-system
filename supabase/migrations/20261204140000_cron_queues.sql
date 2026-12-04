-- 0006 Supabase Queues (pgmq) + Cron (ADR-013, architecture.md §9). Cron times are UTC (IST − 5:30).

create extension if not exists pg_cron;
create extension if not exists pgmq;

-- Spring consumes these (queue module): read vt 60 s, batch 20, delete on success, after 5 reads → *_dlq.
select pgmq.create('jobs');
select pgmq.create('jobs_dlq');
select pgmq.create('notify');
select pgmq.create('notify_dlq');

-- P1-BILL-03: invoice generation 00:30 IST.
select cron.schedule('invoice-generation', '0 19 * * *',
  $$select pgmq.send('jobs', '{"type":"GENERATE_INVOICES"}'::jsonb)$$);

-- P1-BILL-07/08: overdue + late fee 00:45 IST (pure SQL, no queue).
select cron.schedule('overdue-late-fees', '15 19 * * *',
  $$select public.fn_apply_overdue_and_late_fees()$$);

-- P1-NOT-03: due reminders 09:00 IST.
select cron.schedule('due-reminders', '30 3 * * *',
  $$select pgmq.send('jobs', '{"type":"SEND_REMINDERS"}'::jsonb)$$);

-- P1-PAY-05: Razorpay reconciliation 03:00 IST.
select cron.schedule('razorpay-reconcile', '30 21 * * *',
  $$select pgmq.send('jobs', '{"type":"RECONCILE_RAZORPAY"}'::jsonb)$$);

-- PRD §9: trial / paid plan ended → back to Free (00:05 IST).
select cron.schedule('plan-expiry', '35 18 * * *',
  $$update public.organizations set plan_code = 'FREE', plan_valid_till = null
     where plan_code <> 'FREE' and plan_valid_till < (now() at time zone 'Asia/Kolkata')::date$$);

-- Purge message logs older than 1 year (Sunday 02:00 IST).
select cron.schedule('purge-message-logs', '30 20 * * 0',
  $$delete from public.message_logs where created_at < now() - interval '1 year'$$);
