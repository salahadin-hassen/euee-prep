-- RECOMMENDED trial allocation (docs/access-control.md, "Trial papers").
-- Not a migration: apply only after the founder approves the list.
-- One complete 2016 paper per subject per stream (12 of 52 papers). Every
-- paper not listed here is paid.
insert into public.paper_access_tiers (pack_id, tier, note) values
  ('biology-2016-natural_science',     'trial', '100/100 questions'),
  ('chemistry-2016-natural_science',   'trial', '80/80'),
  ('physics-2016-natural_science',     'trial', '60/60'),
  ('mathematics-2016-natural_science', 'trial', '60/60'),
  ('english-2016-natural_science',     'trial', '100/100'),
  ('sat-2016-natural_science',         'trial', '60/60'),
  ('economics-2016-social_science',    'trial', '80/80'),
  ('geography-2016-social_science',    'trial', '100/100'),
  ('history-2016-social_science',      'trial', '100/100'),
  ('mathematics-2016-social_science',  'trial', '60/60'),
  ('english-2016-social_science',      'trial', '100/100'),
  ('sat-2016-social_science',          'trial', '59 questions; confirm against the scan before approving')
on conflict (pack_id) do update set tier = excluded.tier, note = excluded.note, updated_at = now();
