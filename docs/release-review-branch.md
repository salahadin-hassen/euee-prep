# Review branch: preconditions and verification

Status: **prepared, not started.** The founder must first turn on Vercel
Authentication, then authorize the push.

The review branch lets the founder use the new studio code on a Vercel
preview before it reaches production. The preview uses the **production**
Supabase project, so it must be unable to change anything.

## Preconditions (founder)

1. **Decide what to publish.** The founder keeps the repository public, as a
   portfolio project (decided 22 December 2026; the exam scan was removed from
   history the same day, see [git-history-cleanup.md](git-history-cleanup.md)).
   Pushing the branch therefore publishes every local commit, including the
   security review, the content-security audit and the download bypass
   analysis. In a public repository those documents are a map of any weakness
   that is still open, so push them only once the findings they describe are
   fixed or accepted. Branch IDs changed in the rewrite: build the review branch
   from the current local `master` (`3988f7a`, formerly `a4db529`).
2. **Vercel Authentication** on project `euee-prep-ajd8`: Settings →
   Deployment Protection → Vercel Authentication → **Standard Protection**
   (covers all preview URLs; production domains stay public, so students are
   not affected).
3. Confirm Settings → Git → **Production Branch is `master`**, so the review
   branch can only ever create a preview.
4. Optional, for the script: Deployment Protection → **Protection Bypass for
   Automation** → create a token. Keep it out of chats and files. Export it in
   the terminal only: `read -rs VERCEL_BYPASS && export VERCEL_BYPASS`.

## Push (only after explicit authorization)

```bash
cd ~/projects/euee-prep
git push origin master:review/release-candidate
```

This pushes to a new branch, not to `master`. It does not trigger the app CI,
which runs on `master`, `release-prep` and pull requests. Vercel builds a
preview for it.

## Verification

### Automated

```bash
PREVIEW_URL=https://<preview-url-from-vercel> \
PROD_URL=https://euee-prep-ajd8.vercel.app \
bash tools/release/verify-preview.sh
```

| Check | Proves |
|---|---|
| Preview refuses visitors without Vercel login | Vercel Authentication is on |
| `/api/deployment-mode` says `writable: false` | The preview reports read-only |
| POSTs to two worker routes and to a server action are refused with `X-Studio-Read-Only: 1` | The gate stops mutations before any handler runs |
| Paper download on the preview gives 403 | Previews neither hand out papers nor write the download log |
| `/projects` without a session redirects to `/login` | No studio data without a Supabase login |
| The preview catalog has only catalog fields | No question text, answers or drafts in the public catalog |
| CSP report-only header present | Security headers deployed |
| Production catalog lists 52 papers and a paper downloads | Production is untouched and students can still download |

Tested on 2026-12-22 against a local production build running as a preview.
Every read-only check passed; the catalog check needs the real database. The
production checks ran against the live site and passed: 52 papers, and a ZIP
downloads.

### By hand, signed in to the preview as the owner

1. The dashboard and a project open: reading works.
2. Edit a question and save: it must fail with the read-only message. Reload
   to see that nothing changed.
3. Try to publish an approved project, start an extraction, and invite a
   reviewer: each must fail with the read-only message.
4. In the Supabase SQL editor, confirm production was not changed:
   ```sql
   select count(*), max(updated_at) from public.published_papers;   -- 52 rows; same time as before the test
   select max(updated_at) from public.questions;                     -- same as before the test
   ```
   Note both values **before** step 2.

### What the preview still shows

A person who passes Vercel Authentication **and** signs in to the studio sees
the same projects, drafts and questions they would see in production, because
it is the same database. Read-only mode stops changes, not reading. Keep the
Vercel team limited to the founder.

## Existing students

- The installed app talks only to the production URL. Nothing on the preview
  reaches it.
- Merging this code to `master` changes nothing for students until
  `CATALOG_DOWNLOAD_MODE=controlled` is set: the catalog keeps serving signed
  URLs.
- The app changes (install id header, 429 message) ship with the next app
  build. Older builds keep working with either catalog mode.
- No migration is needed for the preview.

## Removing the branch

```bash
git push origin --delete review/release-candidate
```

The preview deployment stays listed in Vercel until it is deleted there.
Delete it there too.
