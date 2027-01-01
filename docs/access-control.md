# Access control: free papers and the lifetime unlock

Decision 046. Status: built on `feature/lifetime-unlock`, not deployed, migration not applied.

## The model

- **Free papers (`trial`).** A small set of complete papers. They download and open with no account and no sign-in.
- **Paid papers (`paid`).** Every other paper. One purchase of the product `all_papers_lifetime` opens all of them, including papers published later, for as long as the product is offered. There are no subscriptions and no per-paper purchases.
- **The server decides.** The catalog says which papers are free. The download endpoint refuses a paid paper unless the request carries a valid sign-in for an account that holds the entitlement. The app's lock screens only mirror this. Hiding a button protects nothing, and the server never relies on it.
- **Offline is kept.** A paper on the phone opens without a connection, whatever its tier, as long as the cached entitlement says the account has the unlock. Nothing is checked online on a schedule.

## Flow: app → server → storage

```
App                               Studio server (Vercel)                Supabase
───                               ──────────────────────                ────────
GET /api/published-papers ──────▶ reads published papers + tiers ─────▶ paper_access_tiers
  ◀── each entry: access=trial|paid, download_url = /api/papers/{id}/{v}/download

(free paper)
GET …/download  X-Install-Id ───▶ paper_tier(pack) = trial
                                  rate limit + download log ──────────▶ download_events
  ◀── 302 to a signed Storage URL (short expiry) ─────────────────────── private bucket

(paid paper)
GET …/download  Authorization: Bearer <access token>, X-Install-Id
                                  paper_tier = paid
                                  auth.getUser(token) → user, must be a student
                                  has_entitlement(user, all_papers_lifetime)
                                    no token  → 401 signin_required
                                    no unlock → 403 not_entitled
                                    lookup failed → 502 (fails closed)
                                  rate limit + download log
  ◀── 302 to a signed Storage URL
```

The app follows the redirect itself and sends the `Authorization` header only to the studio's own origin, never to Storage (`IoNetworkClient.downloadToFile`, same-origin check).

Sign-in and purchase:

```
POST /api/account/signup  {name, phone, password} → access token, refresh token, user id (nothing is sent to the number)
POST /api/account/signin  {phone, password}       → the same; 403 other_phone when the account is unlocked and lives on another phone
POST /api/account/refresh {refresh_token} → new tokens (the refresh token rotates)
POST /api/account/return                  → a session for the account this phone holds, no password; 404 no_account
POST /api/account/signout                 → ends that on this phone until the next sign-in
GET  /api/me/entitlements  (Bearer)       → what this account owns
GET  /api/purchases/product               → price, available, payment_methods (only when available)
POST /api/purchases {idempotency_key} (Bearer) → order: reference, amount, currency, status
GET  /api/purchases/{orderId} (Bearer)    → the student's own order
POST /api/purchases/{orderId}/submit (Bearer)  → report a transfer → status "submitted" (grants nothing)
POST /api/purchases/{orderId}/cancel (Bearer)  → cancel an unpaid order
Admin site, Payments (owner/admin, two sign-in steps) → approve, reject, revoke (database-checked); see payments.md
```

## Tiers on the phone

When a paper is downloaded, the app records the tier it had in `pack_access_tiers` (Drift schema v14). It reads that record, not the live catalog, when deciding whether a paper on the phone may open:

| Recorded tier | Opens when |
|---|---|
| none (downloaded before tiers existed) | always. Downloads that worked are never taken away |
| `open` (server not tiering) | always |
| `trial` | always |
| `paid` | the signed-in account's cached entitlement is active |

Every way into a paper's questions goes through `practice_launcher.dart`: practice, the timed exam, resuming an exam draft, results, saved questions and mistakes. Saved questions and mistakes leave out questions from locked papers.

## Entitlement model

