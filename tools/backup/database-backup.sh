#!/usr/bin/env bash
# Encrypted backup of the live database: accounts, orders, entitlements, and
# the Studio's papers and history (docs/database-backup.md).
#
#   database-backup.sh backup  OUT_DIR          # dump, check, encrypt, thin out
#   database-backup.sh verify  BACKUP.dump.gpg  # decrypt and read all of it
#   database-backup.sh restore BACKUP.dump.gpg  # into an EMPTY project only
#
# Database: the usual PostgreSQL settings (PGSERVICE with ~/.pg_service.conf
# and ~/.pgpass, or PGHOST...). This script never takes or prints a password.
# EUEE_BACKUP_KEY   file with the public key to encrypt to. The private key is
#                   not needed for backups and should not be on the same machine.
# EUEE_BACKUP_KEEP  how many backups to keep in OUT_DIR (default 30).
# PG_BIN            folder of pg_dump, at least as new as the server.
set -euo pipefail
umask 077

die() { echo "error: $*" >&2; exit 1; }
pg() { local tool="$1"; shift; "${PG_BIN:+$PG_BIN/}$tool" "$@"; }

WORK=""
trap '[ -z "$WORK" ] || rm -rf "$WORK"' EXIT
# In memory where there is such a folder: for a moment the dump is unencrypted.
workdir() { WORK="$(mktemp -d -p "${XDG_RUNTIME_DIR:-${TMPDIR:-/tmp}}")"; }

# Rows per table, read from the dump itself.
row_counts() {
  pg pg_restore --data-only -f - "$1" |
    awk '/^COPY /{t=$2; n=0; on=1; next} on && $0=="\\."{print t, n; on=0; next} on{n++}'
}

check_dump() {
  row_counts "$1" > "$WORK/rows" || die "the dump cannot be read to its end"
  local t
  for t in auth.users public.profiles public.student_accounts \
    public.purchase_orders public.user_entitlements public.published_papers; do
    grep -q "^$t " "$WORK/rows" || die "$t is missing from the dump"
  done
  grep -q '^auth.users 0$' "$WORK/rows" && die "the dump has no accounts"
  awk '{n+=$2} END {print NR " tables, " n " rows"}' "$WORK/rows"
}

decrypt() {
  [ -f "$1" ] || die "no such backup: $1"
  workdir
  gpg --batch --quiet --decrypt -o "$WORK/dump" "$1" || die "cannot decrypt $1"
}

cmd_backup() {
  [ $# -eq 1 ] || die "usage: backup OUT_DIR"
  [ -f "${EUEE_BACKUP_KEY:-}" ] || die "set EUEE_BACKUP_KEY to the public key file"
  local keep="${EUEE_BACKUP_KEEP:-30}" name
  [[ "$keep" =~ ^[1-9][0-9]*$ ]] || die "EUEE_BACKUP_KEEP must be a number above 0"
  mkdir -p "$1"
  workdir
  pg pg_dump --format=custom --no-owner --lock-wait-timeout=60s \
    -n public -n auth -n storage -n supabase_migrations -f "$WORK/dump" ||
    die "pg_dump failed; nothing was written"
  check_dump "$WORK/dump"
  name="euee-db-$(date -u +%Y%m%dT%H%M%SZ).dump.gpg"
  gpg --batch --quiet --no-options --recipient-file "$EUEE_BACKUP_KEY" --encrypt \
    -o "$1/.$name.part" "$WORK/dump"
  mv -n "$1/.$name.part" "$1/$name"
  # Only after a good new one, and only files this script named.
  find "$1" -maxdepth 1 -type f -name 'euee-db-????????T??????Z.dump.gpg' |
    LC_ALL=C sort -r | tail -n "+$((keep + 1))" | while IFS= read -r old; do rm -- "$old"; done
  echo "backup: $1/$name"
}

cmd_verify() {
  [ $# -eq 1 ] || die "usage: verify BACKUP.dump.gpg"
  decrypt "$1"
  check_dump "$WORK/dump"
  cat "$WORK/rows"
}

# The new project has this repository's migrations applied and no accounts.
cmd_restore() {
  [ $# -eq 1 ] || die "usage: restore BACKUP.dump.gpg"
  local sql=(pg psql -X -q -v ON_ERROR_STOP=1) users
  users="$("${sql[@]}" -Atc 'select count(*) from auth.users')" || die "cannot read the target database"
  [ "$users" = 0 ] || die "the target already has $users accounts; restore only into an empty project"
  decrypt "$1"
  check_dump "$WORK/dump"
  {
    # No triggers or foreign-key checks while the rows go in; the dump is consistent.
    echo "set session_replication_role = replica;"
    # Rows the migrations themselves put in.
    "${sql[@]}" -Atc "select 'truncate ' || string_agg(format('%I.%I', schemaname, tablename), ', ') || ';' from pg_tables where schemaname = 'public'"
    pg pg_restore --data-only -n auth -t users -t identities -f - "$WORK/dump"
    pg pg_restore --data-only -n public -f - "$WORK/dump"
  } > "$WORK/restore.sql"
  "${sql[@]}" --single-transaction -f "$WORK/restore.sql" > /dev/null ||
    die "restore failed; the target was left as it was"
  echo "restored; students sign in again on their phones"
}

case "${1:-}" in
  backup) shift; cmd_backup "$@" ;;
  verify) shift; cmd_verify "$@" ;;
  restore) shift; cmd_restore "$@" ;;
  *) sed -n '2,16p' "$0"; exit 2 ;;
esac
