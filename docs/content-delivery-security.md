# Content delivery security

How a paper gets from Supabase to a student's phone, what that exposes, and how to tighten it without breaking installed apps or offline use. Facts checked on 22 December 2026; proposals are marked as such.

## 1. The path today (verified)

```
App ──GET /api/published-papers──▶ Studio API (Vercel, public, no auth)
                                     │ service role: reads every published_papers row,
                                     │ signs a Storage URL for each (valid 3600 s)
App ◀── 52 papers + download_url ────┘  Cache-Control: public, max-age=60
App ──GET download_url──▶ Supabase Storage (private bucket, signed token in the query)
App ◀── ZIP (content-pack.json) ──┘
App: checksum recomputed → validator → one database transaction → plaintext SQLite
```

| Question | Answer (verified 22 Dec) |
|---|---|
| Is the bucket public? | **No.** `published-papers` is private. `/storage/v1/object/public/…` returns 400. |
| Can objects be listed? | **No.** An anonymous list call returns `[]`. |
| Can direct URLs be shared indefinitely? | **No, for an hour.** Signed URLs expire after 3600 s, but anyone can get fresh ones from the API at any time. |
| Is full question content exposed through a public API? | **Yes, indirectly.** The catalog hands every caller a working download link for every paper. |
| Can someone automate downloading all 52 papers? | **Yes:** one GET plus 52 GETs, 5.7 MB, 4,098 questions with answers and explanations. |
| Is there rate limiting? | **No**, in the code or (as far as can be seen) at Vercel. |
| Are downloads logged? | **Barely.** Vercel's request logs (short retention, no install id) and Supabase Storage's own logs. Nothing ties a download to an install, and nothing is kept. |
| Is the backend's authorisation meaningful? | **It protects writes and drafts, not published content.** For published papers the API is a public proxy: it holds the service role and signs URLs for anyone. |
| Is content authenticated? | **Integrity only.** The SHA-256 checksum detects corruption; anyone can recompute it. Authenticity rests on HTTPS to `euee-prep-ajd8.vercel.app` and Supabase. |
| Does the APK contain content or secrets? | **No.** Only the public API base URL (`--dart-define`). |

The app follows HTTP redirects on downloads: it uses `dart:io` `HttpClient`, which follows up to 5 redirects for GET by default. It reads `content-pack.json` from the ZIP **by name** and ignores any other entry. Both facts let the changes below stay compatible with installs already on phones.

## 2. Controlled download endpoint (implemented behind a switch, off in production)

Code, tests and an unapplied migration are on local `master` (2026-12-22).
**Production behaves exactly as before** until all three of these happen:
the code is deployed, migration `20261222000003_download_events.sql` is
applied, and `CATALOG_DOWNLOAD_MODE=controlled` is set in Vercel's
**Production** environment.

```
App ──GET /api/published-papers──▶ catalog: metadata only
                                    download_url = https://<studio>/api/papers/<pack_id>/<version>/download
App ──GET …/download  (X-Install-Id: <anonymous install uuid>, new apps only)──▶ Studio
        0. preview / read-only deployment → 403 (never serves, never logs)
        1. bad id or version → 400; unknown paper → 404 (nothing logged)
        2. record_paper_download(): limits per network and per install, logs pseudonyms
        3. over a limit → 429 + Retry-After
        4. 302 → Supabase signed URL valid for 60 s
App ──(follows redirect)──▶ Supabase Storage ──▶ ZIP
```

| Piece | File |
|---|---|
| Logic (no Next.js, fully tested) | [content-studio/lib/paper-download.ts](../content-studio/lib/paper-download.ts) |
| Route | [content-studio/app/api/papers/[packId]/[version]/download/route.ts](../content-studio/app/api/papers/%5BpackId%5D/%5Bversion%5D/download/route.ts) |
| Catalog switch | [content-studio/app/api/published-papers/route.ts](../content-studio/app/api/published-papers/route.ts) (`CATALOG_DOWNLOAD_MODE`) |
| Log table and limiter | [20261222000003_download_events.sql](../content-studio/supabase/migrations/20261222000003_download_events.sql) |
| App: install id header, 429 message | `network_client.dart`, `paper_download_service.dart`, `paper_download_controller.dart` |

**Tested:**

- **Studio:** 17 handler tests in `tests/paper-download.test.ts`, plus a
  source check that every database call comes after the read-only gate
  (`tests/read-only-mode.test.ts`).
- **Database:** 16 checks in `supabase/tests/access.sql`. They cover:
  - access: who may call the limiter and read the log;
  - every limit;
  - the school-network case;
  - old apps;
  - refusals logged at most once a minute.
