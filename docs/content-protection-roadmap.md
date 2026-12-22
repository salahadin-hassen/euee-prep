# Content protection roadmap

The order in which to protect EUEE Prep's content, what each step changes, and what it costs. "Done in code" means committed locally and tested, but **not pushed, deployed or applied**. Prices were checked against public pricing as of December 2026 and should be re-checked before buying anything.

## P0: before the studio is deployed

| # | Step | Who | Status |
|---|---|---|---|
| P0-1 | Turn off public sign-up; invite reviewers instead | Founder (Supabase dashboard) | Open |
| P0-2 | Run the account audit queries ([deployment-plan.md](deployment-plan.md)); remove accounts you don't recognise | Founder | Open |
| P0-3 | Apply the notification sender guard (`20261222000001`) | Founder approves; procedure in deployment-plan.md | Written, tested |
| P0-4 | Apply the content audit log (`20261222000002`) | Founder approves | Written, tested |
| P0-5 | Preview deployments read-only | Code | **Done in code**, tested |
| P0-6 | Vercel Authentication on previews; disconnect the broken second project | Founder (Vercel) | Open. **More urgent now:** during the 22 December history push the second project (`euee-prep`) ignored the Ignored Build Step setting and built a production deployment from `master` (`0e7597f`) and a preview from `release-prep`; the live studio `euee-prep-ajd8` did not deploy ([git-history-cleanup.md](git-history-cleanup.md)) |
| P0-7 | ~~Make the GitHub repository private~~. **Founder decision, 22 December 2026: keep it public** (portfolio). The exam scan was removed from history instead (P0-9) | Founder | **Decided: stays public** |
| P0-8 | Source material: encrypted local and off-site backup | Script and procedure **done and tested** ([source-material-backup.md](source-material-backup.md)); founder runs it (passphrase) | Open (founder) |
| P0-9 | Keep source material out of git | Code | **Done**: scan untracked (old ID `3bb138e`, now `0c423c7`), `.gitignore` + `tests/repo-hygiene.test.ts`; **history rewritten and force-pushed on 22 December 2026** (`master` now `0e7597f`, `release-prep` now `f360069`); GitHub's cached copies pending a Support purge ([git-history-cleanup.md](git-history-cleanup.md)) |

### P0-4: content audit log
- **Current:** publishing, catalog deletes, role changes and revocations leave no trace.
- **Proposed:** an append-only `content_audit_log` filled by database triggers, readable by admins only.
- **Migration:** additive (one table, functions, triggers). Apply it in the SQL editor.
- **Compatibility:** none affected. The triggers never block a change: a failed log write only raises a warning (written that way; tested only for the paths that succeed).
- **Rollback:**
  ```sql
  drop trigger audit_published_papers on published_papers;
  drop trigger audit_profile_roles on profiles;
  drop trigger audit_review_assignment_status on review_assignments;
  ```
  The table can stay.
- **Cost:** a few hundred rows a year, so effectively free.

