#!/usr/bin/env bash
# Supabase CLI on the LIVE project, with the secrets it needs from .env (never printed).
# bash scripts/supabase.sh functions deploy --remote --no-verify-jwt --yes
set -euo pipefail
cd "$(dirname "$0")/.."
[ -f .env ] || { echo ".env is missing: see HANDOFF.md" >&2; exit 1; }
set -a; . ./.env; set +a; unset DB_PASSWORD
export NO_COLOR=1 SUPABASE_SMS_HOOK_URI=https://zjycdbtlbmyapgwlhzul.supabase.co/functions/v1/hooks/send-sms
# a new computer does not know the project yet
[ -f supabase/.temp/project-ref ] || npx -y supabase link --project-ref zjycdbtlbmyapgwlhzul --yes
exec npx -y supabase "$@"
