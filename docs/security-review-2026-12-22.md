# Security review and production readiness: 22 December 2026

Branch `feature/production-readiness` (from `feature/lifetime-unlock`: current, rewritten ID `c82d032`; old ID `b444c35` before the 22 December history rewrite). Local only: this branch is not pushed, and nothing here is deployed or applied to production. The only remote change since this review was the founder-approved history cleanup of `master` and `release-prep` (C-1).

## How to read this

Each finding says what was checked, how it was checked, and its state:

- **Fixed (local):** code changed and tested on a throwaway database or in unit tests. Not in production until the migrations are applied and the studio is deployed.
- **Founder action:** needs a dashboard, account or business decision. Not done here.
- **Accepted limit:** cannot be fully prevented; documented.

Evidence commands:
- `npm run test:db` in `content-studio` builds a throwaway Postgres 16 with the Supabase shim and runs `supabase/tests/access.sql`.
- `npm test` runs the studio unit tests.
- `flutter test` runs the app tests.

## Executive assessment

The manual payment flow is built and tested locally, end to end in code. Approval is enforced in the database, and nothing a student or the app sends can grant access. **It is not ready to take real money.** Four things block a paid launch:

- GitHub still serves cached copies of an exam scan under old commit IDs, though the scan is now gone from the repository's branches (C-1);
- production sign-up is open;
- production email can't carry sign-in codes at volume;
- no real-environment or physical-device test of the new flow has been done.

The free-trial-only app can be released sooner. Its blockers are the cached scan copies on GitHub and the backup copy, not payments.

## Critical and high

### C-1: An original exam scan was in the public repository's history. History rewritten; GitHub's cached copies still open.
- **Evidence at review time:**
  - `curl https://api.github.com/repos/salahadin-hassen/euee-prep` returns 200 without credentials.
  - `git rev-list --all --objects` listed `entrance-papers/biology-2015.pdf`.
  - Untracking the file (old ID `3bb138e`, now `0c423c7`) did not remove it from history, from clones, or from any forks.
- **Impact:**
  - anyone could download the scan;
  - the whole source is public: migrations, security design, studio code.
  - No secrets are committed: `.env*` files are ignored, and the repository test `tracks no exam material` passes.
- **Founder decision:** keep the repository public, as a portfolio project, and remove the scan from its history.
- **Done on 22 December 2026:**
  - History rewritten with `git filter-repo`, removing exactly the two scan paths.
  - The two GitHub branches force-pushed with exact-SHA leases:

    | Branch | Old (historical) | Current (rewritten) |
    |---|---|---|
    | `master` | `f1186d9` | `0e7597f` |
    | `release-prep` | `f5cf160` | `f360069` |

  - A fresh public clone holds no scan object and no PDF path. The full record is in `docs/git-history-cleanup.md`.
- **Still open:**
  1. **GitHub's cached copies.**
     - Commit pages under the old IDs (`5e8bbe0`, which added the scan; `f1186d9`; `f5cf160`) still open.
     - The old raw URL under `f1186d9` still served the full scan after the push.
     - A GitHub Support request is prepared. Its old first-changed commit is `5e8bbe04f676015ab91582337f03c35ba32e026d`; it is now `e14751468a9d29df49fae442386759ab9132271d`.
     - Treat the scan as public until GitHub confirms a purge.
  2. Assume the scan has already been copied. Existing clones and crawls can't be recalled.
  3. The repository's security documents are public whenever these branches are pushed. Decide what to publish with that in mind.

### H-1: Every new sign-up became a studio reviewer, and production sign-up is open. Fixed (local) plus founder action.
- **Evidence:**
  - `handle_new_user` in `20260916000000` inserted every non-student user with role `reviewer`.
  - Production Auth settings, read earlier without changing them, show `disable_signup: false`.
  - With the public publishable key, anyone could sign up and get a studio account that admins see as an assignable reviewer.
  - The new test `a self-signup gets the pending role` reproduces the path in `access.sql`. It also shows the sign-up still reads 0 projects, questions and catalog rows, so data was not exposed beyond the studio shell.
