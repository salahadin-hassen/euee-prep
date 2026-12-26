# Content pipeline: from the content repository to students

How past papers move from the private content repository into the studio, through review, into a release candidate and, separately, to publication. Written for whoever runs the studio and whoever changes this code.

Status on 22 Dec 2026: implemented and tested locally on branch `feature/content-pipeline`. **Nothing here has been applied to production.** The migration is not applied, no credential exists, the source is disabled by default, and nothing was published.

> **Changed by Decision 058.** The studio's importer described here (its pages, import service, GitHub access and configuration) was never switched on and is deleted. A finished paper is now added in the studio directly ([README](../content-studio/README.md)). Still in use: the quality gate, the snapshot reader and release candidates. The database side stays, unused. The rest of this document is kept as the record of that design.

## The short version

```
content repository (private, Git)         studio (Next.js + Supabase)                    students
  papers/<year>/<folder>/*.json   ──pin a commit──▶  draft paper, every question   ──publish──▶  pack ZIP
  figures qNN.png, manifest.json     verify, check     unverified; source changes      (separate,    in the
  catalog/, provenance/              rights, import    wait for an admin decision      rights-gated) catalog
                                     as a draft
                │
                └──── scripts/release-candidate.ts ──▶ release candidate (ZIPs + manifest + report), never published
```

- An import never publishes and never overwrites reviewed content. Every change from the source waits for an accept or reject decision.
- Every import is tied to a full commit SHA. Every file is checked against the commit's `manifest.json` (SHA-256 and size) before anything reaches the database.
- No paper can be published from a source import while its rights basis is `public_exam_unverified`, the basis of every paper today. The pipeline never changes a rights basis.
- Manual JSON upload and the 52 live packs are untouched.

## Pieces

| Piece | Where |
|---|---|
| Source adapter: local clone, in-memory (tests), GitHub REST | `content-studio/lib/content-source/` |
| Quality gate, rights gate, import payload, import service | `content-studio/lib/content-pipeline/` |
| Release candidates | `content-studio/lib/content-pipeline/release-candidate.ts`, `content-studio/scripts/release-candidate.ts` |
| Database: imports, runs, changes, revisions, rights exceptions | `content-studio/supabase/migrations/20261224000000_content_source_imports.sql` |
| Studio pages | `app/(studio)/admin/content-source/` (choose commit, inspect paper, import), `app/(studio)/projects/[id]/source-panel.tsx` (provenance, changes, figures) |
| Publish gate | `distributionGate` in `content-studio/lib/publish-pack.ts` |
| Content repository checks | `tools/validate_content.py`, `tools/manifest.py`, `.github/workflows/validate.yml`, `GOVERNANCE.md` in the content repository |

## Branches

Content repository (all local; only `import/initial-content` exists on GitHub):

| Branch | What | State |
|---|---|---|
| `import/initial-content` | The initial import, `0311cf8` | Pushed earlier with approval. Keep it unchanged as the record of the import. GitHub shows it as the default branch because `main` didn't exist. |
| `main` | Created locally at `0311cf8` | Not pushed |
| `feature/content-ci` | CI workflow, disguised-scan detection, `GOVERNANCE.md` (`1e4fb21`) | Not pushed |
| `fix/2014-physics-figure-names` | Renames the 2014 physics figures to `q01`/`q08`/`q09` (`cd339ef`), stacked on `feature/content-ci` | Not pushed |
| `docs/studio-pipeline` | `INTEGRATION.md` describes the importer (`df3c932`), stacked on the figure fix | Not pushed |

App repository: `feature/content-pipeline`, from `feature/production-readiness`. Not pushed.

The branch rules and GitHub settings the founder should apply are in the content repository's `GOVERNANCE.md`: `main` as the default branch, rulesets requiring the `validate` check and a pull request, no force pushes, forking off, secret scanning on.

## Configuration

