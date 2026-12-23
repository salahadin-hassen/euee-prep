-- API role privileges (migration 20261225000000, finding DB-1). Run by run.sh
-- after the other blocks, against the same throwaway database. Each check
-- raises an exception on failure.

\set ON_ERROR_STOP 1
set client_min_messages = notice;

create function pg_temp.check(label text, ok boolean, detail text default '') returns void language plpgsql as $$
begin
  if not coalesce(ok, false) then raise exception 'FAIL %: %', label, detail; end if;
  raise notice 'ok  %', label;
end $$;

-- 1. No SECURITY DEFINER function in public is executable without sign-in.
select pg_temp.check('anon executes no SECURITY DEFINER function',
  not exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
              where n.nspname = 'public' and p.prosecdef and has_function_privilege('anon', p.oid, 'execute')),
  (select string_agg(p.proname, ', ') from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.prosecdef and has_function_privilege('anon', p.oid, 'execute')));

-- 2. No trigger function is directly executable by an API role.
select pg_temp.check('no API role executes a SECURITY DEFINER trigger function',
  not exists (select 1 from pg_proc p join pg_namespace n on n.oid = p.pronamespace
              where n.nspname = 'public' and p.prosecdef and p.prorettype = 'trigger'::regtype
                and (has_function_privilege('anon', p.oid, 'execute')
                     or has_function_privilege('authenticated', p.oid, 'execute'))),
  (select string_agg(p.proname, ', ') from pg_proc p join pg_namespace n on n.oid = p.pronamespace
   where n.nspname = 'public' and p.prosecdef and p.prorettype = 'trigger'::regtype
     and has_function_privilege('authenticated', p.oid, 'execute')));

-- 3. anon holds no privilege on any public table.
select pg_temp.check('anon holds no table privilege in public',
  not exists (select 1 from pg_class c join pg_namespace n on n.oid = c.relnamespace
              where n.nspname = 'public' and c.relkind in ('r', 'v', 'm', 'p')
                and (has_table_privilege('anon', c.oid, 'select') or has_table_privilege('anon', c.oid, 'insert')
                     or has_table_privilege('anon', c.oid, 'update') or has_table_privilege('anon', c.oid, 'delete'))),
  (select string_agg(c.relname, ', ') from pg_class c join pg_namespace n on n.oid = c.relnamespace
   where n.nspname = 'public' and c.relkind in ('r', 'v', 'm', 'p') and has_table_privilege('anon', c.oid, 'select')));

-- 4. Staff RPCs still work for signed-in users (the role check stays inside).
select pg_temp.check('signed-in users keep EXECUTE on the staff RPCs',
  has_function_privilege('authenticated', 'public.import_manual_questions(uuid, jsonb, text)', 'execute')
  and has_function_privilege('authenticated', 'public.revoke_review_assignment(uuid)', 'execute')
  and has_function_privilege('authenticated', 'public.can_edit_question(uuid)', 'execute'));

-- 5. An anonymous call is refused by privilege, before the function body runs.
do $$
declare msg text;
begin
  perform set_config('role', 'anon', true);
  begin
    perform public.revoke_review_assignment(gen_random_uuid());
    msg := 'no error';
  exception when insufficient_privilege then
    msg := sqlerrm;
  end;
  perform set_config('role', 'postgres', true);
  perform pg_temp.check('anon calling revoke_review_assignment gets permission denied', msg like 'permission denied for function%', msg);
end $$;

-- 6. Triggers still fire for a role that cannot execute the trigger function.
do $$
declare uid uuid := gen_random_uuid(); pid uuid; sid uuid := gen_random_uuid(); jid uuid; pg uuid; done int; st text;
begin
  insert into auth.users (id, email) values (uid, 'priv-owner@test');
  insert into public.projects (title, exam_year, subject, stream, created_by)
    values ('Privileges test', 2016, 'Physics', 'natural_science', uid) returning id into pid;
  insert into public.source_documents (id, project_id, storage_path, original_filename, mime_type, byte_size, sha256, uploaded_by)
    values (sid, pid, pid || '/' || sid || '/x.pdf', 'x.pdf', 'application/pdf', 10, repeat('a', 64), uid);
  insert into public.extraction_jobs (project_id, source_document_id, created_by, requested_pages, total_pages)
    values (pid, sid, uid, '[1]'::jsonb, 1) returning id into jid;

  perform set_config('role', 'service_role', true);
  insert into public.extraction_job_pages (job_id, pdf_page, status) values (jid, 1, 'completed') returning id into pg;
  select completed_pages into done from public.extraction_jobs where id = jid;
  perform set_config('role', 'postgres', true);
  perform pg_temp.check('the progress trigger still fires without EXECUTE on its function', done = 1, coalesce(done::text, 'null'));

  update public.extraction_job_pages set status = 'processing' where id = pg;
  update public.extraction_jobs set status = 'processing', lease_expires_at = now() - interval '1 minute' where id = jid;
  perform set_config('role', 'service_role', true);
  update public.extraction_jobs set updated_at = now() where id = jid;
  select status::text into st from public.extraction_job_pages where id = pg;
  perform set_config('role', 'postgres', true);
  perform pg_temp.check('the lease-requeue trigger still fires without EXECUTE on its function', st = 'queued', st);
