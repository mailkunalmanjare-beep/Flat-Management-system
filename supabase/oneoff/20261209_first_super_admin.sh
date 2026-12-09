#!/usr/bin/env bash
# ADR-041: makes an existing Supabase Auth login the platform's Super Admin (production).
# 1. Supabase Dashboard → Authentication → Users → Add user → Create new user: your email + a strong password,
#    "Auto Confirm User" ticked. (The password never leaves your browser.)
# 2. bash supabase/oneoff/20261209_first_super_admin.sh you@example.com
# The email must not already be an owner's login (one account per email). Sign in at https://flatapp-ops.vercel.app;
# the site asks you to set up an authenticator app first.
set -euo pipefail
email="${1:-}"
[[ "$email" =~ ^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$ ]] || { echo "Usage: $0 you@example.com"; exit 1; }
cd "$(dirname "$0")/../.."
set -a; . ./.env; set +a
q(){ python -c 'import json,sys;print(json.dumps({"query":sys.argv[1]}))' "$1" | curl -s -X POST "https://api.supabase.com/v1/projects/zeineqmyzvssfpqoeort/database/query" -H "Authorization: Bearer $SUPABASE_ACCESS_TOKEN" -H "Content-Type: application/json" --data @-; echo; }
q "insert into public.users (id, org_id, role, name, email, auth_method)
   select a.id, null, 'SUPER_ADMIN', 'Platform operator', lower(a.email), 'EMAIL' from auth.users a
    where lower(a.email) = lower('$email') and a.email_confirmed_at is not null
      and not exists (select 1 from public.users u where u.id = a.id)"
q "select u.role, u.email, (select count(*) from auth.users a where lower(a.email) = lower('$email')) as auth_logins
     from public.users u where lower(u.email) = lower('$email') and u.deleted_at is null"
echo "Expect one row with role SUPER_ADMIN. [] = no confirmed login with that email yet (step 1), or it is already an owner's login."