- **App:** a real `HttpClient` follows the 302 and sends the header
  (`io_network_client_test.dart`). The install id goes only to `/api/papers/`
  and never to Storage. A broken id store never blocks a download. 429 maps
  to its own message (`paper_download_service_test.dart`).

**Not tested:** a live run against Vercel and Supabase. That happens in the
review-branch step, then once in production after the switch is turned on.

### Compatibility

- **Installed apps** read `download_url` from the catalog and GET it. They now
  get a 302, follow it (proven with the real client), and download as before.
  They send no install id, so only the network limit applies to them.
- **New apps** send the anonymous install id (Decision 032). Only the studio
  sees it, and it stores only a keyed hash. On a 429 they show *"Many
  downloads from your network right now. Try again in a few minutes."* and do
  not retry straight away. "Download all" stops at the first failure.
- **Links no longer expire.** The catalog link is stable; only the 60-second
  redirect target expires. That removes today's "list open for over an hour"
  failure.
- **Offline use is untouched.** Opening a downloaded paper makes no request.

### Limits (starting values, change in `DOWNLOAD_LIMITS`)

| Key | Limit | Why |
|---|---|---|
| Per network (public IP), allowed downloads | 600 per hour | A school class shares one IP. 40 students each fetching their stream's ~26 papers is about 1,040, so a full class gets most of it in the first hour and the rest in the next. Watch the logs and raise this if schools hit it. |
| Per install | 60 per hour, 200 per day | One student downloading the whole catalog (52) twice still fits. |
| Over a limit | `429`, `Retry-After` 600 s (3,600 s for the daily limit) | Downloaded papers keep working offline. |
| Limiter database error | **Serve the download anyway** and write a warning to the Vercel log | A logging outage must not stop students. This is a deliberate gap. |

Only allowed downloads count, so retrying while blocked does not extend the
block.

### Logging and privacy

- The log stores, per download: time, pack, version, an HMAC of the IP, an
  HMAC of the install id (when sent), allowed or refused, and the reason. It
  stores **no raw IP, no install id and no user agent**.
- The HMAC key is `DOWNLOAD_LOG_SECRET` (falls back to the service key). It
  never leaves the server, so the hashes cannot be reversed by trying all IPv4
  addresses.
- Retention: 90 days. The delete query is at the end of the migration. Run it
  monthly until it is scheduled.
- Size: about 150 bytes a row. 10,000 downloads a day is about 135 MB over 90
  days, inside Supabase's free 500 MB but worth watching.
- **Privacy policy and Play Data safety:** disclose security processing of
  IP addresses and the install identifier before switching on.

### What it does and does not stop (bypass analysis)

| Attack | Effect of the endpoint | Honest verdict |
|---|---|---|
| One script fetches the catalog, then all 52 papers once | 52 requests, well under every limit | **Not stopped.** The whole bank is 52 small files. The change is that the copy now leaves 52 log rows with one network hash in a few seconds, which is evidence and a signal. |
| Bulk scraping over and over, or mirroring every version as it is published | Hits the network limit, then 429s | Slowed, and visible in the log |
| Rotating IPs (mobile data, VPN, cloud hosts) | Each IP gets its own allowance | **Bypassed.** Cloud ranges could be blocked later with a Vercel Firewall rule. |
| Faking or rotating `X-Install-Id` | Per-install limits stop applying; the network limit still applies | Bypassed for the install limits. Only device attestation (Play Integrity, P2) would close this. |
| Leaving out `X-Install-Id` (looking like an old app) | Network limit only | Same as above |
| Spoofing `X-Forwarded-For` | Vercel overwrites it with the real client IP | Not possible on Vercel. Do not deploy elsewhere without revisiting `clientIp`. |
| Sharing a redirect URL | It expires after 60 s | Closed |
| Calling the limiter or reading the log directly | Revoked from `anon` and `authenticated`; only the service role | Closed (tested) |
| Using a preview deployment to fetch papers | Previews refuse with 403 before any lookup | Closed (tested) |
| A school with 200 phones behind one IP | Could hit 600 an hour in a mass first sync | Possible false positive. The 429 message tells students to try again in a few minutes. Watch `reason = 'network_hour'` rows in the first weeks. |
| Reading packs from a rooted phone | Out of scope | Not stoppable by any delivery design |

**Bottom line:** this does not make copying the bank impossible. Nothing
server-side can, while the app works without accounts. It removes the
one-request bulk link list, makes every download attributable and limited,
and gives the evidence needed for a takedown. Pair it with provenance
([content-provenance.md](content-provenance.md)).

### Migration plan (each step needs founder approval)