- **Fix:**
  - `20261223000001_pending_role.sql` and `20261223000002_least_privilege_signup.sql`: new non-student accounts get `pending`, which no policy or function accepts.
  - `app/(studio)/layout.tsx` now admits only owner, admin, reviewer and uploader ("No studio access yet" otherwise).
  - Pages no longer default a missing profile to `uploader`.
- **Tests:** `access.sql` ("least-privilege sign-up" block) and `authorization.test.ts` (staff roles, layout guard).
- **Still needed:**
  - Turn off public sign-up in Supabase Auth. Students are created by the server's admin API and are unaffected.
  - List existing `auth.users` and `profiles`, and remove any you don't recognise (the account audit).

### H-2: Preview deployments are reachable without a login. Founder action.
- **Evidence:** this is a precondition from the release-candidate review. Preview URLs are public, and previews read production Supabase.
- **Mitigation already in code:** read-only mode. Every POST route and server action refuses on `VERCEL_ENV=preview`; `tests/read-only-mode.test.ts` scans every route. The new payment routes and admin actions pass this scan.
- **Needed:** turn on Vercel Deployment Protection for previews, or give previews their own Supabase project.

### H-3: No verified backup copy of the source material. Founder action.
- See `docs/source-material-backup.md`. Without a backup copy, a lost laptop or a deleted bucket loses the question bank.

### H-4: Production email cannot carry sign-in codes at volume. Founder action.
- **Evidence:** student sign-in sends an emailed code through Supabase Auth. The built-in Supabase sender is rate-limited to a few emails an hour per project, and is documented as not for production.
- **Needed:**
  - choose a sender domain and an SMTP provider you approve;
  - set up SPF, DKIM and DMARC for that domain;
  - enter the credentials in the Supabase dashboard yourself;
  - check that the email template includes `{{ .Token }}`.

  Nothing was configured here, and no credentials were invented. Until this is done, few students can sign in, and so few can buy.

## Fixed in this branch (medium)

### M-1: An admin could make anyone, including themselves, owner.
- **Evidence:** the policy "admins can update profiles" has no restriction on which role is set.
- **Fix:** the `guard_profile_role` trigger. Only an owner may grant or remove owner or admin, and nobody may change their own role.
- **Tests:** `an admin cannot make someone an owner`, `an admin cannot demote the owner`, `a reviewer cannot change its own role`.

### M-2: A leaked service key could mint an administrator, who could then approve payments.
- **Fix:** the same trigger refuses administrator role changes from the service role. This holds even for a key with no role claim.
- **Tests:** `the service key cannot mint an administrator`, `nor with a key whose JWT has no role claim`.
- **Note:** the service key remains a full-trust secret. It is server-only (`lib/supabase/service.ts`, allowlisted by test), never `NEXT_PUBLIC_`.

### M-3: The payment model trusted provider webhooks that don't exist.
- **Fix:** replaced by the manual model in `docs/payments.md`. The provider, webhook and mock code is deleted.
- Approval checks:
  - it is checked in the database (`require_payment_admin`);
  - it is idempotent (`already_approved`);
  - the verified amount must equal the price;
  - an admin cannot approve their own order;
  - the service role cannot call it.
- Further protections:
  - transaction references are unique per method;
  - there is one open order per student;
  - students cannot write orders or entitlements directly.

## Low and accepted limits

- **L-1: legacy stream-payment mock.** `lib/features/entitlements/presentation/payment_submission_flow.dart` and its "proof upload" UI are behind `PAYMENTS_ENABLED`, which is off by default. It never grants access. Remove it in a follow-up and never ship a build with the flag on.
- **L-2: Android auto-backup is on** (no `allowBackup` in the manifest).
  - A backup copies the app database, which holds sealed papers and a sealed session, but not the Keystore key. A restored copy therefore can't be read, and the app asks the student to sign in and re-download (tested with `FakeKeyWrapper.lost`).
  - Turning backup off would protect nothing extra, and would lose students' progress when they change phones. Left on, deliberately.
