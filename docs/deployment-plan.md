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

## Recommended sequence

1. **Founder:** turn on Deployment Protection for previews on `euee-prep-ajd8` (security review S-12). Then the preview URL needs a Vercel login, while it still uses production data.
2. **Push to a review branch, not `master`:**
   ```bash
   git push origin master:review/release-candidate
   ```
   This creates a new branch. `master` on GitHub stays as it is, and so does production.
3. **Open the preview** from GitHub (branch → deployments) or the Vercel dashboard, and check, **without publishing anything**:
   - The response headers include `Content-Security-Policy-Report-Only` and the other security headers (security review S-5, S-6).
   - Sign in. Open the projects list, one project, its review screen and the extraction screen with a PDF. Then check Vercel → Logs for `[csp-report]` lines.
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
