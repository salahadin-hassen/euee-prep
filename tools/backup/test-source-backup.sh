#!/usr/bin/env bash
# Self-test for source-backup.sh on synthetic files: backup, verify, restore,
# refusal to overwrite, and detection of a damaged archive and a wrong
# passphrase. Uses a throwaway GnuPG home and passphrase; touches no real data.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
T="$(mktemp -d)"
trap 'gpgconf --homedir "$T/gnupg" --kill gpg-agent >/dev/null 2>&1 || true; rm -rf "$T"' EXIT
export GNUPGHOME="$T/gnupg"; mkdir -m 700 "$GNUPGHOME"
pass() { echo "ok  $*"; }
fail() { echo "FAIL $*"; exit 1; }

mkdir -p "$T/src/euee-papers-2099/biology/figs" "$T/src/euee-papers-tools" "$T/src/rescued"
head -c 200000 /dev/urandom > "$T/src/euee-papers-2099/biology/scan.pdf"
echo '{"questions":[]}' > "$T/src/euee-papers-2099/biology/biology-2099.json"
echo '<html></html>' > "$T/src/euee-papers-2099/biology/review.html"
head -c 5000 /dev/urandom > "$T/src/euee-papers-2099/biology/figs/fig 1.png"
echo 'print(1)' > "$T/src/euee-papers-tools/build.py"
head -c 1000 /dev/urandom > "$T/src/rescued/biology-2015.pdf"
before="$(cd "$T/src" && find . -type f -exec sha256sum {} + | sort)"

export EUEE_SOURCES="$T/src/euee-papers-2099 $T/src/euee-papers-tools $T/src/rescued"
echo "correct horse battery staple" > "$T/pass"
export EUEE_BACKUP_PASSPHRASE_FILE="$T/pass"

"$HERE/source-backup.sh" backup "$T/out" > "$T/log"
A="$(ls "$T"/out/*.tar.zst.gpg)"
grep -q "TOTAL 6 files" "$T"/out/*.SUMMARY.txt && pass "manifest counts 6 files" || fail "manifest count"
grep -q "scan" "$T"/out/*.MANIFEST.tsv && pass "manifest classifies scans" || fail "kinds"
! grep -qa "print(1)" "$A" && pass "archive is encrypted (no plaintext inside)" || fail "plaintext in archive"

"$HERE/source-backup.sh" verify "$A" | grep -q "verified 6 files" && pass "verify checks all 6 files" || fail "verify"
"$HERE/source-backup.sh" restore "$A" "$T/restored" > /dev/null
cmp -s "$T/src/euee-papers-2099/biology/figs/fig 1.png" "$T/restored/data/euee-papers-2099/biology/figs/fig 1.png" \
  && pass "restore reproduces files byte for byte" || fail "restore content"
"$HERE/source-backup.sh" restore "$A" "$T/restored" > /dev/null 2>&1 && fail "restore overwrote a folder" || pass "restore refuses an existing folder"

after="$(cd "$T/src" && find . -type f -exec sha256sum {} + | sort)"
[ "$before" = "$after" ] && pass "sources untouched" || fail "sources changed"

cp "$A" "$T/damaged.gpg"; cp "$A.sha256" "$T/damaged.gpg.sha256"; sed -i "s/  .*/  damaged.gpg/" "$T/damaged.gpg.sha256"
printf 'X' | dd of="$T/damaged.gpg" bs=1 seek=5000 conv=notrunc 2>/dev/null
"$HERE/source-backup.sh" verify "$T/damaged.gpg" > /dev/null 2>&1 && fail "damage not detected" || pass "a damaged archive is detected"

echo "wrong" > "$T/wrongpass"
EUEE_BACKUP_PASSPHRASE_FILE="$T/wrongpass" "$HERE/source-backup.sh" verify "$A" > /dev/null 2>&1 \
  && fail "wrong passphrase accepted" || pass "a wrong passphrase is refused"
echo "all backup checks passed"
