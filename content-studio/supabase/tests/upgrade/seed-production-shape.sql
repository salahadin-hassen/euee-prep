-- Production-shaped data for the upgrade rehearsal (upgrade-rehearsal.sh).
-- Written against the schema production runs (production-version),
-- through the same RPCs the studio calls, as the users who would call them.
-- Invented placeholder content only; no exam material, no real accounts.

\set ON_ERROR_STOP 1
set client_min_messages = warning;

create function pg_temp.as_user(uid uuid) returns void language plpgsql as $$
begin
  perform set_config('role', 'authenticated', false);
  perform set_config('request.jwt.claim.sub', uid::text, false);
  perform set_config('request.jwt.claim.role', 'authenticated', false);
end $$;
create function pg_temp.as_postgres() returns void language plpgsql as $$
begin
  perform set_config('role', 'postgres', false);
  perform set_config('request.jwt.claim.sub', '', false);
  perform set_config('request.jwt.claim.role', '', false);
end $$;
grant execute on function pg_temp.as_user(uuid), pg_temp.as_postgres() to authenticated;

-- Staff, created the way production creates them: a sign-up row in auth.users,
-- whose trigger makes a profile.
insert into auth.users (id, email) values
  ('0e000000-0000-0000-0000-00000000000a', 'rehearsal-owner@example.invalid'),
  ('0e000000-0000-0000-0000-00000000000b', 'rehearsal-admin@example.invalid'),
  ('0e000000-0000-0000-0000-00000000000c', 'rehearsal-reviewer1@example.invalid'),
  ('0e000000-0000-0000-0000-00000000000d', 'rehearsal-reviewer2@example.invalid'),
  ('0e000000-0000-0000-0000-00000000000e', 'rehearsal-stranger@example.invalid');  -- self sign-up, never assigned
update public.profiles set role = 'owner' where id = '0e000000-0000-0000-0000-00000000000a';
update public.profiles set role = 'admin' where id = '0e000000-0000-0000-0000-00000000000b';
-- Said outright: which role a new sign-up gets depends on the version applied.
update public.profiles set role = 'reviewer' where id in ('0e000000-0000-0000-0000-00000000000c', '0e000000-0000-0000-0000-00000000000d', '0e000000-0000-0000-0000-00000000000e');

-- Three papers: one approved, one in review with an assignment, one draft.
do $$
declare
  admin uuid := '0e000000-0000-0000-0000-00000000000b';
  rev uuid := '0e000000-0000-0000-0000-00000000000c';
  p uuid; q uuid; i int; k int; titles text[] := array['Rehearsal Physics', 'Rehearsal Biology', 'Rehearsal Chemistry'];
begin
  for k in 1..3 loop
    perform pg_temp.as_user(admin);
    p := public.create_project(titles[k], 2016, split_part(titles[k], ' ', 2), 'natural_science');
    for i in 1..12 loop
      q := public.create_question(p, i, format('Placeholder question %s.%s?', k, i),
             jsonb_build_array('alpha', 'beta', 'gamma', 'delta'), 'alpha', format('Placeholder explanation %s.%s.', k, i));
    end loop;
    if k <= 2 then
      perform public.assign_reviewer(p, rev, 1, 12);
      perform pg_temp.as_user(rev);
      for q in select id from public.questions where project_id = p order by order_index loop
        perform public.verify_question(q, 'alpha');
      end loop;
    end if;
    if k = 1 then
      perform pg_temp.as_user(admin);
      perform public.approve_project(p);
    end if;
  end loop;
  perform pg_temp.as_postgres();
end $$;

-- The live catalog: 52 published packs, as production holds them.
insert into public.published_papers (pack_id, subject_slug, subject_title, stream, year, title, question_count,
                                     pack_version, size_bytes, storage_path, published_at, minimum_app_version)
select format('subject%s-%s-%s', n % 13, 2014 + n % 5, case when n % 2 = 0 then 'natural_science' else 'social_science' end),
       format('subject%s', n % 13), format('Subject %s', n % 13),
       case when n % 2 = 0 then 'natural_science' else 'social_science' end,
       2014 + n % 5, format('Rehearsal paper %s', n), 60 + n, '1.0.0', 100000 + n,
       format('subject%s-%s/1.0.0.zip', n, 2014 + n % 5), now() - interval '30 days', '1.0.0'
from generate_series(1, 52) n;

-- Studio notifications and a running extraction job whose worker died.
do $$
declare admin uuid := '0e000000-0000-0000-0000-00000000000b'; p uuid; s uuid := gen_random_uuid(); j uuid;
begin
  select id into p from public.projects where title = 'Rehearsal Chemistry';
  insert into public.source_documents (id, project_id, storage_path, original_filename, mime_type, byte_size, sha256, uploaded_by)
    values (s, p, p || '/' || s || '/rehearsal.pdf', 'rehearsal.pdf', 'application/pdf', 1000, repeat('c', 64), admin);
  insert into public.extraction_jobs (project_id, source_document_id, created_by, requested_pages, total_pages)
    values (p, s, admin, '[1,2]', 2) returning id into j;
  insert into public.extraction_job_pages (job_id, pdf_page, status) values (j, 1, 'completed'), (j, 2, 'processing');
  update public.extraction_jobs set status = 'processing', claimed_by = 'rehearsal-dead-worker',
    lease_expires_at = now() - interval '10 minutes' where id = j;
end $$;

\echo 'seeded production-shaped data'
