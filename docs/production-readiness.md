# Production readiness — EUEE Prep 1.0.0

State on 22 December 2026 (`master`, local commits not yet pushed). **EUEE Prep is not production-ready yet.** The code is a release candidate. A signed bundle, a Play listing and a few dashboard settings are still missing, and only the founder can do them.

Legend:
- **Verified**: shown working by a test run, a build or a device check named here.
- **Implemented, not verified**: in the code, but not yet exercised where it matters (a real deployment, a signed build, a device).
- **Blocked**: waiting on an account, a key or a dashboard setting.
- **Not ready**: work still to do.

## Release configuration

| Item | State |
|---|---|
| Package `com.sahelyon.eueeprep`, version `1.0.0+1` | Verified |
| compileSdk 36 / targetSdk 36 / minSdk 24 | Verified (Flutter 3.47.6 defaults, matches Play's API 36 rule) |
| Release builds refuse to sign with the debug key | Verified (a build without a key fails) |
| Signed AAB with the upload key | **Blocked**: the founder creates the key ([release-process.md](release-process.md)) |
| versionCode raised per upload | Implemented, not verified (`--build-number`; CI uses the run number) |
| One permission (INTERNET); cleartext off in release | Implemented, not verified on a device |

## Security

See [security-review.md](security-review.md). The two open items for the founder are S-2 (turn off public sign-up in Supabase) and running the Supabase security advisor.

## Content

| Item | State |
|---|---|
| Pack versions bump on change; unchanged content is not re-published | Verified by tests; not yet used against live Supabase |
| Catalog serves only the newest version | Verified by tests; deploys with the next studio push |
| Pack id collisions refused | Verified by tests |
| `exam_round` column for re-sits | Not ready: the migration file is written but not applied (needs approval) |
| Validator: version format, duplicate numbers and ids, answer keys, checksum | Verified by tests |
| Published papers live today | Verified 22 Dec via the public API: 52 papers, all version 1.0.0. Natural science: 5 each of Biology, Chemistry, English, Mathematics, Physics, SAT. Social science: 4 each of English, Geography, History, Mathematics, SAT, and 2 of Economics. |

Details: [content-versioning.md](content-versioning.md).

## Offline use and data safety

| Item | State |
|---|---|
| Works with no network once papers are downloaded | Verified by tests (dashboard and paper screens read only the local database) |
| Download dropped part way installs nothing and leaves no temp file; retry works | Verified by tests |
| Temp folders left by a killed download are removed | Verified by tests |
| Failed update keeps the installed version | Verified by tests |
| Answers, mistakes, saved questions and "continue" carry over a paper update | Verified by tests |
| Exam draft (answers, flags, clock) survives leaving the app | Verified by tests |
| Database upgrade from schema 12 keeps answers | Verified by tests |
| Install over a previous build keeps data | Not verified with this build: do it on a phone before upload |

## Crash reporting — recommendation, nothing added

The app has no crash reporting. That keeps the Data safety form simple ("no data collected"), which matters for a student app. The cost is that crashes on students' phones go unseen. The options:

| Option | What changes for privacy | Recommendation |
|---|---|---|
| **Play Console Android vitals** | Nothing. Google already collects these for every Play app, and nothing is added to the app. | **Use from day one.** It covers Android-level crashes and ANRs. It doesn't show Dart exceptions that the app catches. |
| Firebase Crashlytics | Adds the Firebase SDK, a device install id and crash stack traces sent to Google. The Data safety form must declare "crash logs" and "diagnostics". | Revisit after launch if vitals aren't enough. |
| Sentry (hosted) | Same declarations, data goes to a third party, and the free tier has quotas. | Not recommended now. |

**Recommendation:** launch with Android vitals only. Decide on Crashlytics after the first month of real use. Adding it means updating the privacy policy and the Data safety form first, so it needs the founder's approval.

## Testing

Run on 22 December 2026:

| Command | Result |
|---|---|
| `flutter test` (3 shards: `--total-shards 3 --shard-index 0..2`) | 283 passed, 0 failed (93 + 97 + 93), re-run after the content audit |
| `flutter analyze` | 0 errors, 0 warnings, 14 style notes |
| `cd content-studio && npm test` | 254 passed, 0 failed (includes the publish flow and read-only preview tests) |
| `cd content-studio && npm run test:db` | 42 database access checks passed over all 31 migrations (throwaway local PostgreSQL) |
| `npm run typecheck` | Clean |
| `npm run build` | Succeeds. A local production server sends every security header and the report-only CSP. |
| Access tests on a local copy of the schema | See security-review.md: one hole found (S-11), fixed in an unapplied migration |
| `npm run lint` | Clean (S-9 fixed) |
| `flutter build apk --release` without a key | Fails on purpose: "Release signing is not configured" |
| `flutter build apk --release -Pallow-debug-signing=true` | Builds (24.6 MB, arm64). Not installed on a phone: none was connected. |
| Signed `flutter build appbundle` | Not run: there is no upload key yet |

## Content protection

See [content-security-audit.md](content-security-audit.md), [content-protection-architecture.md](content-protection-architecture.md), [content-delivery-security.md](content-delivery-security.md) and [content-protection-roadmap.md](content-protection-roadmap.md). Today the whole published bank can be downloaded anonymously in seconds (C-2). That is planned for P1, before a public Play launch.

## Pre-deployment review

See [deployment-plan.md](deployment-plan.md) for the push and preview sequence, and [security-review.md](security-review.md) for S-11 to S-15, found on 22 December.

## Founder actions before upload

1. Create the upload key and add it locally and to GitHub secrets ([release-process.md](release-process.md)).
2. Create the Play Console app and turn on Play App Signing.
3. In Supabase, turn off public sign-up (S-2) and run Advisors → Security.
4. Approve pushing the local commits, so Vercel deploys the studio changes (versioning, newest-only catalog, headers).
5. Decide whether to apply the `exam_round` migration. It isn't needed until a re-sit paper is entered.
