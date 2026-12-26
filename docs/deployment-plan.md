# Deployment plan — studio release candidate

How to get the local `master` commits live without touching production until they've been looked at. Checked on 22 December 2026. Nothing in this plan has been run yet.

## What was verified

- **The push is a fast-forward.** `origin/master` has no commits that local `master` lacks (`git rev-list --left-right --count origin/master...master` → `0 N`), so a plain `git push` works, with no force and nothing on the remote overwritten.
- **Vercel builds previews for branches.** GitHub's deployment records show successful **Preview** deployments for the head of `release-prep` on both Vercel projects.
- **The two Vercel projects behave differently:**
  - `euee-prep-ajd8` is the live studio. Its previews are **public** and connected to **production** Supabase: a preview URL served the live paper catalog.
  - `euee-prep` is a second, broken project. It returns HTTP 500 in production, and its previews sit behind Vercel Authentication.
- **CI.** `.github/workflows/app.yml` runs on pushes to `master` and `release-prep`, and on pull requests. A push to a new branch name triggers no workflow until a pull request is opened.
- **No database changes deploy with the code.** Vercel doesn't run migrations. The two new migration files (`exam_round`, notification guard) do nothing until someone applies them.

## Read-only previews

Previews share production Supabase, so every deployment except production is read-only on the server. Hiding buttons plays no part in it.

### The rule (`content-studio/lib/deployment-mode.ts`)

| Deployment | Writes |
|---|---|
| `VERCEL_ENV=production` | Allowed |
| `VERCEL_ENV=production` and `STUDIO_READ_ONLY=true` | Refused (emergency switch) |
| `VERCEL_ENV=preview` or `development` | **Always refused**, whatever else is set |
| On Vercel with `VERCEL_ENV` missing or unrecognised | Refused |
| Local, not on Vercel | Refused unless `STUDIO_ALLOW_LOCAL_WRITES=true` |

Vercel sets `VERCEL_ENV` itself, so production needs no configuration. If "Automatically expose System Environment Variables" were ever turned off, production would become read-only (it fails closed); `/api/deployment-mode` shows this at once. Local development against a database now needs `STUDIO_ALLOW_LOCAL_WRITES=true` in `.env.local`.

### Where it is enforced

1. **`proxy.ts`**, before any Supabase call: in read-only mode, every request other than GET, HEAD or OPTIONS gets a 403 with `X-Studio-Read-Only: 1`. Server actions are POSTs, so they are all refused here. The one exception is `POST /api/csp-report`, which only writes a log line.
2. **Every mutating server action** (18 functions in 13 files) starts with `assertStudioWritable()`. The three read-only actions (notification list, unread count, export download) are checked to contain no write calls.
3. **Publishing** (`lib/publish-pack.ts`) returns an error before it reads anything. (Until Decision 057 removed them:) **worker routes** were refused inside `requireWorkerSecret`, before the secret is checked. **Worker dispatch** (`lib/github/dispatch.ts`) never calls GitHub.

The browser can't write to Supabase by itself: its one write, the source PDF upload, needs a one-time token that only a guarded server action issues.

### Tests

- `content-studio/tests/read-only-mode.test.ts` (61 tests):
  - Covers the mode matrix, including attempts to unlock a preview.
  - Checks that POST, PUT, PATCH and DELETE are refused on every kind of path while reads still work.
  - Checks that `proxy.ts` gates before it creates a Supabase client, and that the proxy runs on every page and API path.
  - Scans the source. **Any new server action, API route or browser write without a guard fails the build.** Removing the guard from one action made it fail, as it should.
- `content-studio/tests/publish-flow.test.ts`: publishing from a preview, from Vercel development, from Vercel with the environment missing, from production with the emergency switch on, and from a local run all return an error and make **no Supabase call at all**. The catalog and stored ZIPs stay byte-for-byte unchanged. The same publish on production works.
- `content-studio/lib/github/dispatch.test.ts`: a preview never calls GitHub.
- Runtime check of one local production build, run twice (22 Dec), against a fake Supabase address:
  - **As `VERCEL_ENV=preview`:** a server action POST and a worker POST with the right secret both got 403.
  - **As `VERCEL_ENV=production`:** the same requests went through to sign-in and to request validation.

### Checking a deployment