Server environment variables only. None is `NEXT_PUBLIC_`, and a test (`tests/content-source-boundary.test.ts`) fails if one appears, if a client component imports the adapter, or if any file other than `lib/content-source/config.ts` reads a credential.

| Variable | Meaning |
|---|---|
| `CONTENT_SOURCE_MODE` | `disabled` (default, also when unset) / `local` / `github` |
| `CONTENT_SOURCE_REPOSITORY` | `owner/name`, recorded with every import as the source identity |
| `CONTENT_SOURCE_LOCAL_PATH` | `local` only: absolute path of a clone. Refused when `VERCEL` or `VERCEL_ENV` is set |
| `GITHUB_APP_ID`, `GITHUB_APP_INSTALLATION_ID`, `GITHUB_APP_PRIVATE_KEY` | `github`, preferred |
| `CONTENT_SOURCE_TOKEN` | `github`, alternative outside production: a fine-grained token. Refused when `VERCEL_ENV=production`, where only the GitHub App is accepted |

When disabled, the content repository page says so, nothing contacts GitHub, and the studio behaves exactly as before.

## Source adapter

Interface (`provider.ts`): `resolveCommit(ref) → sha` and `readFile(sha, path) → bytes`. Reads are always by full commit SHA.

- **Local** (`local-git-provider.ts`): `git rev-parse --verify --end-of-options <ref>^{commit}` and `git cat-file blob <sha>:<path>`. It reads committed content only, never the working tree, and runs with a minimal environment and a timeout.
- **GitHub** (`github-provider.ts`): the REST commits endpoint (SHA media type) and the contents endpoint at `?ref=<sha>` (raw media type). It sends the API version header and refuses redirects. Each request has a timeout, and timeouts and 5xx responses get bounded retries with backoff. A rate limit is waited out once if the wait is at most 5 s, and otherwise reported with the retry time. Responses over 4 MB are refused. Error bodies are never read or logged, and error messages are redacted.
- **GitHub App tokens** (`github-app-token.ts`): an RS256 JWT signs a request for an installation token limited to one repository, with `contents: read`. A token that comes back with any other permission (beyond `metadata: read`) is refused. Tokens are cached until 5 minutes before they expire. A token is never written anywhere.
- **Snapshot** (`snapshot.ts`): resolves the ref once, reads and validates `manifest.json`, then every read goes through `readVerified`. That checks the path is in the manifest and the size and SHA-256 match, so a file changed without updating the manifest is refused.

Errors are typed (`ContentSourceError`: `not_configured`, `not_found`, `forbidden`, `rate_limited`, `timeout`, `unavailable`, `integrity`, `invalid_response`, `invalid_request`). Admins see a plain sentence (`describeSourceError`), not a raw response.

## Import

1. **Pick a commit.** Content repository page, `/admin/content-source`: enter a branch, tag or SHA. The page resolves it to a full SHA and lists the papers there. It shows each paper's rights basis, withheld figures, pack ID collision, whether it is live, and whether it is already in the studio. Admins only. Nothing is written.
2. **Inspect a paper.** `/admin/content-source/paper?commit=<sha>&key=<year/folder>` shows:
   - provenance: rights basis, booklet, reported origin and whether it is verified, scan hashes (the scans themselves are not in Git), known limits, question-file hash;
   - errors and warnings from the quality gate;
   - every question with its inlined figure, the source answer marked as a suggestion, and the draft explanation;
   - a **dry run** in the database (`import_source_paper(…, p_dry_run => true)`), which returns before any write and says exactly what an import would do.
3. **Import.** The button runs the server action `importPaper`. It is refused on read-only deployments (`assertStudioWritable`) and for non-admins (checked in the action and again in the database). The paper is read again at the pinned commit and checked again, and then:
   - **first import:** a new draft project (`create_project`), questions in file order (`order_index` = position), all **unverified**;
   - the source answer goes to `ai_predicted_choice_index` as a suggestion, and `correct_answer` stays empty until a reviewer picks one;
   - the source explanation goes to `explanation_draft`;
   - status `in_review`;
   - figures are uploaded afterwards to `question-images` at `<project>/<question>/<sha256>.png` and attached with `set_question_image_path`. A failed upload is reported, and "Attach missing figures" on the paper retries it, checking the hash again.
   This is the same treatment `import_manual_questions` gives a manual upload.
