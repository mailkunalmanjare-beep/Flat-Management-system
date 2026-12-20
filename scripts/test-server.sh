#!/usr/bin/env bash
# Server type check and tests. First time, after a restart and after a new migration: bash scripts/test-server.sh db
set -euo pipefail
cd "$(dirname "$0")/../supabase/functions"
export NO_COLOR=1
if [ "${1:-}" = db ]; then bash ../tests/local-db.sh; fi
npx -y deno@2.9.9 check api/index.ts hooks/index.ts worker/index.ts _tests/*.ts
exec bash ../tests/server.sh
