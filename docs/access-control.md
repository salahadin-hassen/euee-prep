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
POST /api/account/code    {email}         → emails a one-time code (students only; staff get the same answer and no email)
POST /api/account/verify  {email, code}   → access token, refresh token, user id
POST /api/account/refresh {refresh_token} → new tokens (the refresh token rotates)
GET  /api/me/entitlements  (Bearer)       → what this account owns
GET  /api/purchases/product               → price (null until set), available, test_mode
POST /api/purchases {idempotency_key} (Bearer) → order + checkout instructions
GET  /api/purchases/{orderId} (Bearer)    → order status
POST /api/payments/webhook/{provider}     → verified provider event → apply_payment_event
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
- Written only by the security-definer functions `apply_payment_event` (grant on a verified `completed` event, revoke on `refunded` or `revoked` unless another completed order exists) and `revoke_entitlement` (manual, reason required). No client role and not even `service_role` can write the table directly.
- Every change is audited through `content_audit_write` (`entitlement.granted`, `entitlement.changed`, `purchase_order.<status>`, `paper_tier.<op>`).
- The app caches the server's answer in `account_entitlements`, replaced wholesale on every successful sync and cleared on sign-out or when another account signs in.

## Schema and migrations

- **Server:** `content-studio/supabase/migrations/20261223000000_lifetime_unlock.sql` (not applied). It adds `paper_access_tiers`, `products` (seeded `all_papers_lifetime` with no price), `payment_providers` (seeded `mock`, disabled), `purchase_orders`, `payment_events`, `user_entitlements`, `rate_limit_events`, and the functions `paper_tier`, `has_entitlement`, `create_purchase_order`, `apply_payment_event`, `revoke_entitlement`, `account_kind` and `rate_limit_take`. It also changes `handle_new_user` so student accounts get no studio profile. Tested by `npm run test:db` (throwaway Postgres, `supabase/tests/access.sql`).
- **Trial list:** `content-studio/supabase/seed/trial_papers.sql`. This is a recommendation, not a migration. Apply it only once the list is approved.
- **App:** Drift schema 13 → 14 adds `pack_access_tiers`, `account_sessions`, `account_entitlements` and `device_keys`. The migration only creates tables; existing rows are untouched.

## Trial allocation (recommended, needs approval)

One complete, representative paper per subject per stream: the 2016 paper, 12 of the 52 published papers.

- 2016 is complete in every subject. Some other years have known gaps: 2014 physics has only 32 questions; 2014 chemistry starts at Q7; 2017 history has rewritten choices; the 2018 first-round papers were reconstructed by the source channel.
- English, mathematics and SAT exist in both streams, so each stream gets its own copy.
- SAT 2016 (social science) has 59 questions. Confirm this against the scan before approving.
- Every pack id in the seed was checked against the live catalog on 2026-12-22.

## Restore

Purchases belong to the account, not the phone. On a new phone, or after reinstalling:
1. Account (side menu) → enter email → enter the emailed code.
2. The app reads `/api/me/entitlements` and caches the answer.
3. Paid papers download again (the server checks the entitlement each time).

If Android restores the app's database from a Google backup, the cached entitlement comes with it. The Keystore key does not, so the stored session and the sealed papers (all of them, free and paid) cannot be read. The app then asks the student to sign in again, and re-downloading a paper reseals it with the new phone's key (see `content-protection-offline.md`).

## Configuration

| Variable | Where | Meaning |
|---|---|---|
| `PAPER_ACCESS_MODE` | Vercel | `tiered` turns tiers on: the catalog sends `access`, paid downloads need the entitlement, and links go through the controlled endpoint. Unset or anything else: every paper is open, as today. |
| `PAYMENTS_PROVIDER` | Vercel | Which adapter creates orders. Unset: buying is closed. Only `mock` exists. |
| `MOCK_PAYMENTS_SECRET` | local only | HMAC key for the mock adapter. The adapter is refused when `VERCEL_ENV=production`. |
| `DOWNLOAD_LOG_SECRET` | Vercel | Already exists; also keys the email pseudonyms used by the account rate limits. |

The app needs no new build flags. It reads `access` from the catalog when present.

## Threat model

| Threat | Mitigation | Tested |
|---|---|---|
| Downloading a paid paper without paying | Server checks token and entitlement on every download; Storage bucket private; links signed after the check | DB tests, `lifetime-unlock.test.ts` |
| Forging an entitlement from the client | No client write path; RLS lets users read only their own rows; writes only via security-definer functions | `access.sql` |
| Faking a payment success in the app | The app never reports payment results; only verified provider webhooks move orders | `lifetime-unlock.test.ts`, app purchase tests |
| Replayed or duplicated webhooks | `unique(provider, provider_event_id)`; result `duplicate` | `access.sql` |
| Tampered amount or currency | The amount comes from `products` when the order is created; the event must match, else `amount_mismatch` | `access.sql` |
| Double orders from double taps | `unique(user_id, idempotency_key)`; the app keeps the key until the order settles | both suites |
| Reusing a signed link | Short expiry; per-network and per-install limits; download log | existing download tests |
| A student account gaining studio access | Students are created server-side with `account_type=student`; no profile; studio endpoints check profiles | `access.sql` |
| Email enumeration and code spam | Same answer for any email; per-email and per-network limits; limiter fails closed | `lifetime-unlock.test.ts` |
| Token leaking to Storage or redirects | Authorization sent only to the studio origin | `io_network_client_test.dart` |
| Editing the phone's database to fake the unlock | Reopens only papers already downloaded while entitled; new paid downloads still need the server. Not preventable on a rooted phone | documented limitation |
| Copying readable content off the phone | Not preventable. See `content-protection-offline.md` | documented limitation |

## Release and rollback

Release, once approved (in this order):
1. Apply the migration to production Supabase (after `npm run test:db` passes on the release branch).
2. Approve and apply the trial list.
3. Turn off public sign-up in Supabase Auth if it is still on. Students are created by the server's admin API, so they are unaffected. Make sure the email template includes the code (`{{ .Token }}`), and check the email-sending limits (the built-in Supabase sender is rate-limited and not meant for production; a custom SMTP is needed).
4. Ship the app build that reads `access`.
5. Set `PAPER_ACCESS_MODE=tiered` on Vercel production.
6. Only after a provider, price and terms are approved: build its adapter, set the price in `products`, enable the provider row, set `PAYMENTS_PROVIDER`.

Rollback: unset `PAPER_ACCESS_MODE`. Every paper is open again at once, and no app update is needed. Entitlements and orders stay in the database. Paid papers already on phones keep their sealing and still open for entitled accounts. For signed-out students they stay locked until the server stops tiering and the paper is downloaded again (it is then recorded as `open`).

## Superseded

The per-stream, install-bound manual payment flow (Decisions 012, 013, 032 and 033: `PAYMENTS_ENABLED`, `streamAccessProvider`, `PaymentSubmissionFlow`) is superseded for content access. It is still in the code, off by default, and must not be turned on; removing it and its tests is a follow-up.

## Open decisions

- Payment provider
- Price and currency
- Refund policy, and how long purchase records are kept
- The final trial list
- Account deletion process (the privacy text says "contact us")
- Production email sender (SMTP) for sign-in codes
