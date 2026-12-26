# Source material backup and restore

EUEE Prep's most valuable asset is the source material: the original exam
scans, the extracted question banks, answer keys and explanations, the
diagrams, and the extraction scripts. On 2026-12-22 **all of it existed in one
place only**: the founder's laptop. That laptop has an unencrypted disk and no
backup tool. One more scan (biology 2015) existed only in this Git repository
until it was copied out.

This document covers how to back that material up, check the backup and
restore it. The script is [tools/backup/source-backup.sh](../tools/backup/source-backup.sh)
and its self-test is [tools/backup/test-source-backup.sh](../tools/backup/test-source-backup.sh).

## What is covered

| Material | Where it lives | Covered by |
|---|---|---|
| Original papers (scans) | `~/projects/euee-papers-2014` … `-2018` | `source-backup.sh` |
| Extracted question banks, answer keys, explanations | same folders (`*.json`, review pages) | `source-backup.sh` |
| Diagrams and supporting images | same folders | `source-backup.sh` |
| Extraction and build scripts | same folders, plus `~/projects/euee-papers-tools` | `source-backup.sh` |
| The scan rescued from the Git repo | `~/euee-content-backup/rescued-from-repo` | `source-backup.sh` |
| Working and unpublished content in the Content Studio (projects, drafts, edits, reviews) | Supabase project `kbzxfizxnqzwlnkscdhg`, Postgres | `pg_dump`, see below |
| Published packs (52 ZIPs) | Supabase Storage bucket `published-papers` | Rebuildable from the studio; optional copy, see below |
| App and studio code | GitHub | Git itself |

## Manifest of 2026-12-22

`source-backup.sh manifest` was run against the real folders. It only reads
them. The output is in `~/euee-content-backup/manifests/2026-12-22/`:
`MANIFEST.tsv` has one row per file (source, path, kind, bytes, SHA-256,
modified time), and `SUMMARY.txt` has the totals.

| Source | Files | Size | Scans | Question data | Review pages | Images | Scripts |
|---|---:|---:|---:|---:|---:|---:|---:|
| euee-papers-2014 | 60 | 25.5 MB | 2 | 11 | 11 | 19 | 17 |
| euee-papers-2015 | 70 | 22.3 MB | 2 | 11 | 11 | 29 | 17 |
| euee-papers-2016 | 85 | 64.6 MB | 14 | 13 | 12 | 32 | 14 |
| euee-papers-2017 | 76 | 23.2 MB | 12 | 12 | 12 | 25 | 15 |
| euee-papers-2018 | 35 | 9.2 MB | 7 | 7 | 7 | 7 | 7 |
| euee-papers-tools | 8 | 0.0 MB | | | | | 8 |
| rescued-from-repo | 1 | 12.5 MB | 1 | | | | |
| **Total** | **335** | **157.3 MB** | | | | | |

The SHA-256 of `MANIFEST.tsv` is
`827f868672618a9f3d8b113e02efeb621d55e1b9f620bcfabd54b57f8b67f614`. Every
later manifest can be compared with this one to see what changed:

```bash
diff <(cut -f1,2,5 ~/euee-content-backup/manifests/2026-12-22/MANIFEST.tsv) \
     <(cut -f1,2,5 ~/euee-content-backup/manifests/<new-date>/MANIFEST.tsv)
```

## How the backup works

`source-backup.sh backup OUT_DIR` does five things:

1. It writes a fresh manifest.
2. It builds one tar archive of the source folders and the manifest.
3. It compresses the archive with zstd.
4. It encrypts the archive with GnuPG using a passphrase, AES-256, and a
   strong key-derivation setting (SHA-512, 65 million iterations).
5. It writes the archive's SHA-256, plus a plain copy of the summary and the
   manifest, next to the archive.

The manifest copy holds file names and checksums only, not content.

The script never writes to, moves or deletes a source file. Restore refuses to
write into a folder that already exists, so it cannot overwrite the originals.

GnuPG asks for the passphrase. The passphrase is not stored anywhere by the
script. **Write it down on paper and keep it somewhere other than the laptop.**
An encrypted backup whose passphrase is lost cannot be recovered by anyone.

