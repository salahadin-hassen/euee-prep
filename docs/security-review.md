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
| S-2 | Medium | Supabase | Public sign-up is on (confirmed 22 Dec from the project's public auth settings: email sign-up, confirmation required). Every new account gets the `reviewer` role from the `handle_new_user` trigger (migration `20260916000000_default_reviewer_role.sql`). The role grants nothing on its own (tested, see "Access tests"). Its one effect is to put the account in the admin's "assign reviewer" list, which shows a **display name the account chose itself**. A stranger who signs up as a real reviewer's name and gets picked by mistake can read, edit and verify that paper's questions. | **Open, founder action.** See "Sign-up: exact changes". |
| S-3 | Medium | Studio | Re-publishing overwrote the live ZIP under the same version, so phones that already had the paper never got corrections, and the catalog's version could disagree with the installed content. | **Fixed (verified by tests).** See [content-versioning.md](content-versioning.md). Not yet exercised against the real Supabase project. |
| S-4 | Medium | Studio | Two projects with the same subject, year and stream would publish under one pack id and replace each other on phones. | **Fixed (verified by tests).** Publish refuses a colliding paper. An optional `exam_round` migration is written but **not applied**. |
| S-5 | Low | Studio | No security headers were sent. | **Fixed (not verified).** `next.config.ts` sends X-Frame-Options DENY, nosniff, Referrer-Policy, HSTS and Permissions-Policy. Check the headers on the next Vercel preview deployment. |
| S-6 | Low | Studio | No Content-Security-Policy. | **Report-only, partly verified.** `lib/csp.ts` sends `Content-Security-Policy-Report-Only`, and violations are logged by `/api/csp-report` (query strings dropped, 8 KB cap). Checked on a local production build: the header is sent, the sign-in, privacy and projects pages produce no reports, and the endpoint logs a test report. Signed-in screens are not checked yet. Enforce after a preview run with no reports. |
| S-7 | Low | Android | API 24–27 phones allow plain HTTP by default. | **Fixed (not verified on a device).** `android:usesCleartextTraffic="false"` in release; debug keeps HTTP for local studios. |
| S-8 | Low | Studio API | `/api/published-papers` has no rate limit. It returns at most one row per published paper, and signed URLs expire after an hour. | **Accepted for launch.** It's cheap to serve and cached for 60 s. Revisit if Vercel usage spikes. Vercel's firewall rules can rate-limit without code. |
| S-9 | Low | Studio | Lint errors: `setState` inside an effect in `invite-form.tsx` and `revoke-button.tsx`. | **Fixed (lint and typecheck verified; not clicked through in a browser).** The resets now run in the form action after a successful submit. |
| S-11 | Medium | Supabase | `create_notification` runs with owner rights and checks nothing, so any signed-in account, including a fresh sign-up, could put any title and text into any user's studio notifications, the admin's included ("Re-enter your password at …"). It needs the target's user id: a sign-up can't read ids, but an assigned reviewer can (`projects.created_by`). Reproduced on a local copy of the schema. | **Fix written, not applied.** Migration `20261222000001_notification_sender_guard.sql` allows only notifying yourself, admins, and the service role (the worker). Tested locally: sign-up and reviewer cross-user notifications refused; self, admin-to-reviewer (`assign_reviewer`) and service-role notifications still work. Needs founder approval to apply. |
| S-12 | Medium | Vercel | Preview deployments of the `euee-prep-ajd8` project are public (no Vercel Authentication) and run against the **production** Supabase project with the service role key: an old preview URL serves the live paper catalog. Anything an admin does while signed in to a preview, publishing included, happens in production. | **Open, founder decision.** Turn on Deployment Protection for previews (Vercel → Project → Settings → Deployment Protection → Vercel Authentication, "Standard Protection"). Optionally scope the service role key to Production only, which makes previews read-only through the API instead. |
| S-13 | Low | Vercel | A second Vercel project, `euee-prep`, also builds every push of this repo. Its production URL returns HTTP 500. | **Open, founder action.** Delete it, or disconnect it from the repository, so only `euee-prep-ajd8` deploys. |
| S-14 | Info | GitHub | The repository is public (the GitHub API answers without a token). It holds code, migrations and docs. No secrets were found in it, and the source paper repositories are separate. | **Accepted: founder decision (22 December 2026) to keep it public** as a portfolio project. The one exam scan that had been committed was removed from history the same day ([git-history-cleanup.md](git-history-cleanup.md)). |
| S-15 | Info | Supabase | The API roles hold `TRUNCATE` and other table grants that row-level security doesn't cover. This is Supabase's default. The REST API can't issue `TRUNCATE`, and every table has row-level security on. | Accepted. Revoke as hygiene later. |
| S-10 | Info | Android | `allowBackup` is at its default (on). Backups hold progress and settings only. There are no accounts or tokens on the phone. | **Accepted.** Restoring progress on a new phone helps students. |

## Access tests

Run on 22 December 2026 on a throwaway local PostgreSQL 16 with all 28 applied migrations and a stand-in for Supabase's `auth` and `storage` schemas. Accounts were created through the real sign-up trigger and the paper through the real `create_project`, `create_question` and `assign_reviewer` functions. Every probe ran in a transaction that was rolled back. "No rows" means the statement ran but row-level security hid every row, so nothing changed.

| Action | Anonymous | New sign-up | Assigned reviewer | Admin |
|---|---|---|---|---|
| Read `published_papers` | Refused | No rows | No rows | Yes |
| Insert, update or delete `published_papers` | Refused | Refused / no rows | Refused / no rows | Yes |
| Read, upload, replace or delete paper ZIPs | No rows / refused | No rows / refused | No rows / refused | Yes |
| Make own account admin | Refused | No rows | No rows | (admin) |
| Read projects, questions | Refused / no rows | No rows | Assigned paper only | Yes |
| Edit or verify a question | Refused | Refused | Assigned questions only | Yes |
| Create, approve or export a paper | Refused | Refused | Refused | Yes |
| Import questions, assign reviewers | Refused | Refused | Refused | Yes |
| Upload source PDFs or question images, start extraction | Refused | Refused | Refused | (not probed) |
| Notify another user | Refused | **Allowed (S-11)** | **Allowed (S-11)** | Yes |

The same anonymous checks against **production**, read-only, with the public key the studio ships to browsers: `published_papers`, `profiles`, `projects` and `audit_events` are refused. `questions`, `review_assignments`, `notifications` and `source_documents` return no rows. The paper bucket can't be listed or downloaded without a signed URL. This matches the local results.

Publishing is checked twice: the studio action requires `owner` or `admin`, and the database policies require it again. Every worker route requires the shared secret (constant-time compare, refused when the secret is unset).

## Sign-up: exact changes

1. **Turn off sign-up.** Supabase Dashboard → project `kbzxfizxnqzwlnkscdhg` → Authentication → Sign In / Providers → turn off "Allow new users to sign up". Existing accounts keep working.
2. **Add reviewers by invitation.** Authentication → Users → Invite user. The trigger still makes them `reviewer`, and an admin assigns them in the studio as before.
3. **Check existing accounts.** Run this read-only query in the SQL editor. Look for accounts you don't recognise, especially ones with `was_invited = false`.

```sql
select
  u.email, p.display_name, p.role,
  u.created_at::date as signed_up,
  u.email_confirmed_at is not null as email_confirmed,
  u.last_sign_in_at::date as last_sign_in,
  (u.invited_at is not null) as was_invited,
  (select count(*) from public.review_assignments ra
     where ra.reviewer_id = p.id and ra.status <> 'completed') as open_assignments,
  (select count(*) from public.project_members pm where pm.user_id = p.id) as paper_memberships
from public.profiles p join auth.users u on u.id = p.id
order by u.created_at desc;
```

4. **For an account you don't recognise:** revoke its assignments in the studio, then delete the user under Authentication → Users. Deleting removes its profile, memberships and assignments; questions it verified keep their content. Do this only after checking it isn't a real reviewer.
5. **Apply the S-11 migration** once approved.

I haven't queried production accounts: that needs dashboard or database access, which I don't have and wasn't authorised to use.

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
