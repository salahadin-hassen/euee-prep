#!/usr/bin/env bash
# Backup, verify and restore EUEE Prep's source material
# (docs/source-material-backup.md). Reads the source folders; never moves,
# changes or deletes them.
#
#   source-backup.sh manifest  OUT_DIR              # checksums only, no archive
#   source-backup.sh backup    OUT_DIR              # manifest + encrypted archive
#   source-backup.sh verify    ARCHIVE.gpg          # decrypt to a temp dir, check every checksum
#   source-backup.sh restore   ARCHIVE.gpg NEW_DIR  # NEW_DIR must not exist
#
# Sources: EUEE_SOURCES (space-separated), default
#   ~/projects/euee-papers-* ~/euee-content-backup/rescued-from-repo
# Passphrase: gpg asks for it. For automated tests only, set
#   EUEE_BACKUP_PASSPHRASE_FILE to a file holding it.
set -euo pipefail
umask 077

die() { echo "error: $*" >&2; exit 1; }

sources() {
  if [ -n "${EUEE_SOURCES:-}" ]; then
    # shellcheck disable=SC2086
    printf '%s\n' $EUEE_SOURCES
  else
    for d in "$HOME"/projects/euee-papers-* "$HOME/euee-content-backup/rescued-from-repo"; do
      [ -d "$d" ] && printf '%s\n' "$d"
    done
  fi
}

gpg_pass_args() {
  if [ -n "${EUEE_BACKUP_PASSPHRASE_FILE:-}" ]; then
    printf '%s\n' --batch --pinentry-mode loopback --passphrase-file "$EUEE_BACKUP_PASSPHRASE_FILE"
  fi
}

# Kind of file, for the summary. Order matters.
kind_of() {
  case "${1,,}" in
    *.pdf|*.djvu|*.tif|*.tiff|*.heic) echo "scan" ;;
    */review.html) echo "review" ;;
    *.json|*.jsonl) echo "question-data" ;;
    *.png|*.jpg|*.jpeg|*.webp|*.svg|*.gif) echo "image" ;;
    *.py|*.sh|*.ts|*.js) echo "script" ;;
    *.md|*.txt) echo "notes" ;;
    *) echo "other" ;;
  esac
}

# Writes MANIFEST (TSV: source, path, kind, bytes, sha256, mtime) and SUMMARY.
write_manifest() {
  local out="$1" manifest="$1/MANIFEST.tsv" summary="$1/SUMMARY.txt"
  mkdir -p "$out"
  printf 'source\tpath\tkind\tbytes\tsha256\tmodified\n' > "$manifest"
  local src
  while IFS= read -r src; do
    [ -d "$src" ] || die "source folder missing: $src"
    local base; base="$(basename "$src")"
    (cd "$src" && find . -type f -not -path '*/__pycache__/*' -print0 | LC_ALL=C sort -z) |
      while IFS= read -r -d '' rel; do
        rel="${rel#./}"
        local f="$src/$rel"
        printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$base" "$rel" "$(kind_of "$rel")" \
          "$(stat -c %s "$f")" "$(sha256sum "$f" | cut -d' ' -f1)" \
          "$(date -u -r "$f" +%Y-%m-%dT%H:%M:%SZ)" >> "$manifest"
      done
  done < <(sources)

  {
    echo "EUEE Prep source material manifest"
    echo "created: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "host: $(hostname)"
    echo
    awk -F'\t' 'NR>1 { n[$1]++; b[$1]+=$4; k[$1" "$3]++ }
      END { for (s in n) printf "%-28s %5d files %10.1f MB\n", s, n[s], b[s]/1048576;
            print ""; for (x in k) printf "  %-40s %5d\n", x, k[x] }' "$manifest" | sort
    echo
    awk -F'\t' 'NR>1 { n++; b+=$4 } END { printf "TOTAL %d files, %.1f MB\n", n, b/1048576 }' "$manifest"
    echo "manifest sha256: $(sha256sum "$manifest" | cut -d' ' -f1)"
  } > "$summary"
  cat "$summary"
}