1. **Merge and deploy the code** with the switch unset. Nothing changes for
   students: the catalog still returns signed URLs. Nothing links to the new
   route yet. If someone calls it directly, it works, but without limits or a
   log entry: the limiter function does not exist yet, so it fails open (with
   a warning in the Vercel log). That is no more exposure than the catalog's
   signed URLs today. Keep the gap short by doing step 2 the same day.
2. **Apply `20261222000003_download_events.sql`** in the Supabase SQL editor.
   It is additive: a new table and function, no change to existing objects.
   Then verify:
   ```sql
   select has_function_privilege('anon', 'public.record_paper_download(text,text,text,text,integer,integer,integer)', 'execute');      -- false
   select has_function_privilege('service_role', 'public.record_paper_download(text,text,text,text,integer,integer,integer)', 'execute'); -- true
   select count(*) from public.download_events;  -- 0
   ```
3. **Add `DOWNLOAD_LOG_SECRET`** (a long random value) to Vercel's
   **Production** environment only.
4. **Try the endpoint before switching the catalog.** From any machine:
   `curl -sI https://<studio>/api/papers/biology-2017-natural_science/1.0.0/download`
   should give `302` with a `location` on the Supabase domain, and one row
   should appear in `download_events`.
5. **Turn it on:** set `CATALOG_DOWNLOAD_MODE=controlled` in Production and
   redeploy. Check that `/api/published-papers` returns `download_url` values
   on the studio domain. Download one paper in the installed app (old build)
   and one in a new build.
6. **Watch for a week:** count 429s by reason, and look at the busiest
   networks.
   ```sql
   select reason, count(*) from public.download_events where not allowed group by 1;
   select client_hash, count(*) from public.download_events
     where at > now() - interval '1 day' group by 1 order by 2 desc limit 10;
   ```

### Rollback

| Problem | Action | Effect |
|---|---|---|
| Students cannot download, or 429s from schools | Remove `CATALOG_DOWNLOAD_MODE` (or set it to `signed`) and redeploy | Catalog goes back to signed URLs within a minute (60 s cache). Links already handed out keep working, because the route stays up. |
| The limiter misbehaves | Same as above; the table can stay | No data loss |
| Need to remove the migration | `drop function public.record_paper_download(text,text,text,text,integer,integer,integer); drop table public.download_events;` | Only after the switch is off. Loses the download log only. |

Nothing in this plan touches `published_papers`, the bucket, its visibility,
pack ids, pack contents or anything on students' phones.

## Fast downloads (Cloudflare R2, Decision 063)

R2 charges nothing for downloads, so files served from it do not use Supabase's monthly transfer. Supabase stays the only original.

| What goes wrong | What the student gets |
|---|---|
| The file is not on R2 yet, or is the wrong size there | The Supabase link at once. The server then copies the file to R2 |
| A copy to R2 fails half way | Nothing changes: R2 stores a file whole, matching its SHA-256, or not at all. The next download tries again |
| R2 is slow, down or refuses the key | The Supabase link after at most 0.8 seconds. Then R2 is left alone for a minute, so the next students do not wait |
| R2 fails after the link was handed out | The app asks once more with `X-Download-Source: backup` and gets the Supabase link |
| Supabase Storage is down | Files R2 confirmed keep working while the database answers |

Publishing knows nothing about R2, so it cannot fail because of it. Access, limits and the log are checked before any link is made, exactly as before. Links last 60 seconds.

**Setting it up:** create a private R2 bucket and an API token with Object Read & Write on that bucket only. Set `R2_ACCOUNT_ID`, `R2_BUCKET`, `R2_ACCESS_KEY_ID` and `R2_SECRET_ACCESS_KEY` on Vercel production. **Switching it off:** remove `R2_BUCKET` and redeploy.

The two lists (`/api/published-papers` and `/api/notes`) are kept by Vercel for five minutes, so opening the app reads nothing from the database. A new or hidden paper can take a few minutes to show. A hidden paper's download is refused at once.

## 3. Rate-limit store: options and cost

| Option | How | Cost | Verdict |
|---|---|---|---|
| **Supabase table + SQL function** (built) | `download_events` + `record_paper_download`, service role only | Free on the current plan; about 135 MB at 10k downloads a day with 90-day retention | **Chosen**: no new vendor, auditable, tested |
| Vercel Firewall rule on `/api/papers/*` | Platform-level, before the function runs | Custom rules are on paid plans; check before relying on it | Later, against floods and cloud IP ranges |
| Upstash Redis | `@upstash/ratelimit` | Free tier about 10k commands a day; then about $0.20 per 100k | Only if Postgres latency becomes a problem |

