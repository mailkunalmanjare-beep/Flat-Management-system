#!/usr/bin/env bash
# Deletes ALL production data except the Super Admin login and the plans (owner's decision 2026-12-09).
# Run from anywhere: bash supabase/oneoff/20261209_wipe_keep_operator.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
set -a; . ./.env; set +a
q(){ python -c 'import json,sys;print(json.dumps({"query":sys.argv[1]}))' "$1" | curl -s -X POST "https://api.supabase.com/v1/projects/zeineqmyzvssfpqoeort/database/query" -H "Authorization: Bearer $SUPABASE_ACCESS_TOKEN" -H "Content-Type: application/json" --data @-; echo; }

# 1. files in Storage (bucket "files"), listed from the database, deleted through the Storage API
names=$(q "select coalesce(json_agg(name), '[]') as n from storage.objects where bucket_id = 'files'" | python -c "import sys,json;print(json.dumps(json.load(sys.stdin)[0]['n']))")
echo "files to delete: $(python -c "import sys,json;print(len(json.loads(sys.argv[1])))" "$names")"
if [ "$names" != "[]" ]; then
  python -c 'import json,sys;print(json.dumps({"prefixes":json.loads(sys.argv[1])}))' "$names" \
    | curl -s -o /dev/null -w "storage delete: HTTP %{http_code}\n" -X DELETE "$SUPABASE_URL/storage/v1/object/files" \
        -H "apikey: $SUPABASE_SECRET_KEY" -H "Authorization: Bearer $SUPABASE_SECRET_KEY" -H "Content-Type: application/json" --data @-
fi

# 2. the database
q "$(cat supabase/oneoff/20261209_wipe_keep_operator.sql)"

# 3. what is left
q "select (select count(*) from public.organizations) orgs, (select string_agg(role, ',') from public.users) users, (select count(*) from auth.users) logins, (select count(*) from public.flats) flats, (select count(*) from public.plans) plans, (select count(*) from storage.objects where bucket_id = 'files') files"
echo "Expect: orgs 0, users SUPER_ADMIN, logins 1, flats 0, plans 4, files 0"
