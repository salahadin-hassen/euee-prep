# Production readiness assessment: 22 December 2026

Written for the founder, who decides what is pushed, applied, deployed and published. Everything below was done locally: no branch was pushed, nothing was deployed, no migration was applied, no content was published, and no GitHub, Supabase or Vercel setting was changed. Production was only read: the public catalog, one public settings endpoint, and HEAD/GET requests to public URLs.

**Verdict: not production-ready, and not yet ready for a public free-trial release.** The code and its local tests are in good shape. What is missing is mostly outside the code: an unresolved rights decision, a scan still served by GitHub's cache, no signed bundle or Play listing, no real staging environment, no device tests, no verified backup, and the reviewed code is not deployed. Each has an owner and exact steps in [Founder actions](#founder-actions).

Evidence words used throughout:
- **Verified locally**: a command run here today passed; named below.
- **Verified in production (read-only)**: observed today on the live system without changing it.
- **Implemented, not verified**: in the code, but not exercised where it matters.
- **Founder action**: needs an account, a dashboard or a decision.

## 1. Current state

### Repositories and branches

| Repository | Branch | Commit | State |
|---|---|---|---|
| App (public) | `master` (GitHub) | `0e7597f` | deployed to Vercel production |
| | `release-prep` (GitHub) | `f360069` | pushed |
| | `master` (local) | `3988f7a` | 22 commits ahead of GitHub, not pushed |
| | `feature/lifetime-unlock` | `c82d032` | local only |
| | `feature/production-readiness` | `7ba045d` | local only |
| | `feature/content-pipeline` | `1358c55` | local only; unchanged by this work |
| | **`feature/production-hardening`** (new) | see §8 | local only; stacked on `feature/content-pipeline` |
| Content (private) | `main` (default) | `0311cf8` | on GitHub; repository private (anonymous request: 404) |
| | `feature/content-ci` | `1e4fb21` | on GitHub |
| | `fix/2014-physics-figure-names` | `cd339ef` | on GitHub |
| | `docs/studio-pipeline` | `df3c932` | on GitHub |
| | `import/initial-content` | `0311cf8` | on GitHub; unchanged |
| | **`ci/hardening`** (new) | `9e05241` | local only; stacked on `docs/studio-pipeline` |

Each branch contains the one before it: `origin/master` ⊂ `master` ⊂ `feature/lifetime-unlock` ⊂ `feature/production-readiness` ⊂ `feature/content-pipeline` ⊂ `feature/production-hardening`. Both working trees were clean before work started.

### Production, observed today (read-only)

| What | Observed | Meaning |
|---|---|---|
| Studio code | Routes added after `0e7597f` (`/api/deployment-mode`, `/api/purchases/product`, `/api/me/entitlements`) answer 404 | Production runs `origin/master`. None of the security, payment or pipeline work since is live. |
| Catalog | 52 papers, all version 1.0.0, each with a signed download URL given to anonymous callers | The whole bank can be downloaded without an account (C-2). Every paper is effectively free today. |
| Response headers | HSTS present; no Content-Security-Policy, no X-Frame-Options | The header work is on unpushed branches. |
| Supabase Auth | `disable_signup: false`, email confirmation on, email the only provider | Anyone can create a studio account (H-1). With production's current migrations, a new account becomes a reviewer. |
| GitHub cache (C-1) | The old raw URL of the biology 2015 scan under `f1186d9` answers HTTP 200; the old commit page `5e8bbe0` answers 200 | The scan is still downloadable. The Support purge has not happened. |
| Migrations | 28 migration files exist on `origin/master`; 39 on this branch | At most 28 are applied. The 11 newer ones are unapplied (8 written earlier, 3 here). The exact applied list needs the founder: `select version from supabase_migrations.schema_migrations order by 1;` |
| Feature flags | `PAPER_ACCESS_MODE`, `CATALOG_DOWNLOAD_MODE`, `CONTENT_SOURCE_MODE` default to off | Not readable from outside; assumed unset in production because the code that reads them isn't deployed. |

### Content

| Source | Papers | Questions |
|---|---|---|
| Private content repository (`main`) | 53 | 4,198 |
| Release candidate from `0311cf8` (rebuilt today) | 52 built, 1 skipped (`2018/english-natural-round3`, pack id collision) | 4,098 |
| Live catalog | 52 | 4,098 |

