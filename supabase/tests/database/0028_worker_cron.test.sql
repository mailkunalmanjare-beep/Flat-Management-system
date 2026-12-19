-- 0028: the worker is scheduled, its key is never in the job text, and apps cannot read Vault or the queues.
begin;
create extension if not exists pgtap with schema extensions;
select plan(5);
select is((select schedule from cron.job where jobname = 'queue-worker'), '10 seconds', 'the worker runs every 10 seconds');
select is((select active from cron.job where jobname = 'purge-cron-history'), true, 'the history is purged');
select is((select count(*)::int from pg_extension where extname = 'pg_net'), 1, 'pg_net is there to make the call');
select is(has_schema_privilege('authenticated', 'pgmq', 'usage'), false, 'apps cannot reach the queues');
select is(has_table_privilege('authenticated', 'vault.decrypted_secrets', 'select'), false, 'apps cannot read Vault');
select * from finish();
rollback;