cmd_manifest() {
  [ $# -eq 1 ] || die "usage: manifest OUT_DIR"
  write_manifest "$1"
}

cmd_backup() {
  [ $# -eq 1 ] || die "usage: backup OUT_DIR"
  local out="$1" stamp; stamp="$(date -u +%Y%m%dT%H%M%SZ)"
  local stage; stage="$(mktemp -d)"
  trap 'rm -rf "$stage"' RETURN
  write_manifest "$stage/meta" > /dev/null

  # Archive layout: meta/MANIFEST.tsv, meta/SUMMARY.txt, data/<source-name>/...
  mkdir -p "$stage/data"
  local src
  while IFS= read -r src; do ln -s "$src" "$stage/data/$(basename "$src")"; done < <(sources)

  mkdir -p "$out"
  local archive="$out/euee-source-$stamp.tar.zst.gpg"
  # shellcheck disable=SC2046
  tar -C "$stage" --dereference --exclude='__pycache__' --sort=name -cf - meta data |
    zstd -q -19 -T2 |
    gpg $(gpg_pass_args) --symmetric --cipher-algo AES256 --s2k-digest-algo SHA512 \
        --s2k-count 65011712 -o "$archive"
  sha256sum "$archive" | sed "s#  .*#  $(basename "$archive")#" > "$archive.sha256"
  cp "$stage/meta/SUMMARY.txt" "$out/euee-source-$stamp.SUMMARY.txt"
  cp "$stage/meta/MANIFEST.tsv" "$out/euee-source-$stamp.MANIFEST.tsv"
  echo "archive: $archive ($(du -h "$archive" | cut -f1))"
  echo "next: $0 verify $archive"
}

# Decrypts into DIR and checks every file against the archived manifest.
extract_and_check() {
  local archive="$1" dir="$2"
  [ -f "$archive" ] || die "no such archive: $archive"
  if [ -f "$archive.sha256" ]; then
    (cd "$(dirname "$archive")" && sha256sum -c --quiet "$(basename "$archive").sha256") ||
      die "archive checksum does not match: the file is damaged"
  fi
  mkdir -p "$dir"
  # shellcheck disable=SC2046
  gpg $(gpg_pass_args) --quiet --decrypt "$archive" | zstd -q -d | tar -C "$dir" -xf -
  local bad=0 total=0
  while IFS=$'\t' read -r src rel _kind bytes sum _mod; do
    total=$((total + 1))
    local f="$dir/data/$src/$rel"
    if [ ! -f "$f" ] || [ "$(sha256sum "$f" | cut -d' ' -f1)" != "$sum" ] || [ "$(stat -c %s "$f")" != "$bytes" ]; then
      echo "MISMATCH $src/$rel" >&2
      bad=$((bad + 1))
    fi
  done < <(tail -n +2 "$dir/meta/MANIFEST.tsv")
  [ "$bad" -eq 0 ] || die "$bad of $total files failed verification"
  echo "verified $total files"
}

cmd_verify() {
  [ $# -eq 1 ] || die "usage: verify ARCHIVE.gpg"
  local tmp; tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' RETURN
  extract_and_check "$1" "$tmp"
}

cmd_restore() {
  [ $# -eq 2 ] || die "usage: restore ARCHIVE.gpg NEW_DIR"
  [ ! -e "$2" ] || die "$2 already exists; restore only into a new folder (originals are never overwritten)"
  extract_and_check "$1" "$2"
  echo "restored into $2/data/"
}

case "${1:-}" in
  manifest) shift; cmd_manifest "$@" ;;
  backup) shift; cmd_backup "$@" ;;
  verify) shift; cmd_verify "$@" ;;
  restore) shift; cmd_restore "$@" ;;
  *) sed -n '2,16p' "$0"; exit 2 ;;
esac