The self-test (`bash tools/backup/test-source-backup.sh`) uses synthetic files
and a throwaway key store. It checks all of the following:

- the manifest counts and file kinds;
- that the archive contains no plaintext;
- that verify checks every file;
- that restore reproduces every file byte for byte;
- that restore refuses an existing folder;
- that the sources are untouched;
- that a damaged archive is detected;
- that a wrong passphrase is refused.

All nine checks passed on 2026-12-22.

## Procedure (founder)

### 1. Make an encrypted local copy (external drive)

```bash
cd ~/projects/euee-prep
bash tools/backup/source-backup.sh backup ~/euee-content-backup/archives/$(date +%F)
# enter a new, long passphrase twice

bash tools/backup/source-backup.sh verify ~/euee-content-backup/archives/$(date +%F)/euee-source-*.tar.zst.gpg
# must end with "verified 335 files" (or the current count)
```

Then copy the dated archive folder to an external USB drive or SD card that is
**kept away from the laptop**. If it lives in the same bag, it is lost or
stolen together with the laptop. Run `verify` against the copy on the drive.

### 2. Make an independent encrypted off-site copy

Upload the same `.gpg` file (it is already encrypted) to one cloud provider
that is unrelated to Supabase, Vercel and GitHub:

| Option | Cost for about 160 MB | Notes |
|---|---|---|
| Google Drive (personal account) | Free (15 GB included) | Simplest: upload in the browser. Turn on 2-step verification on the account. |
| Backblaze B2 | Free under 10 GB, then $6 per TB per month | Good for scripted uploads later; can make files undeletable for a set period ("object lock") |
| Cloudflare R2 | Free under 10 GB | Same account as the domain; less independent |

Recommendation: start with **Google Drive**, because it costs nothing and
needs no new tools. Because the file is encrypted before upload, the provider
cannot read the questions.

### 3. Back up the Content Studio database (unpublished work)

The studio's Supabase database holds work that exists nowhere else: projects,
imported drafts, edits, reviewer comments and approval history. Supabase's free
plan does not give you a backup you can download, so make one yourself.

Run this in the studio folder with the database connection string from
Supabase → Project Settings → Database. Paste it into the terminal, not into a
chat:

```bash
pg_dump --no-owner --no-privileges --format=custom \
  --file ~/euee-content-backup/db/studio-$(date +%F).dump "$SUPABASE_DB_URL"
gpg --symmetric --cipher-algo AES256 ~/euee-content-backup/db/studio-$(date +%F).dump
shred -u ~/euee-content-backup/db/studio-$(date +%F).dump   # keep only the .gpg
```

The dump includes user email addresses from `auth.users`. Treat it as personal
data, and keep only the encrypted copy. Put the `.gpg` next to the source
archive on the drive and in the off-site copy.

### 4. Published packs (optional)

The 52 published ZIPs (5.7 MB) can be rebuilt from the studio database, so the
database dump covers them. A direct copy is still useful as evidence of exactly
what was published and when (see [content-provenance.md](content-provenance.md)).
Download them from the studio's export, or with the Supabase CLI, and add them
to the next archive.

## Schedule

| When | What |
|---|---|
| Today, once | Steps 1–3, then a full restore test (below) |
| After every new paper is extracted or published | Step 1 (local) and step 3 |
| Monthly | Step 2 (off-site) with the newest archive |
| Every 3 months | Restore test from the **off-site** copy on a different folder |

### Restore test

```bash
bash tools/backup/source-backup.sh restore /path/to/euee-source-<date>.tar.zst.gpg ~/restore-test-$(date +%F)
# compare against the live manifest
diff <(cut -f1,2,5 ~/restore-test-*/meta/MANIFEST.tsv | sort) <(cut -f1,2,5 ~/euee-content-backup/manifests/<latest>/MANIFEST.tsv | sort)
rm -rf ~/restore-test-$(date +%F)   # the test copy only, never the originals
```

## What this does not do

- It does not protect the laptop itself. Turning on full-disk encryption on
  the next reinstall is still recommended, because the originals stay
  unencrypted on the laptop.
- It does not version every edit. Each archive is a full snapshot; keep at
  least the last three.
- It does not back up GitHub. GitHub is already a separate copy of the code.