- One row per `(user_id, product_id)` in `user_entitlements`, status `active` or `revoked`.
- Written only by the security-definer functions `approve_payment` (an administrator's decision after checking the account statement; records `granted_by`) and `revoke_payment` (reason required; revokes unless another approved order exists). Both require a signed-in owner or admin (`require_payment_admin`). No client role and not even `service_role` can write the table directly, or call these functions.
- Every change is audited through `content_audit_write` (`entitlement.granted`, `entitlement.changed`, `purchase_order.<status>`, `paper_tier.<op>`).
- The app caches the server's answer in `account_entitlements`, replaced wholesale on every successful sync and cleared on sign-out or when another account signs in.

## Schema and migrations

- **Server:** `content-studio/supabase/migrations/20261223000000_lifetime_unlock.sql` (not applied). It adds `paper_access_tiers`, `products` (seeded `all_papers_lifetime` with no price), `payment_methods` (`telebirr`, `cbe`, seeded disabled with no details), `purchase_orders`, `user_entitlements`, `student_accounts` (phone), `rate_limit_events`, and the functions listed in `payments.md` plus `paper_tier`, `has_entitlement`, `account_kind`, `set_student_phone` and `rate_limit_take`. `20261223000001_pending_role.sql` and `20261223000002_least_privilege_signup.sql` give self-signups the `pending` role instead of `reviewer`, and let only an owner change administrator roles (never the service key, never one's own role). Tested by `npm run test:db` (throwaway Postgres, `supabase/tests/access.sql`).
- **Trial list:** `content-studio/supabase/seed/trial_papers.sql`. Not a migration. Applied to production on 2026-12-27.
- **App:** Drift schema 13 → 14 adds `pack_access_tiers`, `account_sessions`, `account_entitlements` and `device_keys`. The migration only creates tables; existing rows are untouched.

## Trial allocation (Decision 060)

Four of the published papers are free, two subjects for each stream: Mathematics 2016 (both streams), Physics 2016 (natural science) and Geography 2016 (social science). Every other paper needs the unlock. The founder approved three on 2026-12-24 and Mathematics for social science on 2026-12-27.

The same three subjects have all of Grade 12 free in notes and flashcards, and their mind maps for all four grades. Every subject keeps its first unit of each grade free, and the exam guide is free as a whole.

- All four have every question, an explanation for each, and figures. The build scripts recalculate 37 of the 60 mathematics answers and 22 of the 60 physics answers.
- Geography and Mathematics for social science have no such record. No official answer key was available for any of them, so a person should check all 280 answers before launch.
- Live since 2026-12-27, together with `PAPER_ACCESS_MODE=tiered`: 55 papers, 4 free. The seed refuses to finish if any other paper is already free.

## One phone for each unlocked account (Decision 064)

- The app sends the ID Android gives it (`X-Device-Id`) with every request that involves an account. The server keeps only a hash of it, in `student_accounts.device_hash`. The hash is not keyed, so changing a server secret cannot lock buyers out.
- Without an unlock, signing in on another phone moves the account there and the first phone is signed out.
- With an unlock, another phone is refused at sign-in. Only an administrator can release the account (admin site, student page, "Release the phone"). The next phone to sign in then holds it.
- The old phone loses its session and its paid access the next time it is online. Until then, papers already on it still open. Nothing expires offline.
- The ID survives a reinstall. It changes after a factory reset, and between builds signed with different keys, so support has to release the account then.
- A modified app can lie about its ID. This stops ordinary sharing, not a determined attacker.

## Restore

Purchases belong to the account. After reinstalling on the same phone:
1. The app signs the student back in by itself (Decision 068). Only after signing out, or without internet at that moment, does the student type the number and password.
2. The app reads `/api/me/entitlements` and caches the answer.
3. Paid papers download again (the server checks the entitlement and the phone each time).

On a new phone, support releases the account first.

If Android restores the app's database from a Google backup, the cached entitlement comes with it. The Keystore key does not, so the stored session and the sealed papers (all of them, free and paid) cannot be read. On the same phone the app gets a new session by itself; on another it asks the student to sign in. Re-downloading a paper reseals it with the new phone's key (see `content-protection-offline.md`).

## Configuration

| Variable | Where | Meaning |
|---|---|---|
| `PAPER_ACCESS_MODE` | Vercel | `tiered` turns tiers on: the catalog sends `access`, paid downloads need the entitlement, and links go through the controlled endpoint. Unset or mistyped counts as `tiered`. Only the exact word `open` makes every paper free (Decision 065). |
| `DOWNLOAD_LOG_SECRET` | Vercel | Already exists; also keys the email pseudonyms used by the account rate limits. |

The app needs no new build flags. It reads `access` from the catalog when present. Payments need no variables: the price and the Telebirr and CBE details are set in the studio and stored in the database.

## Threat model

| Threat | Mitigation | Tested |
|---|---|---|
| Downloading a paid paper without paying | Server checks token and entitlement on every download; Storage bucket private; links signed after the check | DB tests, `lifetime-unlock.test.ts` |
| Forging an entitlement from the client | No client write path; RLS lets users read only their own rows; writes only via security-definer functions | `access.sql` |
| Faking a payment success in the app | A report only moves the order to `submitted`; only an administrator's `approve_payment` grants | `lifetime-unlock.test.ts`, `access.sql`, app tests |
| A student approving their own payment | Approve/reject/revoke need a signed-in owner or admin, checked in the database; an admin cannot approve their own order; the service role cannot call them | `access.sql` |
| Approving twice, or a replayed approval | `already_approved`, no second grant; one open order per student | `access.sql` |
| Reusing a transaction reference | Unique per method among submitted, under-review and approved orders | `access.sql`, `lifetime-unlock.test.ts` |
| Tampered amount or currency | The amount comes from `products` when the order is created; approval needs the verified amount to equal it | `access.sql` |
| A self-signup getting studio rights | New non-student accounts get `pending`; the studio layout admits staff roles only | `access.sql`, `authorization.test.ts` |
| A leaked service key minting an admin | The role guard refuses administrator role changes from the service role | `access.sql` |
| Double orders from double taps | `unique(user_id, idempotency_key)`; the app keeps the key until the order settles | both suites |
| Reusing a signed link | Short expiry; per-network and per-install limits; download log | existing download tests |
| A student account gaining studio access | Students are created server-side with `account_type=student`; no profile; studio endpoints check profiles | `access.sql` |
| Guessing passwords | 10 tries an hour per number and network, 50 per number, 600 per network; the same answer for an unknown number and a wrong password; limiter fails closed | `lifetime-unlock.test.ts` |
| Finding out whether a number has an account | Not hidden: sign-up has to say the number is taken. Limited per network and per phone | accepted |
| Sharing one unlock between friends | One phone per unlocked account, checked on every request; see below | `phone_sign_in.sql`, `lifetime-unlock.test.ts` |
| Token leaking to Storage or redirects | Authorization sent only to the studio origin | `io_network_client_test.dart` |
| Editing the phone's database to fake the unlock | Reopens only papers already downloaded while entitled; new paid downloads still need the server. Not preventable on a rooted phone | documented limitation |
| Copying readable content off the phone | Not preventable. See `content-protection-offline.md` | documented limitation |

## Release and rollback

Release, once approved (in this order):
1. Apply the migration to production Supabase (after `npm run test:db` passes on the release branch).
2. Approve and apply the trial list.
3. Turn off public sign-up in Supabase Auth if it is still on. Students are created by the server's admin API, so they are unaffected. The email provider must stay on: student accounts sign in through it with made-up addresses. No email or SMS is sent to students.
4. Ship the app build that reads `access`.
5. Set `PAPER_ACCESS_MODE=tiered` on Vercel production.
6. Only after the price, accounts and terms are approved: set them in the studio (Payments → Price and accounts) and enable the method. Buying opens at once; turning the method off closes it again.

Rollback: set `PAPER_ACCESS_MODE=open` and redeploy. Every paper is open again at once, and no app update is needed. Entitlements and orders stay in the database. Paid papers already on phones keep their sealing and still open for entitled accounts. For signed-out students they stay locked until the server stops tiering and the paper is downloaded again (it is then recorded as `open`).

## Superseded

The per-stream, install-bound manual payment flow (Decisions 012, 013, 032 and 033: `PAYMENTS_ENABLED`, `streamAccessProvider`, `PaymentSubmissionFlow`) is superseded for content access. It is still in the code, off by default, and must not be turned on; removing it and its tests is a follow-up.

## Open decisions

- Price and currency; Telebirr and CBE account details
- Refund policy, and how long purchase records are kept
- The final trial list
- Account deletion process (the privacy text says "contact us")
