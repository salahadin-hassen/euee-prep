-- Which sitting of a year's exam a paper is: 1 (or null) for the main
-- sitting, 2+ for a re-sit. Re-sits publish under "<pack_id>-r<n>" so they
-- never replace the main paper on students' phones
-- (docs/content-versioning.md). Nullable and additive: existing rows and the
-- current studio code keep working before and after this is applied.
alter table public.projects
  add column if not exists exam_round smallint
  check (exam_round is null or exam_round >= 1);
