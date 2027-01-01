#!/usr/bin/env bash
# Self-test for database-backup.sh: a throwaway PostgreSQL with production-
# shaped data is backed up, and restored into a second, freshly migrated
# database; every table must come back row for row. Uses a throwaway key and
# touches no real database.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
SQL="$HERE/../../content-studio/supabase"
BIN="${PG_BIN:-$(ls -d /usr/lib/postgresql/*/bin 2>/dev/null | sort -V | tail -1)}"
[ -x "$BIN/initdb" ] || { echo "initdb not found; set PG_BIN" >&2; exit 2; }
T="$(mktemp -d)"
trap '"$BIN/pg_ctl" -D "$T/data" stop -m immediate >/dev/null 2>&1 || true
      gpgconf --homedir "$T/gnupg" --kill gpg-agent >/dev/null 2>&1 || true; rm -rf "$T"' EXIT
pass() { echo "ok  $*"; }
fail() { echo "FAIL $*"; exit 1; }
tool() { bash "$HERE/database-backup.sh" "$@"; }

export PG_BIN="$BIN" PGHOST="$T" PGPORT="${PGTEST_PORT:-55436}" PGUSER=postgres PGOPTIONS='-c request.jwt.claim.aal=aal2'
"$BIN/initdb" -D "$T/data" -U postgres -A trust >/dev/null
"$BIN/pg_ctl" -D "$T/data" -o "-p $PGPORT -k $T -c listen_addresses='' -c fsync=off" -l "$T/log" start >/dev/null
q() { psql -X -q -v ON_ERROR_STOP=1 "$@"; }
for d in live fresh; do
  q -d postgres -c "create database $d"
  { cat "$SQL/tests/supabase-shim.sql"; for f in "$SQL"/migrations/*.sql; do cat "$f"; echo; done; } > "$T/schema.sql"
  q -d $d -f "$T/schema.sql" > /dev/null 2> "$T/err" || { cat "$T/err"; fail "migrations on $d"; }
done
q -d live -f "$SQL/tests/upgrade/seed-production-shape.sql" > /dev/null 2>&1
# A student who paid, through the server's own functions.
q -d live > /dev/null <<'SQL'
update public.products set price_minor = 15000, currency = 'ETB';
update public.payment_methods set enabled = true, account_name = 'Test', account_number = '0900000000' where id = 'telebirr';
insert into auth.users (id, email, encrypted_password, raw_app_meta_data) values
  ('00000000-0000-0000-0000-00000000ba01', 'student@test', 'hash', '{"account_type":"student"}');
set request.jwt.claim.role = 'service_role';
set role service_role;
select public.submit_payment('00000000-0000-0000-0000-00000000ba01',
  (select order_id from public.create_purchase_order('00000000-0000-0000-0000-00000000ba01', 'all_papers_lifetime', 'backup-test')),
  'telebirr', 'BACKUP0001', 15000, now(), null);
SQL

export GNUPGHOME="$T/gnupg"; mkdir -m 700 "$GNUPGHOME"
gpg --batch --quiet --passphrase '' --quick-gen-key test@example.invalid default default never 2>/dev/null
gpg --export > "$T/public.key"
export EUEE_BACKUP_KEY="$T/public.key" EUEE_BACKUP_KEEP=2

# As on the machine that makes the backups: no private key there.
mkdir -m 700 "$T/empty-home"
export PGDATABASE=live
GNUPGHOME="$T/empty-home" tool backup "$T/out" > "$T/log1" || fail "backup"
B="$(ls "$T"/out/*.dump.gpg)"
pass "backed up with only the public key: $(head -1 "$T/log1")"
email="$(q -Atc 'select email from auth.users where email is not null limit 1')"
[ -n "$email" ] || fail "the seed has no accounts"
! grep -qa -e "$email" -e PGDMP "$B" && pass "the backup is encrypted" || fail "plaintext in the backup"
GNUPGHOME="$T/empty-home" tool verify "$B" > /dev/null 2>&1 && fail "opened without the private key" || pass "the backup machine cannot open it"
tool verify "$B" > "$T/rows" || fail "verify"
grep -q '^public.purchase_orders [1-9]' "$T/rows" && pass "verify reads every table" || fail "verify"

snapshot() {
  q -d "$1" -At <<'SQL'
select format('select %L, count(*), md5(coalesce(string_agg(r::text, ''|'' order by r::text), '''')) from %I.%I r;',
  schemaname || '.' || tablename, schemaname, tablename)
from pg_tables where schemaname = 'public' or (schemaname = 'auth' and tablename = 'users') order by 1 \gexec
SQL
}
snapshot fresh > "$T/untouched"
head -c 3000 "$B" > "$T/cut.dump.gpg"
PGDATABASE=fresh tool restore "$T/cut.dump.gpg" > /dev/null 2>&1 && fail "restored a cut-off backup" || true
diff -q "$T/untouched" <(snapshot fresh) >/dev/null && pass "a damaged backup changes nothing" || fail "a damaged backup changed the target"

PGDATABASE=fresh tool restore "$B" > /dev/null || fail "restore"
diff <(snapshot live) <(snapshot fresh) && pass "restore brings back all $(snapshot live | wc -l) tables row for row" || fail "restored rows differ"
seqs="select sequencename, last_value from pg_sequences where schemaname='public' order by 1"
[ "$(q -d live -Atc "$seqs")" = "$(q -d fresh -Atc "$seqs")" ] && pass "numbering goes on where it was" || fail "sequences"
PGDATABASE=fresh tool restore "$B" > /dev/null 2>&1 && fail "restored over accounts" || pass "restore refuses a database with accounts"

sleep 1; tool backup "$T/out" > /dev/null; sleep 1; touch "$T/out/mine.txt"; tool backup "$T/out" > /dev/null
[ "$(ls "$T"/out/*.dump.gpg | wc -l)" = 2 ] && [ ! -e "$B" ] && [ -e "$T/out/mine.txt" ] &&
  pass "keeps the newest 2, touches nothing else" || fail "thinning out"

n="$(ls "$T/out" | wc -l)"
q -d fresh -c 'truncate auth.users cascade' > /dev/null 2>&1
PGDATABASE=fresh tool backup "$T/out" > /dev/null 2>&1 && fail "accepted an empty database" || true
PGPORT=1 tool backup "$T/out" > /dev/null 2>&1 && fail "accepted a dead connection" || true
[ "$(ls "$T/out" | wc -l)" = "$n" ] && pass "an empty or unreachable database replaces no backup" || fail "bad backup kept"
echo "all database backup checks passed"
