-- Checks after the upgrade rehearsal (upgrade-rehearsal.sh): production-shaped
-- rows written by the old functions still work with the new ones.

\set ON_ERROR_STOP 1
set client_min_messages = notice;

create function pg_temp.check(label text, ok boolean, detail text default '') returns void language plpgsql as $$
begin
  if not coalesce(ok, false) then raise exception 'FAIL %: %', label, detail; end if;
  raise notice 'ok  %', label;
end $$;
create function pg_temp.note(label text) returns void language plpgsql as $$
begin raise notice 'NOTE %', label; end $$;
create function pg_temp.as_user(uid uuid) returns void language plpgsql as $$
begin
  perform set_config('role', 'authenticated', true);
  perform set_config('request.jwt.claim.sub', uid::text, true);
  perform set_config('request.jwt.claim.role', 'authenticated', true);
end $$;

-- The catalog students download from is intact.
select pg_temp.check('the 52 published packs are still listed', (select count(*) from public.published_papers) = 52);

-- Tiers: the lifetime-unlock schema treats an unlisted paper as paid. Harmless
-- while PAPER_ACCESS_MODE is unset; with it set to tiered, every paper without
-- a tier row needs the unlock.
select pg_temp.note(format('after the upgrade %s of 52 live packs have a tier row (trial or paid); the rest count as paid in tiered mode',
  (select count(*) from public.published_papers p where exists (select 1 from public.paper_access_tiers t where t.pack_id = p.pack_id))));

-- Accounts that signed themselves up under the old rule keep the reviewer role.
select pg_temp.note(format('%s reviewer account(s) have no assignment and no project membership: review them with upgrade/account-audit.sql',
  (select count(*) from public.profiles p where p.role = 'reviewer'
     and not exists (select 1 from public.review_assignments a where a.reviewer_id = p.id)
     and not exists (select 1 from public.project_members m where m.user_id = p.id))));
insert into auth.users (id, email) values ('0e000000-0000-0000-0000-0000000000f1', 'rehearsal-after@example.invalid');
select pg_temp.check('new sign-ups after the upgrade get pending, not reviewer',
  (select role::text from public.profiles where id = '0e000000-0000-0000-0000-0000000000f1') = 'pending');

-- Work in progress continues: the paper waiting for approval can be approved,
-- the approved one is untouched, the dead worker's job can be reclaimed.
do $$
declare p uuid; st text; r jsonb; msg text;
begin
  select id into p from public.projects where title = 'Rehearsal Biology';
  perform pg_temp.as_user('0e000000-0000-0000-0000-00000000000b');
  perform public.approve_project(p);
  perform set_config('role', 'postgres', true);
  select status::text into st from public.projects where id = p;
  perform pg_temp.check('a paper reviewed before the upgrade can be approved after it', st = 'approved', st);
  perform pg_temp.check('the paper approved before the upgrade is still approved with 12 verified questions',
    (select count(*) from public.questions q join public.projects pr on pr.id = q.project_id
     where pr.title = 'Rehearsal Physics' and pr.status = 'approved' and q.status = 'verified') = 12);

  perform set_config('role', 'service_role', true);
  perform set_config('request.jwt.claim.role', 'service_role', true);
  begin
    r := public.claim_extraction_job((select id from public.extraction_jobs where claimed_by = 'rehearsal-dead-worker'), 'rehearsal-new-worker', 600);
    msg := 'claimed';
  exception when others then msg := sqlerrm; end;
  perform set_config('role', 'postgres', true);
  perform set_config('request.jwt.claim.role', '', true);
  perform pg_temp.check('the job stuck before the upgrade is reclaimed after it', msg = 'claimed', msg);
end $$;

select pg_temp.check('audit history from before the upgrade is kept',
  (select count(*) from public.audit_events where action like 'project.%' or action like 'question.%' or action like 'review%') > 0);

\echo 'all post-upgrade checks passed'