## 4. Content authenticity (P1b, not implemented)

- **Sign packs at publish time** with an Ed25519 key. The private key lives in the **production-only** Vercel environment (the read-only mode already stops previews from publishing). The signature covers the pack's `checksum` plus `pack_id` and `pack_version`.
- **Ship the signature** as an extra ZIP entry, `content-pack.sig`, and in a new catalog column. Old apps ignore both. The 52 packs already published get their signature through the catalog column only, so their ZIPs are never rewritten.
- **New app builds:** embed the public key and verify on import.
  - **Phase 1:** log a failure and still accept the pack (so packs published before signing keep working).
  - **Phase 2:** refuse unsigned or badly signed packs, once every published pack has been re-signed.
- **What it buys:** a stolen admin session or a compromised Supabase account can't push altered content to students without the signing key. It does **not** stop copying.

## 5. Content on the phone (evaluated, not implemented)

| Question | Answer |
|---|---|
| Where is it stored? | `getApplicationDocumentsDirectory()/euee_prep.sqlite`, i.e. `/data/data/com.sahelyon.eueeprep/app_flutter/`. App-private. |
| Can other apps read it? | No, without root. |
| Can Android backup include it? | Yes. `allowBackup` is at its default, so Google Drive auto-backup includes it (the student's own Drive). On Android 7–11, `adb backup` can copy it out over USB without root. Android 12+ blocks this for apps targeting API 31+ (this app targets 36). |
| Can it be copied through exports or debugging? | Release builds aren't debuggable, so `run-as` doesn't work. Root, emulators, and backup on old Android do work. |
| Is it plaintext? | Yes: prompts, choices, answers and explanations in SQLite. |
| Is it integrity-checked? | At import (checksum and validator), not at rest. |

### Should local content be encrypted?

| Option | Protects against | Doesn't protect against | Costs |
|---|---|---|---|
| Turn off `allowBackup` | `adb backup` on Android 7–11 | Root, emulators | Students lose progress when restoring to a new phone |
| Back up progress but exclude content (`dataExtractionRules`) | Content leaving in a backup | Root | Needs progress split from content into its own file: a database migration |
| SQLCipher or field encryption with an Android Keystore key | Copying the database file | Runtime hooking, screenshots | A new database dependency and migration; about 5–15% slower reads on cheap phones; Keystore keys don't survive a restore, so content must be re-downloaded after one; recovery paths to test |

**Recommendation:** none of these before launch. The public API (§1) is a far easier route than any of them, so local hardening only becomes worthwhile after P1. Then do it in this order: split progress from content, exclude content from backup, and only later consider Keystore-backed encryption. No change can be allowed to make an already-downloaded paper need the internet to open.

## 6. Play Integrity (evaluated, P2)

| Factor | Assessment |
|---|---|
| What it proves | The request comes from the genuine app, installed from Play, on a device that passes Google's checks |
| Cost | The Standard request is free up to 10,000 calls/day (verify the current quota). It needs a Google Cloud project and server-side verification. |
| Students it would hurt | Sideloaded APKs (all current testers); phones without Google Play services (some Huawei and other phones sold locally); very old or uncertified devices; flaky connections, because it adds a round trip to Google per verdict |
| Account-free? | Yes: no user account is involved |
| Offline? | Only needed for downloads, which are online anyway |

**Recommendation:** never use it as a hard gate.
- At P2, request a verdict with each download.
- Give installs that pass a **higher** rate limit.
- Give installs that fail or can't attest the normal limits.
- Log verdicts, and look at what share of real students fail before making any rule stricter.

## 7. Compatibility guarantees

| Must not happen | How the design avoids it |
|---|---|
| Existing download URLs break | Current signed URLs expire within an hour anyway; apps always get fresh links from the catalog. The new `download_url` redirects, and old apps follow redirects. |
| Downloaded papers stop opening | Nothing above touches stored content or makes opening a paper go online |
| Pack ids change | No change to ids (see content-versioning.md) |
| Pack format breaks | The signature is an extra ZIP entry; the importer reads `content-pack.json` by name |
| **A new field in `content-pack.json` breaks every installed app** | **Hard rule.** The app's checksum (`ContentChecksum.compute`) is rebuilt from the typed model, i.e. only the fields this app version knows, while the studio hashes every field it writes. Any new field, at any level, makes old apps compute a different checksum and reject the pack. New data (signatures, notices, watermarks) goes in **separate ZIP entries**, or in the catalog row. A pack field may only be added together with a minimum_app_version bump, and only once old versions no longer matter. |
| Existing content deleted | No proposal deletes rows or objects |
| Bucket visibility changes | It stays private; nothing proposes making it public |