### P0-7: private repository (not taken)
- **Decision (22 December 2026):** the founder keeps the repository public as a portfolio project. The scan was removed from history instead ([git-history-cleanup.md](git-history-cleanup.md)). The analysis below is kept for the record.
- **At the time:** public. Anyone can see the code, the migrations, one exam scan, the extraction pipeline, CI logs and test APKs.
- **Proposed:** private.
- **What changes:**
  - Vercel keeps deploying (it's connected through the GitHub app).
  - GitHub Actions on a private repository on the Free plan get 2,000 minutes a month. An APK build takes about 10 minutes, so about 150 builds, enough.
  - The public unauthenticated GitHub API stops working for this repo, so deployment checks then need `gh` with a token.
- **Rollback:** make it public again.
- **Cost:** $0 within the free minutes. Beyond them, $0.008 per Linux minute.
- **History:** done: the scan was purged from history with a rewrite and a guarded force-push, which is what keeping the repository public requires.

### P0-8: source material
- **Current:** one copy, on an unencrypted laptop disk, no version history.
- **Proposed:**
  - Encrypted archives made by `tools/backup/source-backup.sh` (GnuPG AES-256, since restic is not installed): one copy on an external drive, one off-site (Google Drive or Backblaze B2). Procedure and schedule in [source-material-backup.md](source-material-backup.md).
  - Then move the folders into a LUKS or VeraCrypt container.
  - Optionally, a private git repository for the paper folders.
- **Migration:** copy first, verify the copy, then move. Never delete the originals until two backups have been restored successfully.
- **Rollback:** the original folders stay until the backups are proven.
- **Cost:** about 150 MB:
  - Backblaze B2: the first 10 GB are free, so $0.
  - Google Drive: within the free 15 GB.
  - An external drive, if one isn't already available: about $30–60 one-off.

## P1: before a public Play launch

| # | Step | Status |
|---|---|---|
| P1-1 | Per-paper download endpoint: catalog without links, rate limits per IP and install, download log, 60-second signed URLs | **Built behind `CATALOG_DOWNLOAD_MODE`, tested, off**; migration `20261222000003` unapplied ([content-delivery-security.md](content-delivery-security.md) §2) |
| P1-2 | App sends its anonymous install id to the download endpoint; distinct message on 429 | **Built and tested** (ships with the next app build) |
| P1-3 | Ed25519-signed packs (`content-pack.sig` ZIP entry); app verifies and logs, then enforces | Design (§4) |
| P1-4 | Admin MFA (TOTP), enforced in the database for admin actions | Design ([content-protection-architecture.md](content-protection-architecture.md)) |
| P1-5 | Reviewer picker shows email as well as display name | Design |
| P1-6 | Provenance: source register, question revision history, explanation authorship, signed and timestamped publish manifest ([content-provenance.md](content-provenance.md)). No fake or altered content. | Design; step 1 and the snapshot are founder actions |
| P1-7 | Copyright notice (`NOTICE.txt` ZIP entry, About screen) and terms of use | Design |
| P1-8 | Database backups: Supabase Pro, or a scheduled encrypted `pg_dump` | Founder |
| P1-9 | Enforce the CSP after a clean preview | Engineering |

### P1-1 and P1-2: controlled downloads
- **Current:** the catalog returns 52 signed URLs (valid 1 hour) to anyone, with no limits or logs.
- **Proposed:**
  - The catalog returns metadata, and `download_url` points at `/api/papers/<id>/<version>/download`.
  - That endpoint checks Postgres-backed limits, logs the download, and redirects (302) to a 60-second signed URL.
- **Migration:**
  1. Deploy the endpoint first, while the catalog still returns signed URLs.
  2. Ship an app update that sends the install id and refreshes stale links.
  3. Switch the catalog's `download_url` to the endpoint.
  4. Watch the logs for 429s on school networks, and tune the limits.
- **Compatibility:**
  - Installed apps follow the redirect (`dart:io` follows up to 5 by default). Not yet tested against a live redirect, so test with one paper on a real phone before switching.
  - Offline use isn't touched.
- **Rollback:** set the catalog's `download_url` back to signed URLs; one line in the API.
- **Cost:**
  - Supabase: a small `download_events` table, free.
  - Vercel: one extra function call per download, negligible.
  - **Note:** Vercel's Hobby plan is for non-commercial use. Once the app earns money, the studio needs Pro ($20 per member per month).
- **Privacy:** update the privacy policy and the Play Data safety form for hashed IPs and the install id before switching.

### P1-3: signed packs
- **Current:** checksum only.
- **Proposed:**
  - The studio signs at publish time, with a key in the production-only environment.
  - The app embeds the public key. It logs bad signatures at first and refuses them later.
- **Migration:**
  1. Add a nullable `signature` column to `published_papers`, and sign the 52 existing packs into it. Their ZIPs stay untouched, and no new versions are created: unchanged content is never republished (content-versioning.md). New publishes also write `content-pack.sig` into the ZIP.
  2. Ship verification in log-only mode.
  3. Enforce it after most installs have updated.
- **Compatibility:** the signature is a separate ZIP entry, which old apps ignore. **Never a new JSON field** (see content-delivery-security.md §7).
- **Rollback:** stop enforcing in the app (a remote flag, or the next release).
- **Cost:** none.

### P1-4: admin MFA
- **Current:** password only.
- **Proposed:**
  1. Add an enrolment page.
  2. Once every admin has a TOTP factor, change `is_admin_or_owner()` to also require `aal2`.
- **Migration:** two releases, enrolment then enforcement. Enforcing before enrolment would lock every admin out.
- **Rollback:** restore the old `is_admin_or_owner()` body; one SQL statement.
- **Cost:** free; Supabase includes TOTP MFA.

## P2: after launch

| # | Step | Notes |
|---|---|---|
| P2-1 | Play Integrity verdicts with downloads; passing installs get higher limits, never a hard block | Standard requests are free up to a daily quota; sideloaded and non-Google phones must keep working |
| P2-2 | Split progress from content in the phone's storage; exclude content from Android backup | A database migration; progress keeps backing up |
| P2-3 | Keystore-backed encryption of local content | Only after P2-2. Measure speed on a cheap phone. Content must be re-downloadable after a restore. Never require the network to open a paper. |
| P2-4 | Similarity checker comparing a suspected copy with our explanations and corrections | Studio-only script, no content changes. (Per-install watermarking rejected: see content-provenance.md) |
| P2-5 | Two-person publishing approval | Once there are two or more admins |
| P2-6 | Anomaly alerts on the download log (one IP or install fetching most of the catalog) | A daily SQL query emailed to the founder |

## Founder actions, in order

1. ~~Make the GitHub repository private (P0-7).~~ Decided: the repository stays public; the scan was removed from history on 22 December 2026. Remaining: send the GitHub Support request to purge cached copies ([git-history-cleanup.md](git-history-cleanup.md)).
2. Back up `~/projects/euee-papers-*` and `~/projects/euee-papers-tools`, encrypted, to two places, and test a restore (P0-8).
3. Turn off Supabase sign-up and run the account audit (P0-1, P0-2).
4. Turn on Vercel Authentication for previews; disconnect the second Vercel project (P0-6).
5. Approve applying `20261222000001` and `20261222000002` (P0-3, P0-4).
6. Check the Supabase plan for backups (P1-8).
7. Fill the source register for the 52 papers, and take the first timestamped manifest snapshot (P1-6).
