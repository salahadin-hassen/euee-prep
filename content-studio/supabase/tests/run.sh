#!/usr/bin/env bash
# Database access tests: builds a throwaway local PostgreSQL, applies every
# migration in ../migrations on top of supabase-shim.sql, then runs
# access.sql, content_source.sql, payment_checker.sql, admin_site.sql, privileges.sql, studio_fixes.sql, phone_sign_in.sql, security_fixes.sql and one_time_sign_in.sql. Touches no real Supabase project and leaves nothing behind.
#
#   bash content-studio/supabase/tests/run.sh
#
# Needs PostgreSQL 15+ server binaries (initdb, pg_ctl) and psql.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
MIGRATIONS="${MIGRATIONS:-$HERE/../migrations}"
PG_BIN="${PG_BIN:-$(ls -d /usr/lib/postgresql/*/bin 2>/dev/null | sort -V | tail -1)}"
[ -x "$PG_BIN/initdb" ] || { echo "initdb not found; set PG_BIN" >&2; exit 2; }

WORK="$(mktemp -d)"
PORT="${PGTEST_PORT:-55433}"
cleanup() {
  "$PG_BIN/pg_ctl" -D "$WORK/data" stop -m immediate >/dev/null 2>&1 || true
  rm -rf "$WORK"
}
trap cleanup EXIT

"$PG_BIN/initdb" -D "$WORK/data" -U postgres -A trust >/dev/null
"$PG_BIN/pg_ctl" -D "$WORK/data" -o "-p $PORT -k $WORK -c listen_addresses=''" -l "$WORK/log" start >/dev/null

export PGOPTIONS='-c request.jwt.claim.aal=aal2'
PSQL=(psql -h "$WORK" -p "$PORT" -U postgres -v ON_ERROR_STOP=1 -q -X)
"${PSQL[@]}" -c "create database studio" >/dev/null
"${PSQL[@]}" -d studio -f "$HERE/supabase-shim.sql" >/dev/null

count=0
for f in "$MIGRATIONS"/*.sql; do
  "${PSQL[@]}" -d studio -f "$f" >/dev/null 2>"$WORK/err" || { echo "migration failed: $(basename "$f")"; cat "$WORK/err"; exit 1; }
  count=$((count + 1))
done
echo "applied $count migrations"

for t in access.sql content_source.sql payment_checker.sql admin_site.sql privileges.sql studio_fixes.sql phone_sign_in.sql security_fixes.sql one_time_sign_in.sql; do
  "${PSQL[@]}" -d studio -f "$HERE/$t" 2>&1 | sed -n 's/^psql:[^:]*:[0-9]*: NOTICE:  //p; /passed/p; /ERROR/p'
done

# Races need two real sessions, so they run as a script, not a SQL file.
TMPDIR_CONC="$WORK" bash "$HERE/concurrency.sh" psql -h "$WORK" -p "$PORT" -U postgres -v ON_ERROR_STOP=1 -q -X