4. **Review** as for any paper: reviewers verify, admins approve (`verify_question`, `approve_project`).

The whole first import is one database transaction: a failure leaves nothing behind (tested: "nothing of the failed import remains").

### Stable source IDs and provenance

- Each question carries `source_key` = `<year>/<folder>#<booklet number>` and `source_hashes`: SHA-256 of prompt, choices, answer, explanation and figure, plus page and position. These are the source values it was last reconciled with, not what reviewers have since edited.
- `source_paper_imports` holds one row per paper: repository, paper key, pack ID, question file, baseline commit and file hash, rights basis, and a provenance summary (booklet, origin verified, known limits, scan hashes, withheld figures).
- `source_import_runs` holds one row per imported commit: commit, manifest hash, question-file hash, content hash, rights basis, result and who imported it.
- Every studio change to a question is recorded in `question_revisions` by an `AFTER UPDATE` trigger, with the reason ("source import", "source change accepted", or the RPC's own). The table is append-only: updates and deletes are refused by triggers.
- Events go to `content_audit_log` (`source.imported`, `source.change_resolved`, `rights.exception_granted`, `rights.exception_revoked`).

### Importing a later commit

| Situation | Result |
|---|---|
| Same commit again | `already_imported`; nothing changes |
| Content identical (e.g. only another paper changed) | `identical`; the baseline moves to the new commit; questions untouched |
| Content differs | `changes_pending`: one row per change in `source_question_changes`; **nothing in the paper changes** |
| Changes from an earlier commit still pending | Refused until they are resolved |

Kinds of change: `added`, `removed`, `prompt_changed`, `choices_changed`, `answer_suggestion_changed`, `explanation_changed`, `figure_changed`, `source_page_changed`, `reordered` (by rank among matched questions, so one insertion does not mark every later question as moved).

**Resolving** (project page, Source panel; admins; `resolve_source_change`):

- **Reject** keeps the studio copy. The new source hash is stored, so the same difference is not raised again, and a rejected addition is not offered again unless its content changes.
- **Accept** applies the source value:
  - the question becomes **unverified** again, except for page and position changes;
  - if the paper was `ready_for_approval`, it returns to `in_review`;
  - `added` appends the question at the end;
  - `removed` flags the question and never deletes it;
  - `figure_changed` needs the new figure: the server reads it at the change's commit, checks its hash, uploads it, and only then accepts.
- Approved, exported and archived papers are refused: reopen a question first (`reopen_question`).
- When every change of a run is resolved, the baseline moves to that commit.

Reviewed content is never overwritten silently: a reviewer's edit survives any number of re-imports until an admin explicitly accepts a source change for that question (tested).

## Quality gate

`checkSourcePaper` (`lib/content-pipeline/quality.ts`). **Errors** block an import and a release candidate:

- metadata that does not match the catalog (stream, pack ID, count, numbers, figures);
- missing provenance or rights basis, or a scan claimed to be in Git;
- duplicate or out-of-order numbers, empty prompts, not exactly four distinct choices, a missing or out-of-range answer, a missing explanation, unknown fields;
- figures that are not real PNGs or exceed 400 KB or 2400 px, figures with no question.

**Warnings** do not block:

- `origin_unverified` (every paper);
- `numbering_gap`, `possible_missing_figure` (the text mentions a figure and none is attached), `figure_withheld`, `figure_name`;
- `similar_choices` (choices differing only in case or spacing);
- `option_reference` ("both C and D" or "none of the above" not last);
- `duplicate_question`, `similar_questions` (≥ 80 % shared phrases, ignoring shared reading passages);
- `pack_id_collision`.

**Automated checks cannot establish that a question, answer or explanation is correct.** They catch structure and obvious slips. Correctness is the reviewers' job, which is why every import arrives unverified.

On the real repository at `cd339ef` (53 papers, 4,198 questions): 0 errors. Warnings: origin_unverified 53, numbering_gap 25, possible_missing_figure 22, similar_choices 19, figure_withheld 8, option_reference 5, pack_id_collision 1.

## Rights

- Distributable bases: `own_work`, `licensed`, `permission_granted` (`rights_basis_allows_distribution`, and `lib/content-pipeline/rights.ts` for release candidates).
- `public_exam_unverified` blocks distribution unless the **owner** records a documented exception with `grant_rights_exception(repository, paper_key, document_reference, note)`. The reference must be 10–500 characters and should point at the legal document. There is at most one active exception per paper. `revoke_rights_exception` revokes one, and both are audited.
- `paper_distribution_eligibility(project)` is checked by the publish flow right after the approval check:
  - pending source changes block publishing;
  - a paper not imported from the repository is not gated (the manual path, unchanged);
  - if the check itself fails, publishing is refused (it fails closed).
- The pipeline never writes a rights basis. It copies the repository's basis into the import, and changing it means a commit to `provenance/sources.json`, reviewed like any other.

**Today every paper is `public_exam_unverified`, so no source-imported paper can be published.** That is intended until the founder has legal advice (see "Founder decisions").

## Release candidates

```
cd content-studio
node --experimental-strip-types scripts/release-candidate.ts \
  --source <clone of the content repository> --commit <sha or ref> --out <empty dir> \
  [--repository owner/name] [--paper 2016/physics ...] [--compare <dir of published ZIPs>]
```

- Reads the clone at the pinned commit only, through the same verified snapshot as imports. It makes no network calls and no Supabase calls, and publishes nothing.
- Runs the quality gate. It skips papers with errors and papers with a pack ID collision; live papers keep their pack IDs first.
- Builds each pack with the studio's own `buildContentPack` (no format change), with `review_basis: source_only`: the rows are taken as they are in the repository, as the live packs were.
- `generated_at` is the commit time, and ZIP entries carry the same date with TZ=UTC. The same commit therefore always gives byte-identical ZIPs (tested in-process and by building twice).
- Verifies each checksum, then runs `tools/content_pipeline/validate_pack.py` on every pack.
- With `--compare`, it picks versions as publishing would (same content keeps the published version; changed content gets the next patch). It also reports figures the candidate would add or **lose** against the published pack.
- Writes `packs/*.zip`, `release-manifest.json` and `report.md` beside the ZIPs, never inside them. The manifest records:
  - source repository, commit, manifest hash and commit time;
  - app commit and whether the tree was clean;
  - per paper: version and how it was chosen, ZIP SHA-256, pack checksum, content fingerprint, quality summary, rights basis, distribution eligibility (false today), and known limits.
  The report carries no question text.

### Reconciliation (run 22 Dec 2026)

- **53 papers vs 52 packs.** The content repository has 53 papers and 4,198 questions. The extra paper is `2018/english-natural-round3`, 100 questions, whose pack ID would collide with the live `english-2018-natural_science`, so it is skipped. 4,198 − 100 = 4,098, the live total.
- **Against the live catalog** (52 packs, 4,098 questions, all 1.0.0; downloaded read-only), at both `0311cf8` and `cd339ef`:
  - 52 built, `validate_pack.py` passed, and the app's real import code imported all 52 (4,098 questions, checksums verified on the Dart side);
  - **49 packs have identical content** to the live ones;
  - 3 differ, and only in figures:

| Pack | Difference | Meaning |
|---|---|---|
| physics-2014-natural_science | The candidate **adds** figures to Q1, Q8 and Q9 | The live pack is missing them: the files were named `q1.png`/`q8.png`/`q9.png`, and the exporter looked only for `q01.png`… The content-repo branch `fix/2014-physics-figure-names` renames them. Publishing the fix would make 1.0.1 and needs approval. |
| geography-2014-social_science | The candidate **loses** figures for booklet Q95, Q97 and Q98 (pack positions 89, 91 and 92) | Those figures were built from crops of the exam scan and are withheld from the repository. Do not publish a candidate over the live pack. |
| geography-2015-social_science | The candidate **loses** figures for Q95–Q99 | Same reason |

- **Question 28 of SAT 2016 social science** is not in the repository or the live pack: all four of its choices are true, so "which is NOT correct" has no answer. The paper has 59 questions.

## Manual publication (unchanged)

The studio's existing flow is still the only way anything reaches students:

1. approve the paper;
2. press Publish (`publishApprovedProject`);
3. the pack is built and checked against the newest published version (unchanged content uploads nothing; changed content becomes the next patch beside the old one);
4. it is uploaded to `published-papers` and recorded in `published_papers`.

The new distribution gate sits in front of the upload for source-imported papers only. A release candidate is never uploaded by any code; publishing one would need a founder decision and the normal flow.

## Storage

| Data | Where | Notes |
|---|---|---|
| Source of truth for paper text and figures | Content repository (private) | Scans are never in Git, only their hashes |
| Imported questions, revisions, changes, provenance | Supabase tables above | RLS: admins read everything; members and assigned reviewers can read their paper's import row; writes only through the definer functions |
| Imported figures | `question-images` bucket at `<project>/<question>/<sha256>.png` | Private; the content hash in the name means a figure is never stored twice or silently replaced |
| Release candidates | Wherever the operator writes them | They hold the full question bank: keep them off public machines and out of any repository; delete them when done |
| Published packs | `published-papers` bucket and table | Unchanged |

## Updating a paper without disrupting students

Question IDs in a pack are positional (`<pack id>-q<n>`), and the app carries answers across versions by that ID (`docs/content-versioning.md`). So:

1. **Correct in place.** Fix text, choices, answers or explanations in the content repository, without moving questions. Import the new commit, accept the changes, review the affected questions again, approve, publish. Students get an Update, and their answers carry over.
2. **Never reorder a published paper.** Accepting a `reordered` change records it but does not move the question. If a reorder is truly needed, publish it as a new paper.
3. **Additions go at the end.** An accepted `added` question is appended, so earlier IDs stay put.
4. **Removals are flags, not deletions.** An accepted `removed` question is flagged, and a flagged question blocks publishing until a reviewer decides. Deleting a question mid-paper would shift every later ID; correct its content instead, or leave it out of a new paper.
5. **Withheld figures.** Do not publish a source-built version of a paper whose live pack has figures the repository withholds (2014 and 2015 geography) until the figures are redrawn without the scan.

## Corrections

A reported error is fixed in the content repository through a pull request, so the fix has a reviewer, passes CI and is recorded in history. Then follow "Updating a paper" above. A studio-only fix (an edit in review) is fine for the studio copy, but the next import will raise the difference as a change. Reject it to keep the studio wording, or better, make the same fix in the repository.

## Rollback and recovery

| Problem | What to do |
|---|---|
| A bad import (wrong commit) | Before review, archive the draft project; the next import of that paper then needs a decision (see the founder decisions). After review has started, import the right commit: the differences become changes to accept. |
| A wrongly accepted change | `question_revisions` has the previous values: edit them back through the review page, which also records a revision |
| A bad publish | Publish the corrected paper: it becomes the next patch version. Old versions stay in storage. A published version is never overwritten. |
| Lost figure uploads | "Attach missing figures" on the paper, which reads the baseline commit and checks the hash |
| GitHub down or rate-limited | Imports fail before anything is written, with a retry time when GitHub gives one. The studio keeps working. |
| Content repository lost | Any clone, including the one on the founder's machine, has the full history. The manifest and the CI check prove a restored copy is intact. |
| Migration problems | The migration only adds tables, two nullable columns, a trigger and functions. Rolling it back means dropping them; there is no change to existing rows. Test on a throwaway database first (below). |

## Credential rotation

- **GitHub App key:** generate a new private key in the app settings, set `GITHUB_APP_PRIVATE_KEY` in Vercel (production only), redeploy, then delete the old key in GitHub. Installation tokens expire within an hour on their own.
- **Fine-grained token:** create the new token (that repository only, Contents: read, short expiry), replace `CONTENT_SOURCE_TOKEN`, redeploy, revoke the old one.
- **Suspected leak:** delete the key or revoke the token in GitHub first, then replace it. Nothing in the studio stores tokens, so nothing else needs cleaning.

## Audit retention

`content_audit_log` and `question_revisions` are append-only and are never pruned by any code. Keep them for the life of the product: they are the record of who changed what and why. If storage ever matters, export old rows to an encrypted archive before deleting them, which would need a migration and a founder decision. `source_import_runs` and `source_question_changes` are small and should be kept as well.

## Connecting real GitHub credentials (founder)

Not done; no credential exists. When the founder decides to:

1. GitHub → Settings → Developer settings → GitHub Apps → New. No webhook. Repository permissions: **Contents: Read-only** (Metadata: Read-only is added automatically). Nothing else.
2. Install it on **only** the content repository. Note the App ID and the installation ID (from the installation's URL).
3. Generate a private key. Store it in a password manager.
4. In Vercel, **Production** environment only:
   - `CONTENT_SOURCE_MODE=github`;
   - `CONTENT_SOURCE_REPOSITORY=<owner/name>`;
   - `GITHUB_APP_ID`, `GITHUB_APP_INSTALLATION_ID`;
   - `GITHUB_APP_PRIVATE_KEY` (newlines as `\n`).
   Leave previews unset: they are read-only anyway.
5. Apply the migration (below), redeploy, and open Content repository. The source line should say "the GitHub App (read-only)".

## Testing with a throwaway Supabase

- **Local, no account needed:** `npm run test:db` (`supabase/tests/run.sh`) starts a temporary PostgreSQL, applies every migration including this one, runs `access.sql` and `content_source.sql`, and deletes everything.
- **A full studio against a throwaway project:**
  1. Create a new Supabase project (not production).
  2. Apply all migrations.
  3. Create an admin user.
  4. In `.env.local`, set its URL and keys, `STUDIO_ALLOW_LOCAL_WRITES=true`, `CONTENT_SOURCE_MODE=local`, `CONTENT_SOURCE_REPOSITORY=<owner/name>` and `CONTENT_SOURCE_LOCAL_PATH=<clone>`.
  5. Run `npm run dev`, import a paper, edit a question, commit a change in the clone, import the new commit, and resolve the changes.
  6. Delete the project afterwards.

## Security and threat analysis

| Threat | Protection |
|---|---|
| Credential reaches the browser or the app | Server-only env vars; boundary test; build output checked (no adapter code in `.next/static`); Flutter has no access to the repository at all |
| Credential with more power than needed | GitHub App installation token requested for one repository and `contents: read`; any extra permission is refused |
| Tampered or partial content | Pinned SHA, manifest hashes on every file, content-repo CI, a figure hash checked again at accept time |
| Path tricks | Paths validated (`assertRepoPath`: relative, no `.` or `..` segments, a safe character set per segment, at most 300 characters); refs validated; `--end-of-options` for git |
| Disguised scans or archives in the repository | Content-repo validator sniffs content (PDF, ZIP, 7z, RAR, JPEG, TIFF, SQLite, PGP and age), finds embedded and base64 PDFs, checks PNGs for real headers and limits, and refuses the known exposed scan by hash |
| Overwriting reviewed work | Changes are recorded, never applied without a decision; approved papers refuse changes; revisions are append-only |
| Non-admin imports or decisions | Server action checks plus definer functions checking `is_admin_or_owner`; read-only deployments refuse all writes before Supabase is touched |
| Distribution without rights | Publish gate, failing closed; release-candidate manifests mark `distribution_eligible: false` |
| Denial of service by a huge file | 4 MB per-file cap, timeouts, bounded retries |
| Logs leaking content or tokens | Error bodies are never read; messages redacted; reports carry no question text |

**Audit findings to note:** addressed by migration `20261225000000` on `feature/production-hardening` (unapplied; DB-1 in [production-hardening.md](production-hardening.md)). Before it, `anon` had EXECUTE on `import_manual_questions`, `can_edit_question`, `revoke_review_assignment`, `refresh_extraction_job_progress` and `requeue_expired_extraction_pages`. Each checks the caller inside, so an anonymous call got nothing; the migration revokes them anyway and changes the defaults so new functions are not anon-executable. The new functions revoke `public` and `anon`.

## Founder decisions

1. **Rights.** Whether, and on what legal basis, any `public_exam_unverified` paper may be distributed through the new path. Until then the gate blocks all of them. The live 52 were published before this gate and are not affected by it.
2. **Round-3 English 2018:** publish it as `english-2018-natural_science-r3` (set `exam_round = 3` before its first publish), merge it, or leave it out.
3. **Publishing the 2014 physics figure fix** as 1.0.1 (adds three missing figures for students).
4. **Geography 2014 and 2015 figures:** redraw the 8 withheld figures without the scan, or keep the live packs as they are.
5. **SAT 2016 social science source quality** (typed from booklet 084 and checked against 088; Q28 dropped): accept it as is, or re-check it against another source.
6. **Push and GitHub settings:** pushing `main`, `feature/content-ci`, `fix/2014-physics-figure-names` and `docs/studio-pipeline` to the content repository, making `main` the default branch, and applying the rulesets in `GOVERNANCE.md`.
7. **Applying the migration** to production, and creating the GitHub App.
8. **Archived drafts.** Whether archiving a source-imported draft should release its paper key so the paper can be imported fresh. Today the key stays bound to the archived project.
9. **Manual uploads.** Whether the rights gate should also cover manual uploads. Today it does not, because manual papers have no recorded rights basis.

## Tests

| Command | What it covers | Result on 22 Dec 2026 |
|---|---|---|
| `npm test` (content-studio) | All Studio unit tests, including `content-source.test.ts` (adapter, manifest, hashes, outages, retries, rate limits, tokens), `content-pipeline.test.ts` (quality gate cases, rights, payload, import service with figure failures and integrity), `release-candidate.test.ts` (format, reproducibility, versions, skips, rights), `content-source-boundary.test.ts`, `read-only-mode.test.ts` (the new actions are guarded), `publish-flow.test.ts` (distribution gate and the manual path) | 460 / 460 pass |
| `npm run test:db` | `access.sql` (176 checks) and `content_source.sql` (85): first import, rollback, validation, idempotency, survival of reviewer edits, every kind of change, accept and reject, reorder, figures, append-only revisions, rights gate and exceptions, manual path, approved papers, authorization | all pass |
| `npm run typecheck`, `npm run lint`, `npm run build` | | clean; build succeeds |
| Release candidate at `0311cf8` and `cd339ef` | 52 packs, `validate_pack.py`, reproducibility, comparison with live | see "Reconciliation" |
| App import of all 52 candidate packs (content repo `tools/import_test.sh`, in a separate clone) | Real Dart import and checksum | 52 packs, 4,098 questions imported |
| `flutter test` (separate clone, this branch) | Whole app suite | 369 pass |
| Content repository: `tools/validate_content.py`, `tools/manifest.py check`, `python3 -m unittest discover -s tests` | Format, provenance, disguised scans | pass on both new branches |
