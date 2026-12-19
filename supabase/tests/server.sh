#!/usr/bin/env bash
# Server tests against the local Postgres. First time, and after a new migration: bash supabase/tests/local-db.sh
cd "$(dirname "$0")/../functions" && exec npx -y deno@2.9.9 test -A --parallel "$@"
