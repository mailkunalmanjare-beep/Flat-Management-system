-- ADR-033 / P2-RES-02: residents sign in with full name (case-sensitive) + mobile + a 4-digit PIN from the owner.
-- Wrong tries per mobile number: every 5th locks it 15 minutes, the 20th until the owner resets the PIN
-- (locked_until = 'infinity'). Admins see the counts on the invite.
alter table public.resident_invites
  add column failed_logins int not null default 0,
  add column locked_until timestamptz;

-- The PIN's BCrypt hash lives apart from the invite: a 4-digit PIN is guessed from its hash in seconds, so no app
-- user may read it. RLS on and no policies = only Spring (which bypasses RLS) reads or writes it.
create table public.resident_invite_pins (
  invite_id uuid primary key references public.resident_invites(id),
  org_id uuid not null references public.organizations(id),
  pin_hash text not null,
  created_at timestamptz not null default now()
);
alter table public.resident_invite_pins enable row level security;
revoke all on public.resident_invite_pins from anon, authenticated;
