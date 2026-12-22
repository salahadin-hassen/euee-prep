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
4. **Answers carry over.** Attempts are append-only and point at the old question rows. `VersionAliases` (`lib/features/progress/domain/models/study_overview.dart`) maps each old question to the question in the newest version with the same `packLocalId` (the stable `<pack id>-q<n>`), and each old exam to the newest exam. Progress, the mistakes list, "continue paper" and saved questions all go through this mapping. A question the update removed keeps its own id and stays in history.

### Limits

- If an update **reorders** questions, the ids shift with the order, and answers map to whichever question now has that number. Editors should correct questions in place and not reorder a published paper. If a reorder is ever needed, publish it as a new paper.
- Old versions are never removed from the phone. Each version of a 60-question paper is under 1 MB without images, so this is acceptable for now. A clean-up job would also have to move attempts, so it was left out.

## Tests

- Studio: `content-studio/tests/pack-versioning.test.ts` (version order, fingerprint, next version, ZIP read-back, newest-per-pack, pack id and collisions) and `tests/export.test.ts` (version passed into the pack).
- App: `test/features/progress/study_overview_test.dart` (pack updates group), `test/features/content/content_pack_validator_test.dart`, `test/features/content/content_import_service_test.dart` (versions coexist, failed import changes nothing), `test/features/exams/paper_download_service_test.dart` (update, failed update, dropped connection).
