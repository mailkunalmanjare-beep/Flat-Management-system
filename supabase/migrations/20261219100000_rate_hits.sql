-- 0027: short-term limits shared by all Edge Function instances (sign-in codes per phone, screenshot reads per resident).
-- The old server counted these in memory; functions have no lasting memory. Server only: no policies, no grants.
create table public.rate_hits (key text not null, at timestamptz not null default now());
create index rate_hits_idx on public.rate_hits (key, at);
alter table public.rate_hits enable row level security;
revoke all on public.rate_hits from public, anon, authenticated;
