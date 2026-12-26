#!/usr/bin/env bash
# The admin site on this computer with made-up data (docs/admin-site.md).
# Touches no real Supabase project and leaves nothing behind.
#
#   npm run practice         then open http://localhost:3100
#   Sign in: owner@example.test / practice, code 123456
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"; ADMIN="$HERE/../.."; DB="$ADMIN/../content-studio/supabase"
PG_BIN="${PG_BIN:-$(ls -d /usr/lib/postgresql/*/bin | sort -V | tail -1)}"
WORK="$(mktemp -d)"; PIDS=()
cleanup() { for p in "${PIDS[@]}"; do kill "$p" 2>/dev/null || true; done; "$PG_BIN/pg_ctl" -D "$WORK/data" stop -m immediate >/dev/null 2>&1 || true; rm -rf "$WORK"; }
trap cleanup EXIT INT TERM
"$PG_BIN/initdb" -D "$WORK/data" -U postgres -A trust >/dev/null
"$PG_BIN/pg_ctl" -D "$WORK/data" -o "-p 55455 -k $WORK -c listen_addresses=''" -l "$WORK/log" start >/dev/null
PSQL=(psql -h "$WORK" -p 55455 -U postgres -v ON_ERROR_STOP=1 -q -X)
"${PSQL[@]}" -c "create database studio" >/dev/null
export PGOPTIONS='-c request.jwt.claim.aal=aal2 -c client_min_messages=warning'
cat "$DB/tests/supabase-shim.sql" "$DB"/migrations/*.sql "$HERE/seed.sql" | "${PSQL[@]}" -d studio >/dev/null
unset PGOPTIONS
LOCAL_PSQL="${PSQL[*]} -d studio" node --experimental-strip-types --no-warnings "$HERE/supabase.ts" & PIDS+=($!)
cd "$ADMIN"
export SUPABASE_URL=http://127.0.0.1:54399 SUPABASE_PUBLISHABLE_KEY=local APP_SERVER_URL=http://127.0.0.1:54399 ADMIN_ALLOW_LOCAL_WRITES=true
npx next start -H 127.0.0.1 -p 3100 & PIDS+=($!)
wait
