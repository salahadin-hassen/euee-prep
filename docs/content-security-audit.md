# Content security audit

What EUEE Prep's content is, where it lives, who can reach it, and how it could be copied. Audited on 22 December 2026 against local `master` (unpushed), the live studio `euee-prep-ajd8.vercel.app`, and Supabase project `kbzxfizxnqzwlnkscdhg`.

**Method.** Production was only read: anonymous requests with the public key the studio already ships to every browser, the public catalog API, and GitHub's public API. Nothing in production was changed. The database was tested on a throwaway local PostgreSQL with every migration applied (`content-studio/supabase/tests/run.sh`). Source folders were inspected by metadata only: sizes, file counts, git status. No question content appears in this document.

Companion documents:
- [content-protection-architecture.md](content-protection-architecture.md): the target design
- [content-delivery-security.md](content-delivery-security.md): the download path, today and proposed
- [content-protection-roadmap.md](content-protection-roadmap.md): P0/P1/P2, with migration, rollback and cost for each change

## 1. The honest summary

- **The published bank can be copied today by anyone, anonymously, in seconds.** `GET /api/published-papers` returns all 52 papers with a signed download link for each. Downloading the 52 ZIPs (5.7 MB in total) yields all **4,098 questions, with answer keys and explanations**, as clean JSON. Nothing limits how often anyone does this, and nothing records who did it.
- **An original exam scan is in the public GitHub repository**, and has been since 9 September (two paths, same file).
- **The source material exists in one place**: about 150 MB of scans, transcriptions and build scripts in `~/projects/euee-papers-*`. That's on a laptop with no disk encryption, no git and no backup. Losing it is as likely, and as damaging, as leaking it.
- **The studio itself is in good shape.** Drafts, source PDFs and unpublished papers are not reachable by anonymous visitors or by accounts without an assignment (tested, 42 database checks). Its weak points are accounts: open sign-up, names that a sign-up can fake, admin accounts with only a password, and a notification function anyone signed in could abuse.
- **Content on a student's phone cannot be made uncopyable.** An offline app must hold readable questions on the device. Encryption, Play Integrity and rate limits raise the cost of copying. They don't make it impossible, and this audit doesn't claim they do.

## 2. Asset inventory

Legend: **Public** means reachable without any account. **API** means served by one of the studio's endpoints. **Binary** means bundled inside the APK. **PII** means personal data.

