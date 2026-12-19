-- Local test database only: the parts of Supabase the migrations use, on a plain Postgres (no Docker here).
create role anon nologin; create role authenticated nologin; create role service_role nologin bypassrls;
create role supabase_auth_admin nologin; create role supabase_admin nologin;
create schema auth; create schema extensions; create schema vault; create schema storage; create schema pgmq; create schema cron;
grant usage on schema public, auth, extensions to anon, authenticated, service_role;
alter default privileges in schema public grant all on tables to anon, authenticated, service_role;
alter default privileges in schema public grant all on functions to anon, authenticated, service_role;
create table auth.users (id uuid primary key default gen_random_uuid(), email text, phone text, banned_until timestamptz,
  raw_user_meta_data jsonb, created_at timestamptz default now(), last_sign_in_at timestamptz);
create function auth.jwt() returns jsonb language sql stable as
  $$ select coalesce(nullif(current_setting('request.jwt.claims', true), ''), '{}')::jsonb $$;
create function auth.uid() returns uuid language sql stable as $$ select (auth.jwt() ->> 'sub')::uuid $$;
create function auth.role() returns text language sql stable as $$ select auth.jwt() ->> 'role' $$;
create table storage.buckets (id text primary key, name text, public boolean, file_size_limit bigint, allowed_mime_types text[]);
create table vault.secrets (id uuid primary key default gen_random_uuid(), name text unique, description text, secret text);
create view vault.decrypted_secrets as select *, secret as decrypted_secret from vault.secrets;
create function vault.create_secret(s text, n text default null, d text default '') returns uuid language sql as
  $$ insert into vault.secrets (secret, name, description) values (s, n, d) returning id $$;
create function vault.update_secret(i uuid, s text default null, n text default null, d text default null) returns void language sql as
  $$ update vault.secrets set secret = coalesce(s, secret) where id = i $$;
create table cron.job (jobid serial primary key, jobname text unique, schedule text, command text);
create function cron.schedule(n text, s text, c text) returns bigint language sql as
  $$ insert into cron.job (jobname, schedule, command) values (n, s, c) on conflict (jobname) do update set schedule = s, command = c returning jobid::bigint $$;
create function cron.unschedule(n text) returns boolean language sql as $$ delete from cron.job where jobname = n returning true $$;
create type pgmq.message_record as (msg_id bigint, read_ct integer, enqueued_at timestamptz, vt timestamptz, message jsonb);
create function pgmq.create(q text) returns void language plpgsql as $$ begin
  execute format('create table pgmq.%I (msg_id bigserial primary key, read_ct int not null default 0, enqueued_at timestamptz not null default now(), vt timestamptz not null default now(), message jsonb)', 'q_' || q);
  execute format('create table pgmq.%I (like pgmq.%I)', 'a_' || q, 'q_' || q); end $$;
create function pgmq.send(q text, m jsonb) returns setof bigint language plpgsql as $$ begin
  return query execute format('insert into pgmq.%I (message) values ($1) returning msg_id', 'q_' || q) using m; end $$;
create function pgmq.read(q text, vt integer, qty integer) returns setof pgmq.message_record language plpgsql as $$ begin
  return query execute format('update pgmq.%1$I t set read_ct = read_ct + 1, vt = clock_timestamp() + make_interval(secs => $1)
    where msg_id in (select msg_id from pgmq.%1$I where vt <= clock_timestamp() order by msg_id limit $2 for update skip locked)
    returning t.msg_id, t.read_ct, t.enqueued_at, t.vt, t.message', 'q_' || q) using vt, qty; end $$;
create function pgmq.set_vt(q text, i bigint, vt integer) returns void language plpgsql as $$ begin
  execute format('update pgmq.%I set vt = clock_timestamp() + make_interval(secs => $2) where msg_id = $1', 'q_' || q) using i, vt; end $$;
create function pgmq.delete(q text, i bigint) returns boolean language plpgsql as $$ begin
  execute format('delete from pgmq.%I where msg_id = $1', 'q_' || q) using i; return true; end $$;
create function pgmq.archive(q text, i bigint) returns boolean language plpgsql as $$ begin
  execute format('with d as (delete from pgmq.%I where msg_id = $1 returning *) insert into pgmq.%I select * from d', 'q_' || q, 'a_' || q) using i; return true; end $$;
create publication supabase_realtime;
