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

-- 6b. The retired extraction tool: nothing outside the database can use it.
select pg_temp.check('extraction functions are closed to every API role', not exists (
  select 1 from pg_proc p, unnest(array['anon', 'authenticated', 'service_role']) r
  where p.pronamespace = 'public'::regnamespace and has_function_privilege(r, p.oid, 'execute')
    and p.proname in ('create_source_document', 'create_extraction_job', 'cancel_extraction_job', 'can_upload_source_document',
      'claim_extraction_job', 'claim_next_extraction_job', 'renew_extraction_job_lease', 'record_extraction_page_started',
      'record_extraction_page_result', 'record_extraction_page_failure', 'complete_extraction_job', 'promote_extraction_questions')));

-- 6c. Final state of tables, whatever any single migration says.
select pg_temp.check('every public table has row level security', not exists (
  select 1 from pg_class c where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'p') and not c.relrowsecurity),
  (select string_agg(relname, ', ') from pg_class c where c.relnamespace = 'public'::regnamespace and c.relkind in ('r', 'p') and not c.relrowsecurity));
select pg_temp.check('signed-in people cannot write papers, members, assignments or the audit trail directly', not exists (
  select 1 from unnest(array['projects', 'project_members', 'audit_events', 'review_assignments', 'notifications', 'manual_imports', 'source_documents', 'extraction_jobs']) t, unnest(array['insert', 'update', 'delete']) a
  where has_table_privilege('authenticated', 'public.' || t, a)));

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
  perform pg_temp.check('role changes this week are counted',
    (r->'security_7d'->>'role_changes')::int >= 1, r->>'security_7d');
  perform pg_temp.check('the status holds no email, transaction reference or payer name',
    r::text !~ '@' and r::text !~ '(ABC123|CONC00|Abebe)', r::text);
end $$;

\echo 'all privilege checks passed'