| # | Asset | Where it lives | Who can reach it | Public | API | Binary | PII | Impact if leaked |
|---|---|---|---|---|---|---|---|---|
| A1 | Original exam scans (5 years) | `~/projects/euee-papers-<year>/` on the founder's laptop: 149 PDFs and images, ~147 MB | Anyone with the laptop. The disk isn't encrypted. | No | No | No | No | Medium. The scans are national exam papers and carry other channels' watermarks (copyright belongs to others). Losing them means the provenance trail is lost. |
| A2 | One exam scan (Biology 2015, 9 pages) | **Public GitHub repo**: `entrance-papers/biology-2015.pdf` and `test/fixtures/formal_exam.pdf` (same file, since old commit `5e8bbe0`, now `e147514`). **Removed from the repository's history on 22 December 2026**; GitHub still serves cached copies under the old commit IDs until Support purges them ([git-history-cleanup.md](git-history-cleanup.md)) | **Anyone**, through the cached copies | **Yes** | No | No | No | Low to medium: one paper, but it shows the repo has been used for source material, and its history has now been rewritten and force-pushed; the cached copies remain. |
| A3 | Transcriptions, answer working, redrawn figures, `build.py` per subject | `~/projects/euee-papers-<year>/<subject>/`, laptop only | Laptop | No | No | No | No | **High.** This is the curated work: solved answers and explanations. It's also the only way to rebuild a pack. |
| A4 | Paper tools (`build.py`, `check.sh`, `draw.py`, `pack.ts`) | `~/projects/euee-papers-tools/`, laptop only | Laptop | No | No | No | No | Low if leaked; medium if lost. |
| A5 | Source PDFs uploaded to the studio | Supabase Storage, `source-pdfs` bucket (private) | Project members, through signed URLs from the studio | No | Studio pages only | No | No | Medium |
| A6 | Draft and extracted questions | Supabase tables `questions`, `extraction_*`, `manual_imports` | Admins; reviewers for assigned questions only (tested) | No | No | No | No | High before publishing |
| A7 | Diagrams | Storage `question-images` and `extraction-assets` (private); embedded as data URIs in published packs | Members and admins | No | No | No | No | Medium |
| A8 | **Published packs** (52 ZIPs, 4,098 questions with answers and explanations) | Storage `published-papers` (private bucket); catalog rows in `published_papers` | **Anyone, through `/api/published-papers`**, which hands out 1-hour signed URLs | **Effectively yes** | **Yes** | No | No | **High: this is the product.** |
| A9 | Catalog metadata (titles, years, sizes, versions) | `published_papers` table, served by the API | Anyone | Yes | Yes | No | No | Low (intended) |
| A10 | Content on a student's phone | App-private storage, `app_flutter/euee_prep.sqlite`, plaintext SQLite | That app; root, an emulator, or `adb backup` on Android 7–11 (backup is on by default) | No | No | **No: the APK holds no content** | Progress only, no identity | Same as A8 per paper |
| A11 | Temporary download ZIPs | App cache folder, deleted after import; leftovers swept after 6 hours | That app | No | No | No | No | Low |
| A12 | Studio accounts | Supabase `auth.users`, `profiles` | Admins; each user their own row | No | No | No | **Yes: email, display name** | Medium; also the way into A5–A8 |
| A13 | Audit trail | `audit_events` (workflow events); `content_audit_log` (catalog, role and assignment changes; migration written, **not applied**) | Admins | No | No | No | User ids | Low |
| A14 | Extraction pipeline code and prompts | **Public GitHub repo** (`tools/content_pipeline/`), plus the worker workflow | Anyone | Yes | No | No | No | Low to medium: shows how content is produced, but holds no content |
| A15 | CI artifacts and logs | GitHub Actions on the public repo: test APKs (7-day retention), logs (90 days) | Anyone signed in to GitHub | Yes | No | n/a | No | Low: the APK holds no content, and the worker prints only errors (checked) |
| A16 | Test fixtures | `content-studio/tests/fixtures/*.json`, `test/features/content/fixtures/*.json` (2–4 sample questions each) | Anyone | Yes | No | No | No | Negligible |
| A17 | Backups and exports | Supabase: restorable daily backups come with paid plans. The project was paused earlier this month, which suggests the free plan, so check Dashboard → Database → Backups. Studio "Export" downloads a pack ZIP to an admin's computer. | Admins | No | No | No | No | **The 52 published papers have no backup outside Supabase except the source folders (A3).** |
| A18 | Content sent to Google | Page images go to Gemini during AI extraction (`GEMINI_API_KEY`) | Google, under its API terms | No | No | No | No | Low; worth knowing |

## 3. Threat model

Likelihood and impact are judged for the Ethiopian EUEE market, where past papers already circulate on Telegram, and competing apps exist.