```bash
curl -s https://<deployment>/api/deployment-mode
# preview:    {"writable":false,"environment":"preview",...}
# production: {"writable":true,"environment":"production",...}
curl -s -o /dev/null -w "%{http_code}\n" -X POST https://<deployment>/projects/x   # preview: 403
```

### What it doesn't cover

An admin signed in to a preview has a normal Supabase session in the browser. Someone who deliberately takes that session token and calls Supabase directly can do whatever the database allows an admin to do, exactly as they could from the production studio. The read-only mode prevents accidents and the studio's own code paths; the database policies remain the real boundary.

## Notification guard migration (S-11): production procedure

> **Superseded by [security-migrations.md](security-migrations.md)**, which has the updated migration (fails closed with no user id; recognises the service role by database role), extra verification queries and the audit-log migration. The text below is kept for history.

File: `content-studio/supabase/migrations/20261222000001_notification_sender_guard.sql`.

**What it changes:** the two `create_notification` functions keep their names, arguments, return type, grants, `security definer` and `search_path`. Only the body changes: a check is added before the insert. Nothing else changes: no table, no data, no RLS policy. Callers now:

| Caller | Before | After |
|---|---|---|
| Extraction screen, notifying the signed-in user | Allowed | Allowed (`p_user_id = auth.uid()`) |
| `assign_reviewer`, run by an admin | Allowed | Allowed (admin) |
| Worker routes (service role) | Allowed | Allowed (`auth.role() = 'service_role'`) |
| Any other account, notifying someone else | **Allowed** | Refused, `42501` |

Tested on a local copy of all migrations (22 Dec) with all four cases above.

**Applying it** (founder, in the Supabase dashboard of `kbzxfizxnqzwlnkscdhg`):

1. Back up the current function bodies. In the SQL editor, run this and save the output:
   ```sql
   select pg_get_functiondef(p.oid)
   from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.proname = 'create_notification';
   ```
2. Paste the whole migration file into the SQL editor and run it. It is two `create or replace function` statements, which commit together or not at all.
3. Check it:
   ```sql
   select p.proname, p.prosecdef, pg_get_function_identity_arguments(p.oid),
          position('You can only notify yourself' in p.prosrc) > 0 as guarded
   from pg_proc p where p.proname = 'create_notification';
   ```
   Two rows, both with `prosecdef = true` and `guarded = true`.
4. In the studio, assign a reviewer to a paper (they should get the "assigned" notification), and start an extraction (you should get "extraction started").
5. If the CLI is used instead, record it with `supabase migration repair --status applied 20261222000001` so the history matches. Don't run `supabase db push`: it would also apply `20261222000000_exam_round`.

**Rollback:** run the function definitions saved in step 1.

## Account audit queries

All read-only. Run them in the Supabase SQL editor.

**1. Every account and what it can reach**

```sql
select u.email, p.display_name, p.role,
       u.created_at::date as signed_up,
       u.invited_at is not null as was_invited,
       u.email_confirmed_at is not null as email_confirmed,
       u.last_sign_in_at as last_sign_in,
       (select count(*) from public.review_assignments ra
          where ra.reviewer_id = p.id and ra.status <> 'completed') as open_assignments,
       (select count(*) from public.project_members pm where pm.user_id = p.id) as paper_memberships
from public.profiles p join auth.users u on u.id = p.id
order by u.created_at desc;
```

**2. Reviewer assignments: who can see which questions**

```sql
select pr.title as paper, pr.status as paper_status,
       u.email as reviewer, rp.display_name,
       ra.status, ra.start_order_index, ra.end_order_index,
       ra.assigned_at::date as assigned_on,
       ab.email as assigned_by
from public.review_assignments ra
join public.projects pr on pr.id = ra.project_id
join auth.users u on u.id = ra.reviewer_id
join public.profiles rp on rp.id = ra.reviewer_id
left join auth.users ab on ab.id = ra.assigned_by
order by pr.title, ra.start_order_index nulls first;
```

**3. Suspicious accounts**

