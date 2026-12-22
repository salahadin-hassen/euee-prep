# Git history cleanup: the exposed exam scan

Status: **done on 22 December 2026, at about 10:36 UTC.** The founder approved a history rewrite and a guarded force-push of the two GitHub branches. The repository stays **public**: that was the founder's decision, because it is a portfolio project.

What is still open: purging GitHub's cached copies (a request to GitHub Support), and the second Vercel project that deployed during the push. See "Still open" below.

## How to read the commit IDs here

The rewrite gave new IDs to every commit from the one that added the scan onward.

- **Old (historical)** IDs are what GitHub served before the rewrite. They are kept on purpose: the cached copies of the scan can still be reached under them, and GitHub Support needs them to find and purge those copies. They no longer exist in this repository's branches.
- **Current (rewritten)** IDs are what the branches point at now.

## What was exposed

A 9-page, 13,135,348-byte scan of the 2015 national biology exam (blob `6fe5ae348b0a742f322b0610e6b2160610a72748`) was committed at two paths:

- `entrance-papers/biology-2015.pdf`
- `test/fixtures/formal_exam.pdf`

Both paths held the same blob. It was never renamed, modified or copied to any other path.

| Event | Old (historical) ID | Current (rewritten) ID |
|---|---|---|
| Scan added: "feat: update app and content studio workflows", 2026-09-09 | `5e8bbe04f676015ab91582337f03c35ba32e026d` | `e14751468a9d29df49fae442386759ab9132271d` |
| Scan untracked, 2026-12-22 | `3bb138e` | `0c423c7` |

The scan was reachable on GitHub's `master` and `release-prep` from 9 September to 22 December 2026, and is still cached under the old IDs.

Other exam material, secrets, LFS objects, forks, pull requests and tags were checked across all 673 paths in history before the rewrite. None were found. The only secret-like matches were the placeholders in `content-studio/.env.example`.

## What was done

1. **Backups** of the old history and the full working tree, each checked to restore, are in `~/euee-prep-backup-2026-12-22/`:
   - a mirror of the local repository;
   - a mirror of GitHub;
   - a bundle of every ref;
   - an archive of the working tree, including the ignored scan files.

   They contain the scan, so they are kept off GitHub.
2. **Rewrite** of a fresh mirror of the local repository, removing exactly two paths and nothing else:
   ```bash
   git filter-repo --force --invert-paths \
     --path entrance-papers/biology-2015.pdf --path test/fixtures/formal_exam.pdf \
     --strip-blobs-with-ids <(echo 6fe5ae348b0a742f322b0610e6b2160610a72748)
   ```
   `--force` was needed only because `filter-repo` treats a mirror cloned from a local path as not fresh. The commit map came out identical to the rehearsal's.
3. **Checks before the push** (`verify.sh`, plus independent checks):
   - no scan object, no PDF content in any blob, no PDF path in any commit;
   - all 103 commit trees identical apart from the two paths;
   - authors, dates, messages, branch structure and commit counts unchanged.
4. **Push of only the two branches GitHub had,** each guarded by its exact old SHA (`--force-with-lease`). There was no mirror push. The remote tips were checked again just before the push.
5. **The working repository** was switched to the rewritten branches. Its files did not change, and the two ignored copies of the scan on disk are untouched. Old objects were then removed with `gc`.

The plan, the rehearsal evidence, `verify.sh` and the Support request are kept outside the repository, in `~/euee-history-cleanup/`.

## Branches: old and current

| Branch | Old (historical) tip | Current (rewritten) tip | Where |
|---|---|---|---|
| `master` on GitHub | `f1186d9c93fae5da7d7b63aa6ebee5845cc171fb` | `0e7597faa8d8c4bc5ffde31ac53facf7ef0db755` | GitHub |
| `release-prep` | `f5cf16087e311fd316929259f70623f1c6d6962f` | `f3600698431229cafca8bdcb6963af59962c0bf9` | GitHub and local |
| local `master` (22 commits not pushed) | `a4db529` | `3988f7a` | local only |
| `feature/lifetime-unlock` | `b444c35` | `c82d032` | local only |
| `feature/production-readiness` (before this commit) | `86921e9` | `5448219` | local only |

The 19 commits before `5e8bbe0` kept their IDs. Every later commit has a new one.

