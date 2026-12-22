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

## 2. Proposed delivery architecture (P1, not implemented)

Implementing this changes the endpoint every installed app uses, so it's a design to review first.

```
App ──GET /api/published-papers──▶ catalog: metadata only
                                    download_url = https://<studio>/api/papers/<pack_id>/<version>/download
App ──GET …/download  (X-Install-Id: <anonymous install uuid>, optional)──▶ Studio
        1. rate limit: per IP and per install id (Postgres counter, see §3)
        2. log: pack, version, hashed IP, install id, user agent, result
        3. 302 → Supabase signed URL valid for 60 s
App ──(follows redirect)──▶ Supabase Storage ──▶ ZIP + content-pack.sig (P1b)
```

- **Old apps:** they read `download_url` from the catalog and GET it. They now get a 302, follow it, and download exactly as before. They don't send `X-Install-Id`, so only the IP limit applies to them.
- **New apps:**
  - send the anonymous install id the app already generates (Decision 032: a random UUID, not tied to the device or the person);
  - fetch the catalog again if a download fails with 403/410, in case a link has gone stale.
- **The catalog without links** stops handing out 52 working URLs per request. A scraper now has to hit the download endpoint 52 times, inside the limits, leaving a log entry each time.

### Limits (starting values, tune from the logs)

| Key | Limit | Why |
|---|---|---|
| Per install id | 80 downloads per 24 h | The whole catalog is 52 papers. A student re-downloading everything after a reset still fits. |
| Per IP | 300 per 24 h, bursts of 30 per minute | School and campus networks put many students behind one IP (NAT). |
| Per IP, no install id | 150 per 24 h | Old apps and scripts. |
| Over the limit | `429` with `Retry-After` | The app already shows a retry state. Papers already downloaded keep working offline. |

The limits never touch offline use: opening downloaded papers makes no network request.

### Logging and privacy

- Store `sha256(ip + daily salt)`, never the raw IP. Keep logs for 30 days.
- The install id is already anonymous.
- **Privacy policy and Play Data safety:** you'll need to disclose security processing of IP addresses and the install identifier. Update both before turning this on.

## 3. Rate-limit store: options and cost

| Option | How | Cost | Verdict |
|---|---|---|---|
| **Supabase table + SQL function** | `download_events` table; a `security definer` function counts in a time window and inserts; only the service role may call it | Free; rows are tiny (about 100 B), 30-day retention | **Recommended**: no new vendor, auditable |
| Vercel Firewall rate-limit rule | Rule on `/api/papers/*` | Depends on plan; check before relying on it | Good extra layer against floods, when available |
| Upstash Redis | `@upstash/ratelimit` | Free tier about 10k commands/day; then about $0.20 per 100k | Only if the Postgres approach shows latency problems |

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
