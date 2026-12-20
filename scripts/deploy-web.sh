#!/usr/bin/env bash
# Builds one website and puts it LIVE. First time on a computer: npx vercel@latest login
# bash scripts/deploy-web.sh <owner|tenant|ops> [build]     "build" = only build, do not put live
set -euo pipefail
case "${1:-}" in
  owner) project=flatapp-admin ;; tenant) project=flatapp-resident ;; ops) project=flatapp-ops ;;
  *) echo "usage: bash scripts/deploy-web.sh <owner|tenant|ops> [build]" >&2; exit 1 ;;
esac
out="${WEB_OUT:-$HOME/roomsone-web}/$1"; mkdir -p "$out"
cd "$(dirname "$0")/../app" && node scripts/build-web.mjs "$1" "$out"
[ "${2:-}" = build ] && exit 0
cd "$out"
npx -y vercel@latest link --yes --project "$project"
rm -f .env.local # "link" saves a token here; it must not go to the website
exec npx -y vercel@latest deploy --prod --yes