## 2. Architecture and dependencies

```mermaid
flowchart LR
  subgraph Phone["Student phone (Flutter, offline-first)"]
    App[App + Drift DB<br/>packs sealed with Keystore key]
  end
  subgraph Vercel["Vercel"]
    Studio[Content Studio<br/>Next.js: staff UI + student API]
    Preview[Preview deployments]
  end
  subgraph Supabase["Supabase kbzxfizxnqzwlnkscdhg"]
    Auth[Auth]
    DB[(Postgres + RLS<br/>orders, entitlements,<br/>questions, audit)]
    Storage[(Storage<br/>published-papers, sources)]
  end
  subgraph GitHub["GitHub"]
    AppRepo[euee-prep<br/>public: code only]
    ContentRepo[Private content repository<br/>questions, figures]
    Actions[Actions: CI, canary,<br/>extraction worker]
  end
  Laptop[(Founder's laptop<br/>original scans,<br/>encrypted backups)]

  App -- "HTTPS: catalog, sign-in,<br/>orders, pack download" --> Studio
  Studio -- service role<br/>(server only) --> DB
  Studio -- user sessions --> Auth
  Studio -- signed URLs --> Storage
  App -. "60 s signed URL" .-> Storage
  Studio -- "GitHub App token,<br/>contents:read, one repo" --> ContentRepo
  AppRepo -- "git push → build" --> Studio
  AppRepo -- "git push → build" --> Preview
  Preview -- "same Supabase today (H-2)" --> DB
  Actions -- "worker secret" --> Studio
  Laptop -- "manual import" --> ContentRepo
```

What depends on what, and what breaks when it fails:

| Component | Depends on | If it fails |
|---|---|---|
| Student app | Studio API (online only: catalog, sign-in, orders, downloads) | Downloaded papers keep working offline. New downloads, sign-in and purchases stop. |
| Studio | Supabase (Auth, DB, Storage), Vercel | Staff work and new downloads stop. |
| Content import | Private content repository through the GitHub App (not configured yet) | Imports stop; existing drafts and published packs are unaffected. |
| Payments | Studio, Supabase, a human with the bank statement | Orders wait; nothing is granted wrongly. |
| Backups | The founder running the backup script and keeping the passphrase | Unrecoverable loss of the source material. |

## 3. Gap analysis, by priority

P0 blocks a public release. P1 must be fixed before taking money or growing. P2 before substantial growth. P3 later. "Here" means fixed on the new local branches.

