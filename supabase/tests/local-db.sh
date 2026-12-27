#!/usr/bin/env bash
# Local Postgres 17 for the server tests (no Docker). Starts it on :54399 and rebuilds the template from all migrations.
# Windows only. The first run downloads Postgres into $FM_PG (default: /d/dev/fm-pg if it exists, else ~/roomsone-pg).
set -euo pipefail
[ -d /d/dev/fm-pg ] && default=/d/dev/fm-pg || default=$HOME/roomsone-pg
FM_PG=${FM_PG:-$default}; here=$(cd "$(dirname "$0")" && pwd)
bin="$FM_PG/node_modules/@embedded-postgres/windows-x64/native/bin"; data="$FM_PG/data"
[ -d "$bin" ] || { mkdir -p "$FM_PG"; npm i --prefix "$FM_PG" --no-audit --no-fund @embedded-postgres/windows-x64@17.12.0-beta.19; }
[ -f "$data/PG_VERSION" ] || "$bin/initdb.exe" -D "$data" -U postgres -A trust -E UTF8 --locale=C > "$FM_PG/initdb.log"
"$bin/pg_ctl.exe" -D "$data" status > /dev/null 2>&1 ||
  "$bin/pg_ctl.exe" -D "$data" -w -l "$FM_PG/pg.log" -o "-p 54399 -c listen_addresses=127.0.0.1 -c fsync=off -c max_connections=200" start > /dev/null 2>&1 < /dev/null # nothing inherited, else a pipe on this script never closes
npx -y deno@2.9.9 run -A "$here/local-template.ts"
