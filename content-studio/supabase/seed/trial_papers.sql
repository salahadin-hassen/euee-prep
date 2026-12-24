-- Trial allocation approved by the founder on 2026-12-24
-- (docs/access-control.md, "Trial allocation"): three free papers.
-- Not a migration. Applying it to production is a separate, approved step.
-- Every paper not listed here is paid. Safe to run again.
begin;
insert into public.paper_access_tiers (pack_id, tier, note) values
  ('mathematics-2016-natural_science', 'trial', '60 questions, 6 figures'),
  ('physics-2016-natural_science',     'trial', '60 questions, 7 figures'),
  ('geography-2016-social_science',    'trial', '100 questions, 6 figures')
on conflict (pack_id) do update set tier = excluded.tier, note = excluded.note, updated_at = now();
-- Stop, and change nothing, if any other paper is already free.
do $$
begin
  if (select count(*) from public.paper_access_tiers where tier = 'trial') <> 3 then
    raise exception 'another paper is marked free; expected exactly the three approved ones';
  end if;
end $$;
commit;
