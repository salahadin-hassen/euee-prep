# Content versioning

How a past paper keeps one identity for its whole life, how a corrected paper reaches students, and why their answers survive the update.

## Identity

Every paper has a **pack id**, made by `packIdFor` in `content-studio/lib/export-pack.ts`:

```
<subject-slug>-<exam-year>-<stream>          main sitting   biology-2017-natural_science
<subject-slug>-<exam-year>-<stream>-r<n>     re-sit (n ≥ 2) biology-2017-natural_science-r2
```

- The main sitting has no suffix. That matches every pack id already published and already on students' phones, so nothing installed changes identity.
- The round comes from `projects.exam_round`, which migration `content-studio/supabase/migrations/20261222000000_exam_round.sql` adds. **This migration has not been applied.** Until it is, every paper counts as round 1. The publish action reads the project with `select("*")`, so it works both before and after the migration.
- Question ids inside a pack are `<pack id>-q<n>`, where n is the question's position. They stay the same across versions as long as the questions keep their order.

### The re-sit migration

Tested on a local copy of the schema with existing data (22 Dec):

- It only adds a nullable `smallint` column with a `>= 1` check. Existing rows get `null`, which counts as the main sitting, so their pack ids don't change. A round of 0 is refused. Running it twice does nothing.
- **Before it is applied:** the studio works as now. Every paper is round 1, and the collision guard refuses a second paper with the same subject, year and stream.
- **After it is applied:** nothing changes until someone sets a round. There is no field for it in the studio yet (`create_project` doesn't take one), so a re-sit needs `update projects set exam_round = 2 where id = '…'` in the SQL editor before its first publish. Add a form field when the first re-sit paper arrives.
- **App compatibility:** the app treats `…-r2` as an ordinary new pack id. No app change is needed.
- **Never change the round of a paper that's already published.** Its pack id would change, and students would see it as a new paper while the old one stays installed.

### Collision guard

Before publishing, the studio loads every project with the same exam year and refuses to publish if another project would get the same pack id (`packIdCollisions`). Without this guard, a second Biology 2017 natural-science paper would be published as a new *version* of the first and would replace it on students' phones. The error tells the admin to mark one paper as a re-sit or to merge the two.

## Versions

Versions are `MAJOR.MINOR.PATCH`. The rules live in `content-studio/lib/pack-versioning.ts`:

| Situation when an admin presses Publish | Result |
|---|---|
| The pack id has never been published | `1.0.0` |
| The content matches the newest published version | Nothing is uploaded and no row is written. The newest version stays live. |
| The content differs from the newest published version | The next patch version (`1.0.3` → `1.0.4`), stored **beside** the older versions |
| The newest published ZIP can't be read | Treated as changed, so the next patch version. A needless bump is harmless; overwriting a published version with different content is not. |

"Content" means everything in the pack except `generated_at`, `pack_version` and `checksum`, fingerprinted with SHA-256 over canonical (key-sorted) JSON.

The previous behaviour hard-coded `1.0.0` and overwrote the published ZIP in place. That meant a correction never reached a phone that already had the paper, and the catalog's version stopped matching what was installed.

### Catalog

`GET /api/published-papers` returns only the newest version of each pack id (`latestPerPack`). Older rows and ZIPs stay in Supabase as the record of what was published. Nothing is deleted.

### Validation in the app

`ContentPackValidator` rejects a pack whose `pack_version` is not `MAJOR.MINOR.PATCH`, because update checks compare versions number by number. It also rejects duplicate question numbers, duplicate question ids, out-of-range answer keys, empty prompts or choices, fewer than two choices, bad image data and a wrong question count. The checksum is recomputed on the device and must match.

## Updates on the phone

1. The Subjects screen compares the installed version with the catalog's (`PaperInstallStatus.compute`) and shows **Update** when the catalog's is newer.
2. The update downloads and imports in a single database transaction. A failed or interrupted update leaves the installed version untouched (tested).
3. The new version is stored beside the old one as a new pack, with new exam and question rows (Decision 034). Screens show the newest version.
4. **Answers carry over.** Attempts are append-only and point at the old question rows. `VersionAliases` (`lib/features/progress/domain/models/study_overview.dart`) maps each old question to the question in the newest version with the same `packLocalId` (the stable `<pack id>-q<n>`), and each old exam to the newest exam. Progress, the mistakes list, "continue paper" and saved questions all go through this mapping. Each answer is marked again by the newest version's key and follows its option when the options were reordered; `question_links` remembers the comparison (Decision 066). An answer no longer counts when the question was reworded or its option is gone, and the question is open again. The result of a timed exam never changes. A question the update removed keeps its own id and stays in history.

### Limits

- If an update **reorders** questions, the ids shift with the order, and an answer maps to whichever question now has that number. Its text is different, so the answer is dropped. Editors should correct questions in place and not reorder a published paper. If a reorder is ever needed, publish it as a new paper.
- Old versions are never removed from the phone. Each version of a 60-question paper is under 1 MB without images, so this is acceptable for now. A clean-up job would also have to move attempts, so it was left out.

## Never add a field to content-pack.json casually

The app computes the checksum from its typed model, so it covers only the fields that app version knows. The studio computes it over the whole JSON it writes. Adding any field makes every installed app reject the pack as a checksum mismatch. Put new data in a separate ZIP entry or in the catalog, or raise `minimum_app_version` together with the field.

## Tests

- Studio: `content-studio/tests/publish-flow.test.ts`, the whole publish flow against an in-memory Supabase stand-in (first publish, unchanged republish writes nothing, a correction becomes 1.0.1 beside 1.0.0 with the same question ids, unreadable previous ZIP, collision refused, re-sit pack id, unapproved paper refused). There is no staging Supabase project, so this and the local schema tests are the end-to-end checks.
- Studio: `content-studio/tests/pack-versioning.test.ts` (version order, fingerprint, next version, ZIP read-back, newest-per-pack, pack id and collisions) and `tests/export.test.ts` (version passed into the pack).
- App: `test/features/progress/corrections_and_results_test.dart` (corrections, exam results), `test/features/progress/study_overview_test.dart` (pack updates group), `test/features/content/content_pack_validator_test.dart`, `test/features/content/content_import_service_test.dart` (versions coexist, failed import changes nothing), `test/features/exams/paper_download_service_test.dart` (update, failed update, dropped connection).