| # | Actor | What they can do today | Likelihood | Impact | Practical mitigation |
|---|---|---|---|---|---|
| T1 | Student using the app normally | Nothing beyond what the app shows | n/a | n/a | None needed |
| T2 | Student redistributing papers | **Casual:** screenshots, or sharing the APK (the content isn't in it). **Determined:** pull the SQLite file with root, an emulator, or `adb backup` on Android ≤11; or call the public API directly, which is far easier. | Medium | Medium: per-paper leaks to Telegram | Close the API first (P1). Then deterrents: watermarking (P2), local encryption (P2). Screenshots can't be stopped. |
| T3 | Competitor scraping the whole bank | One request plus 52 downloads: about 10 seconds, all 4,098 questions with answers and explanations | **High** | **High** | Per-download endpoint with rate limits and logging (P1); signed install tokens or Play Integrity (P2); provenance records to prove copying (P1) |
| T4 | Stranger who signs up to the studio | Nothing directly (tested). Can pose as a reviewer by display name and wait to be assigned; could spam notifications (S-11). | Medium | Medium | Turn off sign-up (P0, founder); notification guard (P0, written) |
| T5 | Compromised or malicious reviewer | Read, edit and verify the questions assigned to them; notify anyone (until S-11 is applied) | Low | Medium: one paper's drafts; can plant wrong answers that a careless admin approves | Assignment ranges; verification is visible in the audit log; admin approval before publishing; two-person approval later (P2) |
| T6 | Compromised admin account | Everything: read every draft and source PDF, publish altered packs to every student, delete catalog rows | Low | **Critical** | MFA for admins (P1); audit log (P0, written); signed packs, so a stolen session alone can't push content (P1/P2); daily Supabase backup (P1) |
| T7 | Attacker inspecting the APK and traffic | Learns the API URL (it's also in the public repo) and the pack format. Nothing secret is in the APK: no keys, no content (checked). | High | Low by itself; it's the first step of T3 | Don't rely on obscurity. P1 controls apply. |
| T8 | Bot bulk-downloading | Same as T3, repeated: drives Supabase egress (5.7 MB per full copy) | Medium | Low to medium: free-plan egress quota | Rate limits per IP and per install (P1) |
| T9 | Someone with a leaked preview URL | Before today: preview URLs of `euee-prep-ajd8` were public and connected to production with the service key. **Now in code: previews refuse every write** (not deployed yet). Reading is still possible until Vercel Authentication is on. | Low | Medium (writes) → Low (reads) | Read-only previews (done, tested); Vercel Authentication (founder) |
| T10 | Laptop theft, loss or disk failure | Full source material (A1, A3, A4), readable, with no other copy | Low to medium | **Critical** (loss); High (leak) | Encrypted off-site backup and an encrypted container (P0, founder) |

**Casual copying versus reverse engineering.** Casual copying means screenshots, forwarding a ZIP, or using the public API. The first two can't be prevented at all. The third is the only one that is cheap to stop, and it is currently the easiest route to the whole bank. Determined reverse engineering of the app (root, hooking the decryption, replaying a genuine install's requests) can't be stopped in an offline-first app, only slowed and made traceable.

## 4. Findings

| ID | Severity | Finding | Status |
|---|---|---|---|
| C-1 | **High** | An exam scan has been committed to the **public** repository since 9 Sep (A2). The repository also publishes the extraction pipeline (A14). | **Mostly resolved, 22 December 2026.** The founder kept the repository public (portfolio) and approved removing the scan from history. `git filter-repo` removed both paths, and `master` and `release-prep` were force-pushed: old tips `f1186d9` and `f5cf160`, now `0e7597f` and `f360069`. **Still open:** GitHub's cached copies under the old IDs (first changed commit `5e8bbe0`); a Support request is prepared ([git-history-cleanup.md](git-history-cleanup.md)). `.gitignore` now blocks `*.pdf`, `*.zip`, `*.sqlite`, `content-pack.json` and `euee-papers-*/`. `tests/repo-hygiene.test.ts` fails if any new scan, archive or question bank is tracked. |
| C-2 | **High** | The whole published bank is downloadable anonymously, without limits or logging, in seconds (section 1; [content-delivery-security.md](content-delivery-security.md)). | **Open, P1 design ready.** Not changed now: every option touches the download path that existing installs use, so it needs a staged rollout. |
| C-3 | **High** | Source material exists only on an unencrypted laptop, with no backup (A1, A3, A4, A17). | **Open, founder action (P0).** Encrypted off-site backup; encrypted container. |
| C-4 | Medium | Open sign-up, and the reviewer picker shows self-chosen names (S-2). | **Open, founder action (P0).** Turn off sign-up; account audit queries in [deployment-plan.md](deployment-plan.md). |
| C-5 | Medium | Any signed-in account can notify any user (S-11). | **Fix written and tested, not applied** (`20261222000001`). |
| C-6 | Medium | Previews were public and could write to production (S-12). | **Fixed in code, tested; not deployed.** Fail-closed read-only mode. Vercel Authentication is the founder's step. |
| C-7 | Medium | Admin accounts use only a password. There is no MFA and no in-app account recovery (recovery is by Supabase email). | **Open, P1.** Supabase TOTP MFA, enforced in the database for admin actions. |
| C-8 | Medium | Packs carry an integrity checksum, not proof of who made them: anyone can recompute SHA-256. The app trusts whatever its API serves over HTTPS. | **Open, P1/P2.** Ed25519-signed packs (design in [content-protection-architecture.md](content-protection-architecture.md)). |
| C-9 | Low/Med | Publishing, deleting catalog rows, role changes and revocations left no audit record. | **Fix written and tested, not applied** (`20261222000002`, append-only log). |
| C-10 | Low | Content on the phone is plaintext in app-private storage. Android backup is on, so `adb backup` works on Android 7–11. | **Accepted for launch.** Evaluated in [content-delivery-security.md](content-delivery-security.md) §5; encryption is P2. |
| C-11 | Low | Signed download URLs live for an hour and can be shared. The catalog is cached publicly for 60 s. | **Open, P1.** Replaced by per-download redirects with 60-second URLs. |
| C-12 | Info | Page images go to Google's Gemini API during extraction. | Accepted; mention in the studio's internal policy. |
| C-13 | Info | The nightly extraction worker has failed on every scheduled run since late November (91 runs, 5 successes). | Operational, not security. |
| C-14 | Info | Public Actions artifacts are test APKs with no content, and the logs print no content (checked). | No action. |

## 5. What was implemented and tested in this audit

| Change | Tested by | Deployed |
|---|---|---|
| Fail-closed read-only mode for every non-production deployment (proxy, every mutating server action, publishing, worker routes, worker dispatch) | `tests/read-only-mode.test.ts` (61 tests, including a source scan that fails on any new unguarded write path); `tests/publish-flow.test.ts` (a preview makes no Supabase call at all); runtime check of one build run as preview and as production | No |
| Notification sender guard (C-5) | `supabase/tests/access.sql` (5 checks); the suite fails if the migration is missing | No: migration not applied |
| Append-only content audit log (C-9) | `supabase/tests/access.sql` (13 checks: logging by admin, SQL editor and service role; nobody can write, rewrite or erase it through the API) | No: migration not applied |
| Database access boundaries: anonymous, sign-up, reviewer, admin, service role | `supabase/tests/run.sh`: 42 checks over all 31 migrations, also reachable as `npm run test:db` | Production checked read-only for anonymous access: matches |
| Source material kept out of git (C-1, going forward) | `.gitignore` rules; `tests/repo-hygiene.test.ts`; scan removed from history on 22 December 2026 | In effect locally; the hygiene test does not run in CI yet |

Everything else in these four documents is a recommendation or a design, and says so.

## 6. Answer: could a competitor copy all 4,000+ questions?

**What stops them today:** nothing technical. They don't need an account, an app install, or any skill beyond a loop.

**How they'd get it:**
1. `GET https://euee-prep-ajd8.vercel.app/api/published-papers`. The URL is in the public repository, and in the APK's traffic.
2. Download the 52 `download_url`s. Each ZIP holds one `content-pack.json` with every prompt, choice, answer index and explanation.
3. Total: 5.7 MB, about 10 seconds. Doing it again next month picks up corrections.

The fallback routes are slower: install the app, download every paper, then copy the SQLite file (root, emulator, or `adb backup` on Android ≤11), or screenshot it.

**What would make it significantly harder** (in order of value for effort):
1. **Stop handing out the bank in one response** (P1). The catalog lists metadata only. Each paper is fetched through `/api/papers/<id>/download`, which:
   - rate-limits per IP and per install
   - logs the download
   - redirects to a signed URL valid for 60 seconds

   Existing installs keep working, because they follow redirects. A scraper then needs many IPs and install ids, and leaves a trail.
2. **Provenance records** (P1). This replaces the "canary questions" of an earlier draft, which is withdrawn: no study material is altered or faked. The evidence of copying is:
   - our own explanations;
   - documented corrections of errors in the official papers;
   - our transcription and diagrams;
   - a signed, independently timestamped manifest of every published pack ([content-provenance.md](content-provenance.md)).

   This is what makes legal action (copyright claim, Play Store complaint) practical.
3. **Install attestation** (P2). Short-lived tokens bound to a genuine Play install (Play Integrity), required for downloads at a lower trust level, without blocking students. This stops scripts that don't run on a real phone.
4. **Encrypt content on the phone** (P2). This stops casual copying of the database file. It does not stop someone who hooks the app at runtime.

**What can't be stopped:** a determined competitor who installs the app on a rooted phone and reads the questions as they're displayed, or who pays students to type them out. Against that, the defences are evidence (provenance records, download and audit logs), terms of use, and speed: keep improving explanations and content faster than they can copy.