end $$;

-- 6b. A job whose worker died can be reclaimed (finding DB-2), and the
-- counters stay right: one completed page, one requeued.
do $$
declare uid uuid := gen_random_uuid(); pid uuid; sid uuid := gen_random_uuid(); jid uuid;
        p1 uuid; p2 uuid; r jsonb; msg text; done int; failed int; st text;
begin
  insert into auth.users (id, email) values (uid, 'priv-worker@test');
  insert into public.projects (title, exam_year, subject, stream, created_by)
    values ('Reclaim test', 2016, 'Physics', 'natural_science', uid) returning id into pid;
  insert into public.source_documents (id, project_id, storage_path, original_filename, mime_type, byte_size, sha256, uploaded_by)
    values (sid, pid, pid || '/' || sid || '/y.pdf', 'y.pdf', 'application/pdf', 10, repeat('b', 64), uid);
  insert into public.extraction_jobs (project_id, source_document_id, created_by, requested_pages, total_pages)
    values (pid, sid, uid, '[1,2]'::jsonb, 2) returning id into jid;
  insert into public.extraction_job_pages (job_id, pdf_page, status) values (jid, 1, 'completed') returning id into p1;
  insert into public.extraction_job_pages (job_id, pdf_page, status) values (jid, 2, 'processing') returning id into p2;
  update public.extraction_jobs set status = 'processing', claimed_by = 'dead-worker',
    lease_expires_at = now() - interval '1 minute' where id = jid;

  perform set_config('role', 'service_role', true);
  perform set_config('request.jwt.claim.role', 'service_role', true);
  begin
    r := public.claim_extraction_job(jid, 'new-worker', 600);
    msg := 'claimed';
  exception when others then
    msg := sqlerrm;
  end;
  perform set_config('role', 'postgres', true);
  perform set_config('request.jwt.claim.role', '', true);
  perform pg_temp.check('a worker can reclaim a job whose lease expired', msg = 'claimed', msg);
  select status::text into st from public.extraction_job_pages where id = p2;
  perform pg_temp.check('the dead worker''s page is queued again', st = 'queued', st);
  select completed_pages, failed_pages into done, failed from public.extraction_jobs where id = jid;
  perform pg_temp.check('progress counters are unchanged by the requeue', done = 1 and failed = 0, done || '/' || failed);

  update public.extraction_job_pages set status = 'failed' where id = p2;
  select completed_pages, failed_pages into done, failed from public.extraction_jobs where id = jid;
  perform pg_temp.check('a page that fails is still counted', done = 1 and failed = 1, done || '/' || failed);
end $$;

-- 7. A function added later is not executable by anon unless a migration grants it.
create function public.privileges_probe() returns int language sql as 'select 1';
select pg_temp.check('a new function is not executable by anon by default',
  not has_function_privilege('anon', 'public.privileges_probe()', 'execute')
  and has_function_privilege('authenticated', 'public.privileges_probe()', 'execute'));
drop function public.privileges_probe();

-- 8. Operations status (OPS-1): administrators only, counts only.
do $$
declare admin_id uuid; reviewer_id uuid; r jsonb; msg text;
begin
  select id into admin_id from public.profiles where role = 'admin' order by id limit 1;
  select id into reviewer_id from public.profiles where role = 'reviewer' order by id limit 1;

  perform set_config('role', 'anon', true);
  begin perform public.operations_status(); msg := 'no error'; exception when others then msg := sqlerrm; end;
  perform set_config('role', 'postgres', true);
  perform pg_temp.check('anon cannot read the operations status', msg like 'permission denied%', msg);

  perform set_config('role', 'authenticated', true);
  perform set_config('request.jwt.claim.role', 'authenticated', true);
  perform set_config('request.jwt.claim.sub', reviewer_id::text, true);
  begin perform public.operations_status(); msg := 'no error'; exception when others then msg := sqlerrm; end;
  perform set_config('request.jwt.claim.sub', admin_id::text, true);
  r := public.operations_status();
  perform set_config('role', 'postgres', true);
  perform set_config('request.jwt.claim.sub', '', true);
  perform pg_temp.check('a reviewer cannot read the operations status', msg like 'Only administrators%', msg);
  perform pg_temp.check('an admin reads every section',
    r ?& array['payments', 'content', 'extraction', 'downloads_24h', 'security_7d', 'accounts'], r::text);
  perform pg_temp.check('free (trial) papers are counted', r->'content' ? 'trial_papers', r->>'content');
  perform pg_temp.check('payments waiting for review are counted',
    (r->'payments'->>'waiting')::int = (select count(*) from public.purchase_orders where status in ('submitted', 'under_review')),
    r->>'payments');
  perform pg_temp.check('the dead worker''s job shows as stuck',
    (r->'extraction'->>'stuck')::int = (select count(*) from public.extraction_jobs where status = 'processing' and lease_expires_at < now()),
    r->>'extraction');
  perform pg_temp.check('role changes this week are counted',
    (r->'security_7d'->>'role_changes')::int >= 1, r->>'security_7d');
  perform pg_temp.check('the status holds no email, transaction reference or payer name',
    r::text !~ '@' and r::text !~ '(ABC123|CONC00|Abebe)', r::text);
end $$;

\echo 'all privilege checks passed'