```sql
-- Signed up by themselves (not invited)
select u.email, p.display_name, p.role, u.created_at, u.last_sign_in_at
from auth.users u join public.profiles p on p.id = u.id
where u.invited_at is null
order by u.created_at desc;

-- Display names used by more than one account, or that differ from the
-- email's local part (impersonation risk in the reviewer picker)
select p.display_name, count(*) as accounts, string_agg(u.email, ', ') as emails
from public.profiles p join auth.users u on u.id = p.id
group by p.display_name having count(*) > 1;

select u.email, p.display_name
from public.profiles p join auth.users u on u.id = p.id
where p.display_name is distinct from u.email
  and lower(p.display_name) not like lower(split_part(u.email, '@', 1)) || '%';

-- Owners and admins: these should be exactly the people you expect
select u.email, p.role, u.last_sign_in_at
from public.profiles p join auth.users u on u.id = p.id
where p.role in ('owner', 'admin');

-- Accounts that edited or verified questions, with counts
select u.email, p.role, count(*) as questions_verified, max(q.verified_at) as last_verified
from public.questions q
join auth.users u on u.id = q.verified_by
join public.profiles p on p.id = u.id
group by u.email, p.role order by questions_verified desc;

-- Notifications sent to admins about anything other than their own work
-- (S-11 abuse would show up here)
select n.created_at, u.email as recipient, n.kind, n.title, left(n.body, 80) as body
from public.notifications n
join auth.users u on u.id = n.user_id
join public.profiles p on p.id = n.user_id
where p.role in ('owner', 'admin')
order by n.created_at desc limit 100;
```

## The second Vercel project (`euee-prep`)

Vercel projects are independent: each has its own deployments, environment variables and domains. Deleting the `euee-prep` project removes only its own deployments and its own `euee-prep*.vercel.app` addresses. It can't touch `euee-prep-ajd8`, its production deployment, its domains or its variables. Disconnecting its Git repository (Settings → Git → Disconnect) only stops new builds, and keeps the project.

What the app and the studio depend on:
- The app is built with `API_BASE_URL=https://euee-prep-ajd8.vercel.app` (docs and CI).
- No file in the repository refers to the `euee-prep` project's addresses.

Before deleting, check two things I can't see:
1. In the `euee-prep` project → Settings → Domains, there should be no custom domain. If there is one, move it to `euee-prep-ajd8` first.
2. (No longer needed: the extraction worker was removed, Decision 057.) The GitHub secret `WORKER_CONTROL_URL` (used by the extraction worker) should point at `https://euee-prep-ajd8.vercel.app`. If it points at the other project, the worker is already broken (that project returns 500), so update it.

**Safest order:** disconnect Git first, keep the project for a week, then delete it.

## Recommended sequence

1. **Founder:** turn on Deployment Protection for previews on `euee-prep-ajd8` (security review S-12). Then the preview URL needs a Vercel login, while it still uses production data.
2. **Push to a review branch, not `master`:**
   ```bash
   git push origin master:review/release-candidate
   ```
   This creates a new branch. `master` on GitHub stays as it is, and so does production.
3. **Open the preview** from GitHub (branch → deployments) or the Vercel dashboard, and check, **without publishing anything**:
   - The response headers include `Content-Security-Policy-Report-Only` and the other security headers (security review S-5, S-6).
   - Sign in. Open the projects list, one project, and its review screen. Then check Vercel → Logs for `[csp-report]` lines.
   - `/api/published-papers` returns 52 papers, one per pack.
   - Optional: open a pull request from the branch to run the app tests in CI.
4. **Do not press Publish in the preview.** It writes to the production catalog. If you want to test publishing for real, do it after step 6 on one paper whose content you corrected, then check the app sees "Update".
5. **Founder:** apply the notification guard migration (S-11). It is safe before or after the code deploy.
6. **Merge:** `git push origin master`. This is a fast-forward, so it needs no force. Vercel deploys production, and CI builds the test APK.
7. **After the deploy:** repeat the header and catalog checks on `https://euee-prep-ajd8.vercel.app`, and watch the CSP reports for a few days of normal use before enforcing the policy.

## Rollback

- **Studio:** Vercel → Deployments → the previous production deployment → "Promote to Production". Instant, and needs no git change.
- **Data:** the new code only adds catalog rows and ZIPs; it never deletes or overwrites a published version. Rolling back the code leaves any 1.0.1 rows in place, and the old catalog code would list both versions. App builds from this release show only the newest (`newestPerPack`), but test builds made before it (from the current GitHub `master`) would show that paper twice. So after the first 1.0.1 has been published, don't roll the studio back past this release.
- **Migrations:** the notification guard can be undone by re-running the old function bodies from `20260915000000_review_assignments_provenance.sql`. The `exam_round` column can stay even if unused.
