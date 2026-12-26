#!/usr/bin/env bash
# Upgrade rehearsal: production's schema, production-shaped data, then every
# pending migration in order, on a throwaway local PostgreSQL. Proves the
# upgrade path that a from-scratch test cannot: existing rows, existing
# accounts, data written by the old functions.
#
#   bash content-studio/supabase/tests/upgrade/upgrade-rehearsal.sh [VERSION]
#
# VERSION (default: the one in production-version, next to this file) is the
# last migration production has. Change that file when a migration is applied:
#   select max(version) from supabase_migrations.schema_migrations;
# Touches no real Supabase project and leaves nothing behind.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
TESTS="$HERE/.."
MIGRATIONS="$TESTS/../migrations"
BASE="${1:-$(tr -d "[:space:]" < "$HERE/production-version")}"
PG_BIN="${PG_BIN:-$(ls -d /usr/lib/postgresql/*/bin 2>/dev/null | sort -V | tail -1)}"
[ -x "$PG_BIN/initdb" ] || { echo "initdb not found; set PG_BIN" >&2; exit 2; }
REPO="$(git -C "$HERE" rev-parse --show-toplevel)"
REL="$(realpath --relative-to="$REPO" "$MIGRATIONS")"

WORK="$(mktemp -d)"
PORT="${PGTEST_PORT:-55434}"
cleanup() { "$PG_BIN/pg_ctl" -D "$WORK/data" stop -m immediate >/dev/null 2>&1 || true; rm -rf "$WORK"; }
trap cleanup EXIT

"$PG_BIN/initdb" -D "$WORK/data" -U postgres -A trust >/dev/null
"$PG_BIN/pg_ctl" -D "$WORK/data" -o "-p $PORT -k $WORK -c listen_addresses=''" -l "$WORK/log" start >/dev/null
export PGOPTIONS='-c request.jwt.claim.aal=aal2'
PSQL=(psql -h "$WORK" -p "$PORT" -U postgres -v ON_ERROR_STOP=1 -q -X)
"${PSQL[@]}" -c "create database studio" >/dev/null
"${PSQL[@]}" -d studio -f "$TESTS/supabase-shim.sql" >/dev/null

# 1. Production's schema: every migration up to BASE.
mapfile -t base < <(ls "$MIGRATIONS" | awk -F_ -v b="$BASE" '$1 <= b' | sort)
printf '%s\n' "${base[@]}" | grep -q "^${BASE}_" || { echo "no migration $BASE"; exit 2; }
for f in "${base[@]}"; do
  "${PSQL[@]}" -d studio -f "$MIGRATIONS/$f" >/dev/null 2>"$WORK/err" || { echo "base migration failed: $f"; cat "$WORK/err"; exit 1; }
  # A migration edited after it was deployed would make every test here describe a schema production doesn't have.
  if git -C "$REPO" cat-file -e "origin/master:$REL/$f" 2>/dev/null && ! git -C "$REPO" show "origin/master:$REL/$f" | cmp -s - "$MIGRATIONS/$f"; then
    echo "FAILED $f differs from the version on master: deployed migrations must never be edited"; exit 1
  fi
done
echo "base: ${#base[@]} migrations, up to $BASE"

# 2. Production-shaped data, written by production's own functions.
"${PSQL[@]}" -d studio -f "$HERE/seed-production-shape.sql" 2>&1 | grep -E 'seeded|ERROR'

# 3. Snapshot every existing table over its existing columns.
snapshot() {
  "${PSQL[@]}" -d studio -At -c "
    select string_agg(format('%s %s %s', t, n, h), E'\n' order by t) from (
      select c.table_name t,
        (xpath('/row/n/text()', query_to_xml(format('select count(*) n from public.%I', c.table_name), false, true, '')))[1]::text n,
        (xpath('/row/h/text()', query_to_xml(format('select md5(coalesce(string_agg(r::text, ''|'' order by r::text), '''')) h from (select %s from public.%I) r',
            string_agg(quote_ident(c.column_name), ', ' order by c.column_name), c.table_name), false, true, '')))[1]::text h
      from information_schema.columns c
      where c.table_schema = 'public' and (c.table_name, c.column_name) in (select table_name, column_name from base_columns)
      group by c.table_name) s"
}
"${PSQL[@]}" -d studio -c "create table public.base_columns as select table_name::text, column_name::text from information_schema.columns where table_schema = 'public' and table_name in (select tablename from pg_tables where schemaname = 'public')" >/dev/null
"${PSQL[@]}" -d studio -c "revoke all on public.base_columns from anon, authenticated, service_role" >/dev/null
before="$(snapshot)"

# 4. Every pending migration, in order, one at a time, timed.
pending=0
for path in "$MIGRATIONS"/*.sql; do
  f="$(basename "$path")"
  printf '%s\n' "${base[@]}" | grep -qx "$f" && continue
  start=$(date +%s%N)
  "${PSQL[@]}" -d studio -f "$path" >/dev/null 2>"$WORK/err" || { echo "FAILED applying $f"; cat "$WORK/err"; exit 1; }
  echo "applied $f ($(( ($(date +%s%N) - start) / 1000000 )) ms)"
  pending=$((pending + 1))
done
echo "pending: $pending migrations applied on top"

# 5. What happened to the data that was already there.
after="$(snapshot)"
changed="$(diff <(echo "$before") <(echo "$after") | grep '^>' | cut -c3- || true)"
if [ -z "$changed" ]; then
  echo "ok  existing rows unchanged in all $(echo "$before" | wc -l) tables (counts and contents of the original columns)"
else
  echo "existing data changed by the upgrade (table rows hash):"; echo "$changed" | sed 's/^/    /'
fi
"${PSQL[@]}" -d studio -c "drop table public.base_columns" >/dev/null

# 6. Behaviour after the upgrade.
"${PSQL[@]}" -d studio -f "$HERE/post-upgrade.sql" 2>&1 | sed -n 's/^psql:[^:]*:[0-9]*: NOTICE:  //p; /passed/p; /ERROR/p'
for t in access.sql content_source.sql payment_checker.sql admin_site.sql privileges.sql studio_fixes.sql; do
  "${PSQL[@]}" -d studio -f "$TESTS/$t" 2>&1 | sed -n '/passed/p; /ERROR/p'
done
TMPDIR_CONC="$WORK" bash "$TESTS/concurrency.sh" "${PSQL[@]}" | sed -n '/passed/p; /FAILED/p'