| ID | Priority | Gap | Owner | State |
|---|---|---|---|---|
| RIGHTS-1 | **P0** | All 53 papers are recorded as `public_exam_unverified`. The new pipeline correctly blocks distributing them; the 52 live packs predate the gate. A public Play release distributes them at scale. | Founder (legal basis) | Open: founder decision 1 in [content-pipeline.md](content-pipeline.md#founder-decisions) |
| C-1 | **P0** | GitHub still serves the exam scan under old commit IDs (HTTP 200 today). | Founder (GitHub Support) | Open: request prepared in `~/euee-history-cleanup/` |
| PLAY-1 | **P0** | No upload key, no signed bundle, no Play Console app. | Founder | Open ([release-process.md](release-process.md)) |
| DEPLOY-1 | **P0** | Reviewed code is not deployed: production runs `0e7597f` without CSP, the sign-up fix, tiers or payments. | Founder approves push; then migrations | Open |
| DR-1 | **P0** | No encrypted backup of the source material is evidenced: `~/euee-content-backup/` holds a manifest and one rescued scan, no archive. The tool works (self-test passed today). | Founder (passphrase) | Open |
| DR-2 | **P0** | Three live packs cannot be rebuilt from the content repository: Geography 2014 and 2015 hold 8 figures that the repository withholds; Physics 2014 differs. The live ZIPs are the only copy of what students have. | Founder | Open: back up the 52 live ZIPs (§6) |
| H-1 | P1 (P0 for paid) | Production sign-up is open (confirmed today); a new account becomes a reviewer until `20261223000001/2` are applied. | Founder (Auth setting) | Open; code fix exists, unapplied |
| H-4 | P1 (P0 for paid) | The built-in Supabase mailer can't carry sign-in codes at volume. | Founder (SMTP) | Open |
| STAGE-1 | P1 (P0 for paid) | No staging environment; no browser test of the pipeline or payments against real Supabase. | Founder creates project; then test | Open (§7) |
| DEV-1 | P1 (P0 for paid) | No physical-device run of the paid flow, Keystore loss or upgrade path ([device-test-plan.md](device-test-plan.md)). | Founder (phones) | Open |
| H-2 | P1 | Preview deployments are public and read production data (writes are refused in code). | Founder (Vercel protection) | Open |
| CI-1 | P1 | App CI tested Flutter only; Studio, database and secret checks never ran in CI. | Here | **Fixed (local)** |
| CI-2 | P1 | Content CI never ran: the workflow is not on `main`, and pull-request commits weren't checked individually. | Here + founder | **Hardened (local)**; runs once a pull request is opened |
| DB-2 | P1 | A job whose extraction worker died could never be reclaimed (trigger conflict). | Here | **Fixed (local, unapplied)** |
| SEC-1 | P1 | Studio sign-in followed any `?next=` URL, including other sites. | Here | **Fixed (local)** |
| C-2 | P1 (P0 for paid) | Anonymous download of the whole bank. Tiered mode exists but isn't deployed. | Deploy + `PAPER_ACCESS_MODE` | Open |
| DB-1 | P2 | Five SECURITY DEFINER functions executable by `anon`; nine tables with `anon` grants; new functions anon-executable by default. Each function checks the caller, so nothing was exposed. | Here | **Fixed (local, unapplied)** |
| PAY-2 | P2 | A student losing a same-reference race got a generic error, not "reference already reported". Integrity was never at risk. | Here | **Fixed (local)** |
| OPS-1 | P2 | No single place shows what needs doing (payments waiting, stuck jobs, security changes). | Here | **Added (local, unapplied)** |
| OPS-2 | P2 | Nothing alerts when production breaks. | Here | **Added (local)**: daily canary |
| CS-1 | P2 | Production would accept a long-lived static token for the content repository. | Here | **Fixed (local)**: production accepts only the GitHub App |
| GOV-1 | P2 | Content repository allows forking; rulesets not applied. | Founder | Open (`GOVERNANCE.md` in the content repository) |
| CRASH-1 | P2 | No crash reporting beyond Play vitals. | Founder decision | Open (recommendation in [production-readiness.md](production-readiness.md)) |
| TIER-1 | P1 (P0 for paid) | No migration assigns tiers, and an unlisted paper counts as paid. Turning on `PAPER_ACCESS_MODE=tiered` before the approved trial list is applied locks every paper, the free ones included. Found by the upgrade rehearsal. | `seed/trial_papers.sql` approved 2026-12-24 (3 papers), not applied; here: alarms | **Alarms added (local)**: Operations page and canary. All 12 pack ids in the seed exist in the live catalog today. |
| STU-1 | P2 | Hosted Supabase Auth marks a student in a second statement after creating the account, so every student got a `pending` studio profile (no access, but it fills the staff waiting list). Local tests inserted both at once and missed it; the staging run found it. | Migration `20261225000003_student_profile_cleanup.sql`; three checks in `access.sql`. Applied to staging, not production. |
| H-1b | P1 | Accounts that signed themselves up before the fix keep `reviewer`; the migration deliberately changes no existing role. | Founder | **Audit query added**: `supabase/tests/upgrade/account-audit.sql` (read-only) |
| L-1 | P3 | Legacy payment-proof UI behind an off flag. | Later | Open |

## 4. What was changed, and how it was tested

### Public app repository, branch `feature/production-hardening`

| Commit | Change | Findings |
|---|---|---|
| `4c2a71d` | CI: `studio.yml` (tests, typecheck, lint, production build with placeholder values, no server secrets in browser bundles, database tests, secret and exam-material guard over the tree **and every commit of a pull request**, `npm audit`); `app.yml` adds an Android release build on every change and puts the signed bundle behind the `play-release` environment; every action pinned to a commit. `lib/repo-guard.ts` + `scripts/repo-guard.ts`. Production refuses `CONTENT_SOURCE_TOKEN`. | CI-1, CS-1 |
| `f9388f3` | Migrations `20261225000000_api_role_least_privilege.sql`, `20261225000001_fix_extraction_requeue.sql`; `supabase/tests/privileges.sql`. | DB-1, DB-2 |
| `f25982d` | `supabase/tests/concurrency.sh`: two real sessions race approvals and transfer references. `submitPaymentOutcome` maps the losing race to `reference_in_use`. | PAY-1 evidence, PAY-2 |
| `e258a2c` | Migration `20261225000002_operations_status.sql`; Operations page; `lib/operations.ts`; `scripts/production-canary.ts`; `production-canary.yml`. | OPS-1, OPS-2 |
| `39076ad` | `lib/safe-next.ts`; sign-in uses it. | SEC-1 |
| (this commit) | This document and [ci-cd.md](ci-cd.md). | |

### Private content repository, branch `ci/hardening` (`9e05241`)

- `tools/check_history.py`: every commit of a pull request is checked for scans, archives, oversized files, excluded source files and credentials.
- `validate_content.py`:
  - fails a repeated question within a paper;
  - notes the same question in two papers, and wording that mentions a figure the paper lacks;
  - adds OAuth-secret, Google-key, database-URL and Slack-token patterns.
- `validate.yml`: actions pinned, full history fetched, history step added.
- `GOVERNANCE.md`: default branch updated; new checks listed.
- 8 new tests (33 in all).

### Test results, run today

| Command | Result |
|---|---|
| `cd content-studio && npm test` | **516 / 516 pass** (460 at the start of the day) |
| `npm run test:db` | **283 checks pass**: 176 access, 85 content source, 20 privileges and operations, 2 payment races (261 at the start) |
| `supabase/tests/upgrade/upgrade-rehearsal.sh origin/master` | **Passes**: production's 28 migrations + production-shaped data, then the 11 pending ones (about 1.8 s); existing rows unchanged in all 14 tables; every suite passes on the upgraded database (§5, UPG-1) |
| `npm run typecheck`, `npm run lint` | clean |
| `next build` in a clean checkout, no `.env.local`, placeholder public values | succeeds; no server credential names in `.next/static` |
| `npm audit` | 0 vulnerabilities |
| `node --experimental-strip-types scripts/repo-guard.ts --tree` and `--range origin/master..HEAD` | OK (32 local commits checked) |
| `flutter test` | **376 / 376 pass** (369 at the start) |
| `flutter analyze` | 16 info-level notes, all pre-existing; 0 warnings, 0 errors |
| `flutter pub get --enforce-lockfile` | OK |
| Content repository: `validate_content.py`, `manifest.py check`, `unittest` (33), `check_history.py main..HEAD` | all pass |
| Red/green: `privileges.sql` without the new migrations | fails, naming exactly the five functions; then fails on the requeue trigger; passes with both |
| `production-canary.ts` against production | OK: 52 papers, one pack downloaded at its listed size |

Not run here: the GitHub Actions workflows themselves (nothing was pushed); anything on a phone; anything against a real Supabase other than the read-only checks above.

## 5. Findings in detail

### DB-1: API role privileges (P2, fixed locally)
- **Evidence:** in a throwaway database built from all migrations, these SECURITY DEFINER functions had `anon` EXECUTE: `import_manual_questions`, `revoke_review_assignment` and `can_edit_question` (role checked inside), plus the trigger functions `refresh_extraction_job_progress` and `requeue_expired_extraction_pages` (not callable outside a trigger). Nine older tables had `anon` table privileges, behind RLS with no `anon` policy. Supabase's default privileges would grant every future function to `anon`.
- **Fix:** `20261225000000`. Revokes all of the above. Keeps `authenticated` (staff sign in as `authenticated`; the role check stays inside). Changes the defaults: the PUBLIC default is global, so it is revoked globally; a per-schema revoke alone left new functions executable, which the new test caught.
- **Tests:** `privileges.sql` 1–7, including that both triggers still fire for a role without EXECUTE.
- **Remaining risk:** none known. Verify on staging that the studio's review and manual-import pages still work.

### DB-2: dead extraction workers (P1, fixed locally)
- **Evidence:** updating an `extraction_jobs` row whose lease had expired failed with "tuple to be updated was already modified by an operation triggered by the current command". Reproduced as superuser on the schema without the new migrations. `claim_extraction_job` does exactly this when it reclaims a job, so a crashed worker's job stayed stuck forever.
- **Fix:** `20261225000001`. The progress trigger skips page updates that cannot change its counts (`processing` → `queued`).
- **Tests:** a real reclaim through `claim_extraction_job` as `service_role`; the page is requeued; the counters are unchanged; failures are still counted.

### PAY-1 / PAY-2: payment races (evidence; P2 fixed)
- **Evidence:** `concurrency.sh` holds an approval open in one session while a second admin approves the same order. The second waits on the row lock, then gets `already_approved`. One entitlement results, decided by the first admin.
- Two students claiming one transfer at the same moment: the unique index lets exactly one order hold it. The loser got a raw database error, which the studio turned into a generic failure.
- **Fix:** `submitPaymentOutcome` maps that constraint to `reference_in_use`, the message a student already gets in the sequential case.
- The existing ~50 payment checks in `access.sql` already cover the rest:
  - server price, self-approval, reviewer and pending roles;
  - service-role denial, idempotent approval;
  - amount mismatch, forged references;
  - revocation, and that submission grants nothing.

### SEC-1: open redirect after sign-in (P1, fixed locally)
- `app/login/page.tsx` pushed `?next=` unchecked, so `/login?next=https://look-alike.example` sent staff elsewhere right after a real sign-in.
- `safeNextPath` allows only a same-site path. 16 tests cover `//host`, `/\host`, `javascript:` and control characters.

### UPG-1: upgrade rehearsal from production's schema
- **Why:** every other database test builds the schema from scratch. Production instead has the 28 migrations deployed from `master`, plus data written by the old functions.
- **What it does:** `supabase/tests/upgrade/upgrade-rehearsal.sh [BASE_REF]` runs on a throwaway PostgreSQL:
  1. Applies the migrations exactly as they are at `BASE_REF`, and fails if any deployed migration file has been edited since.
  2. Seeds production-shaped data through production's own RPCs, as the users who would call them: owner, admin, reviewers, and a self-registered "reviewer"; an approved paper, a paper awaiting approval and a draft; 52 catalog rows; notifications and audit history; an extraction job whose worker died.
  3. Snapshots every table over its original columns.
  4. Applies each pending migration in order, timed.
  5. Compares the snapshots, then runs `post-upgrade.sql` and every other suite on the upgraded database.
- **Result today:**
  - all 11 apply, in about 1.8 s;
  - no existing row changed in any of the 14 tables;
  - the paper reviewed before the upgrade can be approved after it;
  - the job stuck before the upgrade is reclaimed (DB-2);
  - new sign-ups get `pending`;
  - access, content-source, privilege and race suites all pass.
- **In CI:** the database job runs the rehearsal on every pull request.
- **Findings:** TIER-1 and H-1b (table in §3).
- **Two fixtures corrected:** `access.sql` rewrote every 1.0.0 catalog title and revoked an arbitrary review assignment. It now touches only its own rows.

### API-1: app and studio agree on the API (verified locally)
- **Why:** the app and the studio were each tested only against hand-written fakes. A renamed field would have passed both suites and broken sign-in, purchases or the catalog for students.
- **How:** `content-studio/tests/api-contract.test.ts` runs the real handlers through sign-in, purchase, payment report, cancellation, entitlements and the refusals the app explains, and records the answers in `test/fixtures/api_contract.json`. `test/contract/api_contract_test.dart` feeds them to the app's real parsers and checks that the app sends exactly the request bodies the studio accepts.
- **Result:** no mismatch found. Renaming `order_id` in the recording made both tests fail, as intended. Both run in CI.
- **Limits:** the handlers use in-memory dependencies, so real Supabase, the Next.js route wrappers, the network and the pack download itself are not covered. Staging (§7) covers those.

### Security review: what was checked and found clean
- **XSS:** no `dangerouslySetInnerHTML`. Figures from the content repository render as `data:image/png` from verified PNG bytes.
- **SSRF:** the only server-side fetches go to fixed GitHub hosts built from server configuration. The repository owner and name are validated.
- **SQL injection:** no SQL built from strings in the studio. All writes are RPCs or PostgREST filters.
- **CSRF:**
  - student API routes authenticate by bearer token, and no API route reads cookies;
  - studio mutations are server actions (Next.js checks the Origin) that call `assertStudioWritable()` and role-checking RPCs.
- **IDOR and privilege escalation:** covered by `access.sql` (orders, entitlements and phones are row-scoped; role guard trigger; service role can't mint admins) and by `content_source.sql`.
- **Supply chain:** `npm audit` 0; actions pinned; Flutter lockfile enforced in CI.
- **Malicious content repository input:**
  - manifest and SHA-256 checks on every file;
  - size limits;
  - PNG verification;
  - the quality gate;
  - imports create drafts only.
- **Preview-to-production isolation:** writes are refused on previews in code (`read-only-mode.test.ts`). Previews still read production (H-2).
- **DRM:** not claimed. A rooted phone can read displayed content (L-3 in [security-review-2026-12-22.md](security-review-2026-12-22.md)).

### Content discrepancies (investigated, nothing changed)

| Item | Finding | Decision needed |
|---|---|---|
| 2018 English round 3 | 100 questions; its pack id equals the main 2018 English pack. The release candidate skips it. | Publish as `english-2018-natural_science-r3` (set `exam_round = 3` first), merge, or leave out (founder decision 2) |
| Physics 2014 figures | The candidate adds figures to q1, q8 and q9 (`fix/2014-physics-figure-names`). The new figure note also lists booklet q20; check whether it needs one. | Publish as 1.0.1 (decision 3) |
| Geography 2014 and 2015 | Live packs hold 8 figures the repository withholds (derived from the scan): 2014 booklet 95, 97, 98; 2015 booklet 95–99. Notes also flag 2014 booklet 96 and 99 as mentioning a figure. | Redraw or keep live (decision 4) |
| SAT 2016 social science Q28 | Typed from booklet 084, checked against 088; Q28 dropped. Unchanged. | Decision 5 |
| 49 / 52 exact | Re-run today: 49 identical in content, 3 differ (the two rows above), 1 skipped. Two builds were byte-identical. | None |
| Figure wording | 35 questions in 17 papers mention a figure but have none. Many are expected ("the graph of f(x) = …"). | Reviewer pass; not a release blocker |
| Shared question | 2015 SAT natural q3 equals 2015 SAT social q2. | Probably correct (shared paper section) |

## 6. Backups and disaster recovery

### Drills run today, in isolated folders

| Scenario | Drill | Result |
|---|---|---|
| GitHub repository lost or compromised | `git bundle` of all content branches (1.9 MB) → clone into a new folder → compare branch tips → validator and manifest on `main` and `docs/studio-pipeline` | **Passed**: 6/6 branch tips identical; validation and manifest OK |
| Database corruption or deletion | Populated throwaway database → `pg_dump -Fc` → restore into a separate fresh cluster → compare | **Passed**: row counts identical in 31 tables; contents identical in `questions`, `question_revisions`, `content_audit_log`, `purchase_orders`, `user_entitlements` and `source_paper_imports`; 20 triggers restored; privilege tests pass on the restored copy |
| Incorrect publication / lost storage | Rebuild every pack from the pinned content commit and compare with the live packs | **Partly recoverable**: 49/52 identical; 3 differ (DR-2) |
| Source material lost | `tools/backup/test-source-backup.sh` (synthetic files) | **Tool passed**: encrypted, verified, restored byte for byte; wrong passphrase and damaged archive refused. **No real archive exists to restore** (DR-1). |

The database drill proves the dump-and-restore procedure on this schema. It does not restore a real Supabase project: real restores need Supabase's own `auth` schema and roles, so practise one on the staging project.

### Targets (proposed for the founder to accept)

| Asset | Recovery point (max loss) | Recovery time | How |
|---|---|---|---|
| Source material (scans, banks) | 1 week | 1 day | Weekly `source-backup.sh backup` to two places, one off-site |
| Private content repository | 0 (every commit) | 1 hour | GitHub + a weekly `git bundle` kept with the source backup |
| Database (orders, entitlements, drafts, audit) | 24 hours | 4 hours | Supabase daily backups (Pro plan) or a weekly encrypted `pg_dump` on the free plan |
| Published packs (52 ZIPs) | 0 | 1 hour | Copy the 52 ZIPs into the backup set after every publication (DR-2) |
| Studio deployment | 0 | minutes | Vercel "Promote to Production" on the previous deployment |
| Credentials | n/a | 1 hour | Rotation steps in [operations-checklist.md](operations-checklist.md) |

### Backing up the live packs (founder, after every publication)

```bash
mkdir -p ~/euee-content-backup/packs/$(date +%F) && cd "$_"
curl -s https://euee-prep-ajd8.vercel.app/api/published-papers > catalog.json
python3 -I -c 'import json,urllib.request; [open(f"{p[\"pack_id\"]}-{p[\"pack_version\"]}.zip","wb").write(urllib.request.urlopen(p["download_url"]).read()) for p in json.load(open("catalog.json"))["papers"]]'
ls *.zip | wc -l   # expect 52
```

Then include that folder in the next encrypted source backup. After tiered mode is on, paid packs have no public URL; download them with the service role from Storage instead.

## 7. Staging environment (founder steps, then the test run)

Nothing here could be created without the founder's accounts. Exact steps:

1. **Supabase:** create a new project `euee-prep-staging` in the same region. Never reuse production keys. In Auth, turn off public sign-up. In SQL, apply every file in `content-studio/supabase/migrations/` in name order.
2. **Storage:** create the four private buckets `question-images`, `source-pdfs`, `extraction-assets`, `published-papers`.
3. **Accounts:** create `staging-owner@…`, `staging-admin@…`, `staging-reviewer@…` in Auth. Set their roles in `profiles` (owner first, by SQL). Students come from the app's email sign-in.
4. **GitHub App:**
   - Settings → Developer settings → GitHub Apps → New. Name it `euee-content-reader`.
   - Repository permissions: **Contents: Read-only** (Metadata: read is automatic); nothing else. No webhook.
   - Install it on **only** the private content repository.
   - Generate a private key. Note the App ID and installation ID.
5. **Vercel:**
   - Create a separate project (or a Preview environment) for the same repository.
   - Turn on Deployment Protection (Vercel Authentication).
   - Set these environment variables, with staging values only: `NEXT_PUBLIC_SUPABASE_URL`, `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY`, `SUPABASE_SERVICE_ROLE_KEY`, `CONTENT_SOURCE_MODE=github`, `CONTENT_SOURCE_REPOSITORY=<owner>/<content repository>`, `GITHUB_APP_ID`, `GITHUB_APP_INSTALLATION_ID`, `GITHUB_APP_PRIVATE_KEY`, `PAPER_ACCESS_MODE=tiered`.
   - Also set a test price and a fake payment method ("TEST ACCOUNT", "0000000000") in the studio.
6. **Test papers:** use one paper from the content repository. Staging is private, and nothing there reaches students. Never publish to production from staging.

Then run, in a browser, and record each result with a screenshot:

| # | Step | Expected |
|---|---|---|
| 1 | Sign in as admin | Studio opens; the admin site's Health page shows every line working |
| 2 | Content repository → commit `cd339ef` (full SHA) | Manifest verified, 53 papers listed |
| 3 | Open `2014/physics` | Provenance, issues, figures for q1/q8/q9 |
| 4 | Database dry run | Counts, no writes |
| 5 | Import | Draft created; provenance recorded |
| 6 | Re-import the same commit | "Unchanged"; nothing duplicated |
| 7 | Import `docs/studio-pipeline` | No question changes (docs only) |
| 8 | Review as the reviewer; edit one explanation; re-import | Reviewer edit survives; change listed for review |
| 9 | Accept and reject changes | Revisions appended; audit entries |
| 10 | Release candidate (`scripts/release-candidate.ts` against the same commit) | Byte-identical on two runs |
| 11 | Try to publish | Refused: `public_exam_unverified` (the rights gate works) |
| 12 | Grant a documented staging-only rights exception; publish to staging | Published; catalog lists it; the app downloads it |
| 13 | Publish the previous content as a higher version | App updates forward; progress kept (rollback) |
| 14 | Payments: student orders, submits a fake reference; a second admin approves | Entitlement; Operations count changes; revoke works |
| 15 | Revoke the GitHub App installation | Import shows "forbidden"; nothing else breaks |

## 8. Deployment plan (when approved)

1. **Content repository:** push `ci/hardening`. Open one pull request, `ci/hardening` → `main`; the stack includes the CI, physics and docs branches. Watch the `validate` check run. Merge only with approval; that also puts the workflow on `main`. Then apply the rulesets in `GOVERNANCE.md` and turn off forking.
2. **App repository:** push the stack to a branch, open a pull request into `master`, and let the new CI run. Vercel builds a preview, read-only by code. Turn on Deployment Protection first (H-2).
3. **Before merging:** back up the production database; turn off public sign-up (H-1); confirm the applied migration list, and rerun `upgrade-rehearsal.sh` with the matching base if it is not exactly `origin/master`'s 28.
4. **Migrations, in order, one at a time:** `20261222000000` … `20261225000002`, following [security-migrations.md](security-migrations.md) for the first two. Each new one is privilege-only or replaces a function. Run its verification query each time.
5. **Merge to `master`:** Vercel deploys. Leave `PAPER_ACCESS_MODE` unset (all papers open, as today) until payments are ready. Run the canary. Check Operations. Run `account-audit.sql` and remove accounts you don't recognise (H-1b).
6. **Paid launch:** SMTP (H-4), staging run (§7), device run. Apply the approved `seed/trial_papers.sql` (TIER-1), check that the catalog shows 3 free papers, then set `PAPER_ACCESS_MODE=tiered`.

### Rollback SQL

DB-1, if a studio page fails with "permission denied" after `20261225000000`:

```sql
grant execute on function public.import_manual_questions(uuid, jsonb, text), public.revoke_review_assignment(uuid), public.can_edit_question(uuid) to anon;
grant execute on function public.refresh_extraction_job_progress(), public.requeue_expired_extraction_pages() to anon, authenticated, service_role;
grant all on table public.extraction_job_pages, public.extraction_jobs, public.extraction_questions, public.extraction_visual_assets,
  public.manual_imports, public.notifications, public.questions, public.review_assignments, public.source_documents to anon;
alter default privileges grant execute on functions to public;
alter default privileges in schema public grant execute on functions to anon;
```

DB-2: no rollback needed (the old behaviour was the bug). OPS-1: `drop function public.operations_status();`.

## 9. Readiness

| Area | Score | Why |
|---|---|---|
| **Free-trial release** | **4 / 10, not ready** | Code ready; blocked by the rights decision, the cached scan, no signed bundle, no verified backup, undeployed code |
| **Paid release** | **2 / 10, not ready** | All of the above, plus SMTP, staging, device tests, migrations and tiered mode |
| Content Studio | 6 / 10 | Well tested locally; production runs older code; sign-up open |
| Content pipeline | 6 / 10 | Verified, reproducible, rights-gated locally; no GitHub App; no staging run |
| Security | 6 / 10 | No unresolved critical code finding; open: C-1 (exposure), H-1, H-2, C-2 in production |
| Google Play | 2 / 10 | No key, bundle or listing |
| Operations | 5 / 10 | Runbook, status page, canary written; not deployed |
| Disaster recovery | 3 / 10 | Procedures drilled on test data; no real backup or real restore |

Acceptance criteria from the brief: 1 (CI) prepared, not yet run on GitHub; 2–10 verified locally; 11 outstanding (devices); 12 outstanding (staging); 13 procedures drilled, real backups outstanding; 14 no unresolved critical code finding, but C-1 and RIGHTS-1 are open; 15 documented here and in the linked runbooks.

## Founder actions

In order of impact:

1. **Rights (RIGHTS-1):** decide the legal basis for distributing the papers before any public release. Record it in the content repository's provenance; nothing changes it automatically.
2. **GitHub Support (C-1):** send the prepared purge request.
3. **Backups (DR-1, DR-2):** make the first encrypted source backup with a new passphrase stored offline; copy it off-site; restore it once into a test folder; back up the 52 live ZIPs.
4. **Supabase Auth:** turn off public sign-up (H-1). Choose an SMTP provider and enter its credentials (H-4).
5. **Vercel:** turn on Deployment Protection for previews (H-2).
6. **Approve pushes:** the content repository's `ci/hardening` (opens CI) and the app branch stack (runs app CI).
7. **Staging (§7)** and the **GitHub App**.
8. **Play:** upload key, `play-release` environment with you as required reviewer, Play Console app.
9. **Devices:** run [device-test-plan.md](device-test-plan.md) on two phones.
10. **Content decisions 2–5** above.
