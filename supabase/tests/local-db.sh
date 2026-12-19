#!/usr/bin/env bash
# Local Postgres 17 for the server tests (no Docker). Starts it on :54399 and rebuilds the template from all migrations.
# Binaries: npm i @embedded-postgres/windows-x64@17.12.0-beta.19 in $FM_PG (default /d/dev/fm-pg).
set -euo pipefail
FM_PG=${FM_PG:-/d/dev/fm-pg}; here=$(cd "$(dirname "$0")" && pwd)
bin="$FM_PG/node_modules/@embedded-postgres/windows-x64/native/bin"; data="$FM_PG/data"
[ -f "$data/PG_VERSION" ] || "$bin/initdb.exe" -D "$data" -U postgres -A trust -E UTF8 --locale=C > "$FM_PG/initdb.log"
"$bin/pg_ctl.exe" -D "$data" status > /dev/null 2>&1 ||
  "$bin/pg_ctl.exe" -D "$data" -w -l "$FM_PG/pg.log" -o "-p 54399 -c listen_addresses=127.0.0.1 -c fsync=off -c max_connections=200" start > /dev/null
npx -y deno@2.9.9 run -A "$here/local-template.ts"