- **L-3: a rooted phone can read content while it is displayed,** or edit the local entitlement cache.
  - Editing the cache reopens only papers already downloaded while entitled.
  - New paid downloads always need the server.
  - Screenshots can't be prevented. See `docs/content-protection-offline.md`.
- **L-4: phone numbers are not verified.** By your decision (no SMS), the number is format-checked only. Treat it as contact information, not identity.
- **L-5: release signing.** The test APK was built with debug signing (`-Pallow-debug-signing=true`). Play needs your upload key and Play App Signing. Never commit the key.

## Threats checked

| # | Threat | Result | Evidence |
|---|---|---|---|
| 1 | Anonymous or unpaid download of paid content | Refused server-side; bucket private; 60 s signed redirect after the check | `lifetime-unlock.test.ts`, `access.sql` |
| 2 | Direct API or Storage access | All four buckets private; tables RLS; paid packs only via `/api/papers/.../download` | `access.sql`, earlier bucket check |
| 3 | Local app manipulation | Hiding a button is not the guard; the launcher gate, the server check, and seals per install | `paper_lock_test.dart`; L-3 |
| 4 | Forged entitlements | No write grant for any role; only `approve_payment` and `revoke_payment` | `access.sql` |
| 5 | Cross-user access | Orders, entitlements and phones are row-scoped; orders by id return 404 to others | `access.sql`, `lifetime-unlock.test.ts` |
| 6 | Students gaining staff roles | Students have no profile; staff-only layout; studio login is password-only and students have no password | H-1 |
| 7 | Sign-up trigger privileges | `pending`; `security definer` with `search_path` set; execute revoked | H-1 |
| 8 | Unauthorized studio mutations | Server actions assert writable mode; admin functions check the role in the database | `read-only-mode.test.ts`, `access.sql` |
| 9 | Previews reaching production data | Read-only in code; open URLs remain | H-2 |
| 10 | Replayed approvals | Idempotent; unique transaction reference; state checks | `access.sql` |
| 11 | Forged transaction references | Can be entered, but grant nothing; a person must find the transfer in the statement; duplicates are refused | `docs/payments.md` |
| 12 | Personal data in logs or APIs | Server logs carry pack ids and job ids only. Rate limits key on HMAC email pseudonyms. The student order view has no admin note, approver or payer name. The audit log has no payer name. Emails and phones are visible to administrators only. | code review, `lifetime-unlock.test.ts` |
| 13 | Key loss | Distinguishes "Keystore unavailable" from "key lost"; lost key leads to sign-in and re-download, never a crash | `content_protection` tests |
| 14 | Pack compatibility | `minimum_app_version` checked; checksum rule unchanged; existing packs still open (sealed at launch) | pack tests |
| 15 | Exposure of scans or secrets | No secrets tracked; scan removed from history on 22 December; GitHub's cached copies are pending a Support purge | C-1 |

## What is verified where

| Item | Implemented | Tested locally | Tested against a real environment | Unverified |
|---|---|---|---|---|
| DB schema, RLS, payment functions, role guard | yes | yes (throwaway Postgres) | no | behaviour on real Supabase (`auth.role()`, PostgREST role switching) |
| Studio handlers and routes | yes | yes (unit tests with fakes) | no | real Supabase RPC wiring |
| Studio payment-review page | yes | typecheck, lint, build | no | rendering and use in a browser |
| App manual flow and phone sign-in | yes | yes (widget and unit tests) | no | on a physical phone against a real server |
| Sealing every paper on the phone | yes (earlier) | yes | APK installed on TECNO KJ7; progress kept and papers opened | that data is sealed on the device (release build has no storage access) |
