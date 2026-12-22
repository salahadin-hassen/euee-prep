# Git history cleanup plan: the exposed exam scan

Status: **prepared and rehearsed, not executed.** Rewriting history needs a
force-push, and the founder has not approved one.

## What was exposed

The GitHub repository `salahadin-hassen/euee-prep` is **public**. Commit
`5e8bbe0` ("feat: update app and content studio workflows") added a 9-page,
13 MB scan of the biology 2015 national exam at two paths:

- `entrance-papers/biology-2015.pdf`
- `test/fixtures/formal_exam.pdf` (the same file, the same blob)

It has been reachable on `origin/master` and `origin/release-prep` since then.
Local commit `3bb138e` removes it from tracking. The file stays on disk,
ignored, and a copy is kept in `~/euee-content-backup/rescued-from-repo/`.
Until that commit is pushed, the current tree on GitHub still contains the
scan. Even after it is pushed, the scan stays in the history.

## The full history scan (2026-12-22)

Every path ever added on every branch was checked (606 paths).

| Looked for | Found |
|---|---|
| Scans (PDF, images of pages, DjVu, TIFF) | Only the scan above |
| Question banks (`content-pack.json`, extracted JSON, review pages, CSV) | None. Test fixtures hold synthetic questions only |
| Pack archives (ZIP, SQLite) | None |
| Keys and credentials (`.jks`, `.keystore`, `.p12`, `.env`, service keys) | None |
| Old log files and `linked-project.json` | Present in history; no secrets or content in them |
| Forks and pull requests | None |

## Guarding against it happening again (done, tested)

[content-studio/tests/repo-hygiene.test.ts](../content-studio/tests/repo-hygiene.test.ts)
(26 tests) fails the build if any tracked file falls into one of these groups:

- scans and documents: PDF, DjVu, TIFF, HEIC, Word, ODT, RTF, PowerPoint,
  Excel, CSV, TSV, EPUB;
- archives: ZIP, 7z, RAR, tar, gzip;
- databases: SQLite, `.db`;
- keys: JKS, keystore, P12;
- images outside the app-icon and web folders;
- pipeline outputs: `content-pack.json`, `.sig`, `review.html`, any
  `euee-papers-*` folder;
- any JSON, text, Markdown or HTML file that holds more than 10 question-like
  records.

It was shown to fail with the scan tracked, and to pass without it. `.gitignore`
lists the same types, so `git add .` skips them.

## Options

| | A. Make the repo private | B. Rewrite history and force-push | C. Both |
|---|---|---|---|
| Stops new people seeing the scan | Yes, immediately | Yes, once GitHub drops its caches | Yes |
| Removes it from people who already cloned | No | No | No |
| Changes commit IDs | No | Yes, every commit after `5e8bbe0` | Yes |
| Triggers a production deploy | No | **Yes**: Vercel deploys the rewritten `master` | Yes |
| Breaks anything | GitHub Actions minutes become limited (2,000 a month free for private repos) | Every other clone must be re-cloned | Both |
| Cost | Free | Free | Free |

**Recommendation: A now, B together with the next planned production
release.** Making the repository private closes the exposure in one click,
with no deploy and no risk to the 52 published papers. Rewriting history is
still worth doing before the repo is ever made public again, or if it stays
public. Because force-pushing `master` redeploys production, do it at the same
moment you have already decided to release, not as a separate event.

Nothing in the app or studio needs the repository to be public. Vercel's
GitHub integration keeps working with a private repo on the free Hobby plan.

## Option B: exact procedure

Rehearsed on 2026-12-22 on a scratch mirror. Result: no PDFs left in any
commit, the scan blob gone, pack size 13.54 MiB → 1.93 MiB, branch trees
identical apart from the two PDFs, commit counts unchanged (74 on `master`,
70 on `release-prep`).

### Before you start

1. Back up the source material ([source-material-backup.md](source-material-backup.md)).
   The rescued scan must be in the backup.
2. Make a full mirror of the repo as it is now and keep it offline:
   `git clone --mirror git@github.com:salahadin-hassen/euee-prep.git ~/euee-prep-before-rewrite.git`
3. Decide that a production deploy of `master` is acceptable today. See
   [deployment-plan.md](deployment-plan.md).
4. Make sure no one else has a clone they are working in.

### Rewrite

```bash
cd ~ && git clone --mirror git@github.com:salahadin-hassen/euee-prep.git euee-prep-rewrite.git
cd euee-prep-rewrite.git
git filter-branch --index-filter \
  'git rm --cached --ignore-unmatch -q entrance-papers/biology-2015.pdf test/fixtures/formal_exam.pdf' \
  --tag-name-filter cat -- --all
git for-each-ref --format='%(refname)' refs/original | xargs -r -n1 git update-ref -d
git reflog expire --expire=now --all && git gc --prune=now --aggressive

# Check 1: must print nothing
git rev-list --all --objects | grep -i '\.pdf$'
# Check 2: must equal the count in ~/euee-prep-before-rewrite.git
git rev-list --all | wc -l
# Check 3: must print nothing (trees equal apart from the PDFs)
diff <(git --git-dir ~/euee-prep-before-rewrite.git ls-tree -r master | grep -v '\.pdf$') \
     <(git ls-tree -r master | grep -v '\.pdf$')
```

`git filter-repo` does the same job faster, but it is not installed here.
`filter-branch` was used for the rehearsal.

### Publish (requires the founder's explicit approval)

```bash
git push --force --mirror origin
```

Then, locally:

```bash
cd ~/projects/euee-prep
git fetch origin && git reset --hard origin/master   # only after the local commits are in the rewritten master
```

Local commits that are not pushed yet (15 on 2026-12-22) must be rebased onto
the rewritten `master` **before** the reset:
`git rebase --onto origin/master <old-origin-master-sha> master`.

### After the push

1. Ask GitHub Support to purge cached views of the removed file and the
   unreachable commits ("Remove sensitive data" form, give the commit
   `5e8bbe0`). Until then, the old commit can still be opened by its ID.
2. Check that the Vercel production deployment built from the new `master`
   and that `/api/published-papers` still returns 52 papers.
3. Re-run `npm test` in `content-studio` (the hygiene test) on the new
   history.

### Rollback

Before GitHub Support purges anything, the old history can be restored with
`git push --force --mirror` from `~/euee-prep-before-rewrite.git`. After that,
only the offline mirror keeps it.

## What this cannot fix

Anyone who cloned or downloaded the repository while it was public may still
have the scan. The scan is a public national exam paper. The commercial value
lies in the extracted, corrected and explained questions, and those were never
in the repository. Removing the scan reduces the exposure; it does not undo
the earlier exposure.
