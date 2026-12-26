-- Trial allocation (docs/access-control.md, "Trial allocation"): four free
-- papers, two subjects for each stream. Three were approved on 2026-12-24;
-- Mathematics for social science was proposed on 2026-12-26 and still needs
-- the founder's yes before this is applied.
-- Not a migration. Applying it to production is a separate, approved step.
-- Every paper not listed here is paid. Safe to run again.
begin;
insert into public.paper_access_tiers (pack_id, tier, note) values
  ('mathematics-2016-natural_science', 'trial', '60 questions, 6 figures'),
  ('mathematics-2016-social_science',  'trial', '60 questions, 2 figures'),
  ('physics-2016-natural_science',     'trial', '60 questions, 7 figures'),
  ('geography-2016-social_science',    'trial', '100 questions, 6 figures')
on conflict (pack_id) do update set tier = excluded.tier, note = excluded.note, updated_at = now();
-- Stop, and change nothing, if any other paper is already free.
do $$
begin
  if (select count(*) from public.paper_access_tiers where tier = 'trial') <> 4 then
    raise exception 'another paper is marked free; expected exactly the four listed ones';
  end if;
end $$;
commit;
