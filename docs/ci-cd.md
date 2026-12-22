# CI/CD: what runs, what it may touch, how to release and roll back

Verification and deployment are separate. No workflow in this repository deploys the studio, applies a migration, publishes a pack or writes production data. Vercel deploys the studio from Git on its own; database changes and content publication are manual, founder-approved steps (below).

## Workflows

| Workflow | Runs on | Needs secrets | Touches production |
|---|---|---|---|
| `app.yml`, job **Flutter analyze and test** | every pull request; pushes to `master`, `release-prep` | no | no |
| `app.yml`, job **Android release build** | same | no (debug-signed: proves the release build, never uploadable) | no |
| `app.yml`, job **Signed Play bundle** | manual only, in the `play-release` environment | upload key, from that environment | no (produces an artifact; uploading to Play is manual) |
| `studio.yml`, job **Studio tests, typecheck, lint and build** | every pull request; pushes to `master` | no (placeholder public values) | no |
| `studio.yml`, job **Database access, content-source, privilege and payment-race checks** | same | no (throwaway PostgreSQL on the runner) | no |
| `studio.yml`, job **Secrets, exam material and dependencies** | same | no | no |
| `production-canary.yml` | daily 05:17 UTC, manual | no | reads the public catalog and one pack; writes nothing |
| `euee-extraction-worker.yml` | daily, manual | Gemini key, worker secret | yes: writes extraction results for queued jobs (existing; unchanged apart from pinning) |

All third-party actions are pinned to a full commit SHA, with the release tag in a comment. Every workflow starts from `permissions: contents: read` and checks out without persisting the token. Pull requests use `pull_request`, never `pull_request_target`, so code from a pull request runs with no secrets and a read-only token.

### Updating a pinned action

```bash
gh api repos/actions/checkout/commits/v4 --jq .sha   # then replace the SHA and the tag comment
```

Update one action at a time, on a branch, and let CI run.

## Required checks (founder: Settings → Rules → Rulesets → `master`)

Require a pull request, block force pushes and deletion, and require these checks:

- `Flutter analyze and test`
- `Android release build`
- `Studio tests, typecheck, lint and build`
- `Database access, content-source, privilege and payment-race checks`
- `Secrets, exam material and dependencies`

The private content repository has its own: `validate` (see its `GOVERNANCE.md`).

## Environments (founder: Settings → Environments)

| Environment | Protection | Holds |
|---|---|---|
| `play-release` | required reviewer: the founder; deployment branches: `master` and `release-prep` only | `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEY_PROPERTIES` (move them here from repository secrets, then delete the repository copies) |

Vercel's own environments (Production, Preview) are configured in Vercel, not here: see "Staging" in [production-hardening.md](production-hardening.md).

## Releasing

### Studio (Vercel)
1. Merge an approved pull request into `master` with every check green.
2. Vercel builds the production deployment. Watch it in Vercel → Deployments.
3. Run `production-canary.yml` by hand (Actions → Production canary → Run workflow).
4. Open the studio, sign in, and look at Operations.

### Database migrations (Supabase)
Never from CI. In order, one at a time, as in [security-migrations.md](security-migrations.md):
1. Back up first (Database → Backups, or `pg_dump` of the production connection string to an encrypted file).
2. Apply the migration in the SQL editor or with `supabase db push` from a reviewed `master`.
3. Run the verification query written in the migration's section of the docs.
4. If the CLI is used later, mark the version applied: `supabase migration repair --status applied <version>`.

### Android app
1. Run `app.yml` by hand on `master` (Actions → App → Run workflow). The bundle job waits for the founder's approval in `play-release`.
2. Download `euee-prep-aab`, upload it to Play Console's internal testing track, then promote it by staged rollout.

### Content packs
Through the studio only: review, rights gate, release candidate, publish. See [content-pipeline.md](content-pipeline.md).

## Rolling back

| What | How | Time |
|---|---|---|
| Studio | Vercel → Deployments → previous good deployment → Promote to Production | minutes |
| A feature switch | Unset `PAPER_ACCESS_MODE` (all papers open) or disable payment methods in the studio | minutes |
| A migration | Migrations are additive; switch the feature off instead of dropping objects. Privilege-only migrations have explicit reverse SQL in [production-hardening.md](production-hardening.md#rollback-sql) | minutes |
| A published pack | Publish the previous content as a higher version (students update forward); never delete a version students hold | an hour |
| An app release | Halt the staged rollout in Play Console; ship a fixed build with a higher version code | hours to days (Play review) |