The local branches keep their logical history:
- local `master` is 22 commits ahead of `origin/master`;
- `feature/lifetime-unlock` is 26 ahead of it;
- `feature/production-readiness` is 3 ahead of `feature/lifetime-unlock`.

## Checks after the push

- `git ls-remote` shows `master` at `0e7597f` and `release-prep` at `f360069`.
- A fresh public clone:
  - contains no scan object and no PDF path in any commit;
  - has a 1.65 MiB pack (13.54 MiB before);
  - has 74 commits on `master` and 70 on `release-prep`, as before.
- The GitHub contents API returns 404 for both scan paths. The repository is still public, with 0 forks.
- No feature branch and none of the 22 unpushed `master` commits are on GitHub.
- In the working repository, the studio tests (356, including `tracks no exam material`) and the app's account tests pass.

## The Vercel deployment during the push

Pushing `master` triggers Vercel. Before the push, the founder set Ignored Build Step to "Don't build anything" on the connected projects.

- **`euee-prep-ajd8` (the live studio):** both pushes were "Canceled by Ignored Build Step". Production kept serving the previous deployment, with all 52 papers, so the live studio was not redeployed.
- **`euee-prep` (the second, previously broken project):** the setting did not take effect there. Vercel built and completed a **Production** deployment from the rewritten `master` (`0e7597f`) and a **Preview** from `release-prep` (`f360069`). The code is the same as before the rewrite, minus the PDF, so no new code shipped. It is still a production deployment that was not intended.
- **GitHub Actions** ran on both branches: Flutter tests passed and an APK artifact was built. Nothing deployed.

## Still open

1. **GitHub's cached copies.** The old commits still open by their old IDs, for example `github.com/salahadin-hassen/euee-prep/commit/5e8bbe0`, `/commit/f1186d9` and `/commit/f5cf160`. The old raw URL under `f1186d9…/entrance-papers/biology-2015.pdf` still served the full file after the push. The request is ready in `~/euee-history-cleanup/github-support-request.md`. It gives the old first-changed commit `5e8bbe04f676015ab91582337f03c35ba32e026d` and the old branch tips. Until GitHub confirms a purge, treat the scan as still downloadable.
2. **Vercel's `euee-prep` project.** Check its Ignored Build Step and Git settings. Decide whether it should stay connected to the repository (P0-6 already recommends disconnecting it). Decide whether its new production deployment should be removed or left as is.
3. **Restore automatic builds** on `euee-prep-ajd8` (Ignored Build Step → Automatic). This doesn't trigger a deploy; the next push will.
4. **Old clones** made before the rewrite still hold the scan, and must be re-cloned or reset to the new branches.
5. **The backups** in `~/euee-prep-backup-2026-12-22/` hold the old history and the scan. Keep them offline, and delete them once they are no longer needed.
6. **Run the hygiene test in CI.** `.github/workflows/app.yml` runs only the Flutter tests, so `content-studio/tests/repo-hygiene.test.ts` (which fails on any tracked scan, archive, key or question bank) doesn't run on GitHub. Add a studio job, and run the workflow on pull requests too.

## Guarding against it happening again

`content-studio/tests/repo-hygiene.test.ts` fails if any tracked file falls into one of these groups:
- scans and documents (PDF, DjVu, TIFF, HEIC, office files, CSV);
- archives;
- databases;
- keys;
- images outside the app-icon and web folders;
- pipeline outputs (`content-pack.json`, `.sig`, `review.html`, `euee-papers-*`);
- any text file holding more than 10 question-like records.

`.gitignore` lists the same types, so `git add .` skips them. Use synthetic fixtures, generated at test time, wherever a real paper was used before.

## Rollback

GitHub still serves the old commits, so the old history could be restored. That would publish the scan again in the branches, and is not recommended. It would be done from `~/euee-prep-backup-2026-12-22/github-mirror.git`, pushing the old tips with `--force-with-lease` against the current ones. Once GitHub purges the cached copies, only the offline backups hold the old history.

## What this cannot fix

Anyone who cloned, downloaded or crawled the repository while the scan was public may still have it. That includes search and archive indexes. The rewrite stops new exposure from the branches. It doesn't recall existing copies, and GitHub's cached copies remain until Support purges them. The scan is a public national exam paper; the valuable work (the corrected, explained question bank) was never in the repository.
