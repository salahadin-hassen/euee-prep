# Security review — release candidate

Reviewed on 22 December 2026 against `master`. Covers the Android app, Content Studio (Next.js on Vercel) and the Supabase project the studio uses.

Status values:
- **Fixed (verified)**: changed in code and checked by a build or test.
- **Fixed (not verified)**: changed in code, but no build or deployment has exercised it yet.
- **Open, founder action**: needs someone with Supabase, Vercel or Play Console access.
- **Accepted**: a known risk with a written reason.

## Findings

| # | Severity | Area | Finding | Status |
|---|---|---|---|---|
| S-1 | High | Android | Release builds silently fell back to the **debug** signing key when `key.properties` was missing. A debug-signed build can't be uploaded to Play, and it can't be updated later by a properly signed one. | **Fixed (verified).** `android/app/build.gradle.kts` now fails any release build that has no upload key, with instructions in the error. Debug signing for a phone test build needs `-Pallow-debug-signing=true`. Checked: `flutter build apk --release` without a key fails with "Release signing is not configured". |
| S-2 | Medium | Supabase | Public sign-up is on, and migration `20260916000000_default_reviewer_role.sql` gives every new account the `reviewer` role. A reviewer can only read questions assigned to them (`can_review_question`), so no content leaks. Anyone can still create accounts and appear in the admin's reviewer list. | **Open, founder action.** In Supabase Dashboard → Authentication → Sign In / Providers, turn off "Allow new users to sign up" and invite reviewers by email instead. Optionally, a follow-up migration that gives new accounts no role until an admin grants one. Not written, as it changes how reviewers are onboarded. |
| S-3 | Medium | Studio | Re-publishing overwrote the live ZIP under the same version, so phones that already had the paper never got corrections, and the catalog's version could disagree with the installed content. | **Fixed (verified by tests).** See [content-versioning.md](content-versioning.md). Not yet exercised against the real Supabase project. |
| S-4 | Medium | Studio | Two projects with the same subject, year and stream would publish under one pack id and replace each other on phones. | **Fixed (verified by tests).** Publish refuses a colliding paper. An optional `exam_round` migration is written but **not applied**. |
| S-5 | Low | Studio | No security headers were sent. | **Fixed (not verified).** `next.config.ts` sends X-Frame-Options DENY, nosniff, Referrer-Policy, HSTS and Permissions-Policy. Check the headers on the next Vercel preview deployment. |
| S-6 | Low | Studio | No Content-Security-Policy. | **Open, engineering.** A policy must allow the bundled PDF worker, Supabase and inline styles from Next.js. Write it in report-only mode first, watch a preview, then enforce it. |
| S-7 | Low | Android | API 24–27 phones allow plain HTTP by default. | **Fixed (not verified on a device).** `android:usesCleartextTraffic="false"` in release; debug keeps HTTP for local studios. |
| S-8 | Low | Studio API | `/api/published-papers` has no rate limit. It returns at most one row per published paper, and signed URLs expire after an hour. | **Accepted for launch.** It's cheap to serve and cached for 60 s. Revisit if Vercel usage spikes. Vercel's firewall rules can rate-limit without code. |
| S-9 | Low | Studio | Lint errors: `setState` inside an effect in `invite-form.tsx` and `revoke-button.tsx`. They work, but the pattern can cause an extra render. | **Open, engineering.** Not a security risk. Left alone because the studio has no UI tests to catch a regression. |
| S-10 | Info | Android | `allowBackup` is at its default (on). Backups hold progress and settings only. There are no accounts or tokens on the phone. | **Accepted.** Restoring progress on a new phone helps students. |

## What was checked and found fine

- **Secrets in the repository.** Only `content-studio/.env.example` is tracked, and it holds placeholders. A scan of the git history found placeholder strings only (such as `server-only-service-role-key`). The app ships no Supabase key of any kind.
- **Service role key.** Used only on the server, in `content-studio/lib/supabase/service.ts`, by the published-papers API and the worker route. It is never sent to the browser or the app.
- **Database access.** `published_papers` is admin-only under RLS, and `anon` has no grants. The `published-papers` storage bucket is private, with admin-only policies. Students get papers through the API, which signs URLs valid for 3600 s.
- **Publishing.** Only `owner` and `admin` roles can publish (checked server-side in the publish action).
- **The app.**
  - One permission: INTERNET.
  - No `print` or `debugPrint` calls, and no hard-coded `http://` or localhost URLs.
  - Every downloaded pack is checked twice: its checksum is recomputed and must match, and the full validator runs before anything is written.
  - Imports run in a single transaction.
- **Student data.** All of it stays on the phone. The app has no analytics and no crash reporting, and there are no accounts.
- **CI.** `.github/workflows/app.yml` writes the upload key from GitHub secrets at build time and doesn't print it.

## Not checked

- Live Supabase settings: auth providers, email templates, leaked-password protection, and the advisor report. They need dashboard access. Run Dashboard → Advisors → Security and fix anything marked error.
- Vercel project settings: who has access, environment variable scopes, deployment protection.
- A penetration test of the studio.
