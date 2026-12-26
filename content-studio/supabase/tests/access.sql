-- Access-boundary and audit assertions for the studio database.
-- Run by run.sh against a throwaway database with every migration applied.
-- Every check raises an exception on failure (psql runs with ON_ERROR_STOP).

\set ON_ERROR_STOP 1
set client_min_messages = warning;
-- Hosted Supabase refuses every direct delete on storage.objects unless this is
-- set. Lift that guard here so the delete checks test our own policies.
set storage.allow_delete_query = 'true';

-- ── Fixtures ─────────────────────────────────────────────────────────────
-- Accounts go through the real sign-up trigger; the paper through the real
-- admin functions.
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'admin@test'),
  ('00000000-0000-0000-0000-00000000000b', 'signup@test'),
  ('00000000-0000-0000-0000-00000000000c', 'reviewer@test');
update public.profiles set role = 'owner' where id = '00000000-0000-0000-0000-00000000000a';
-- Self-signups now start as 'pending'; the owner vets the reviewer.
update public.profiles set role = 'reviewer' where id = '00000000-0000-0000-0000-00000000000c';

create function pg_temp.as_user(uid text) returns void language plpgsql as $$
begin
  if uid = 'owner' then
    perform set_config('role', 'postgres', true);
    perform set_config('request.jwt.claim.sub', '', true);
    perform set_config('request.jwt.claim.role', '', true);
  elsif uid = 'no-user' then
    -- a signed-in role with no user id: must never pass a "same user" check
    perform set_config('role', 'authenticated', true);
    perform set_config('request.jwt.claim.sub', '', true);
    perform set_config('request.jwt.claim.role', 'authenticated', true);
  elsif uid = 'service-no-claim' then
    -- service role reached with a key whose JWT carries no role claim
    perform set_config('role', 'service_role', true);
    perform set_config('request.jwt.claim.sub', '', true);
    perform set_config('request.jwt.claim.role', '', true);
  elsif uid = 'service' then
    perform set_config('role', 'service_role', true);
    perform set_config('request.jwt.claim.sub', '', true);
    perform set_config('request.jwt.claim.role', 'service_role', true);
  elsif uid is null then
    perform set_config('role', 'anon', true);
    perform set_config('request.jwt.claim.sub', '', true);
    perform set_config('request.jwt.claim.role', 'anon', true);
  else
    perform set_config('role', 'authenticated', true);
    perform set_config('request.jwt.claim.sub', uid, true);
    perform set_config('request.jwt.claim.role', 'authenticated', true);
  end if;
end $$;

begin;
select pg_temp.as_user('00000000-0000-0000-0000-00000000000a');
select public.create_project('Biology 2017', 2017, 'Biology', 'natural_science') as pid \gset
select public.create_question(:'pid', 0, 'Q1?', '["a","b","c","d"]'::jsonb, 'a', 'because') as qid \gset
select public.assign_reviewer(:'pid', '00000000-0000-0000-0000-00000000000c', null, null);
commit;
reset role;
insert into public.published_papers (pack_id, subject_slug, subject_title, stream, year, title,
  question_count, pack_version, size_bytes, storage_path, minimum_app_version)
values ('biology-2017-natural_science', 'biology', 'Biology', 'natural_science', 2017, 'Biology 2017',
  1, '1.0.0', 100, 'biology-2017-natural_science/1.0.0.zip', '1.0.0');
insert into storage.objects (bucket_id, name) values ('published-papers', 'biology-2017-natural_science/1.0.0.zip');

-- probe(persona uid, statement) → 'allowed:<rows>' or 'denied:<message>'; always rolled back.
create function pg_temp.probe(uid text, stmt text) returns text language plpgsql as $$
declare n bigint; msg text;
begin
  begin
    perform pg_temp.as_user(uid);
    execute stmt;
    get diagnostics n = row_count;
    raise exception 'PROBE_OK:%', n;
  exception when others then
    msg := sqlerrm;
  end;
  if msg like 'PROBE_OK:%' then return 'allowed:' || substr(msg, 10); end if;
  return 'denied:' || msg;
end $$;

create function pg_temp.expect(label text, got text, pattern text) returns void language plpgsql as $$
begin
  if got is null or got !~ pattern then
    raise exception 'FAIL %: expected %, got %', label, pattern, coalesce(got, 'null');
  end if;
  raise notice 'ok  %', label;
end $$;

set client_min_messages = notice;

-- ── Published content: only admins may touch it ──────────────────────────
\set ANON null
\set SIGNUP '''00000000-0000-0000-0000-00000000000b'''
\set REVIEWER '''00000000-0000-0000-0000-00000000000c'''
\set ADMIN '''00000000-0000-0000-0000-00000000000a'''

select pg_temp.expect('anon cannot read the catalog table', pg_temp.probe(null, 'select * from public.published_papers'), '^denied');
select pg_temp.expect('sign-up sees no catalog rows', pg_temp.probe(:SIGNUP, 'select * from public.published_papers'), '^allowed:0$');
select pg_temp.expect('reviewer sees no catalog rows', pg_temp.probe(:REVIEWER, 'select * from public.published_papers'), '^allowed:0$');
select pg_temp.expect('sign-up cannot publish', pg_temp.probe(:SIGNUP,
  $q$insert into public.published_papers (pack_id, subject_slug, subject_title, stream, year, title, question_count, pack_version, size_bytes, storage_path, minimum_app_version) values ('x','x','x','natural_science',2017,'x',1,'9.9.9',1,'x/9.9.9.zip','1.0.0')$q$), '^denied');
select pg_temp.expect('reviewer cannot publish', pg_temp.probe(:REVIEWER,
  $q$insert into public.published_papers (pack_id, subject_slug, subject_title, stream, year, title, question_count, pack_version, size_bytes, storage_path, minimum_app_version) values ('x','x','x','natural_science',2017,'x',1,'9.9.9',1,'x/9.9.9.zip','1.0.0')$q$), '^denied');
select pg_temp.expect('reviewer cannot change catalog rows', pg_temp.probe(:REVIEWER, $q$update public.published_papers set title = 'x'$q$), '^(allowed:0|denied)');
select pg_temp.expect('reviewer cannot delete catalog rows', pg_temp.probe(:REVIEWER, 'delete from public.published_papers'), '^(allowed:0|denied)');
select pg_temp.expect('anon cannot list paper ZIPs', pg_temp.probe(null, $q$select * from storage.objects where bucket_id = 'published-papers'$q$), '^allowed:0$');
select pg_temp.expect('reviewer cannot replace a paper ZIP', pg_temp.probe(:REVIEWER, $q$update storage.objects set metadata = '{}' where bucket_id = 'published-papers'$q$), '^allowed:0$');
select pg_temp.expect('reviewer cannot delete a paper ZIP', pg_temp.probe(:REVIEWER, $q$delete from storage.objects where bucket_id = 'published-papers'$q$), '^allowed:0$');
select pg_temp.expect('reviewer cannot upload a paper ZIP', pg_temp.probe(:REVIEWER, $q$insert into storage.objects (bucket_id, name) values ('published-papers', 'biology-2017-natural_science/1.0.1.zip')$q$), '^denied');
select pg_temp.expect('admin can publish', pg_temp.probe(:ADMIN,
  $q$insert into public.published_papers (pack_id, subject_slug, subject_title, stream, year, title, question_count, pack_version, size_bytes, storage_path, minimum_app_version) values ('x','x','x','natural_science',2017,'x',1,'9.9.9',1,'x/9.9.9.zip','1.0.0')$q$), '^allowed:1$');

-- ── Drafts and accounts ──────────────────────────────────────────────────
select pg_temp.expect('anon cannot read draft questions', pg_temp.probe(null, 'select * from public.questions'), '^(allowed:0|denied)');
select pg_temp.expect('sign-up cannot read draft questions', pg_temp.probe(:SIGNUP, 'select * from public.questions'), '^allowed:0$');
select pg_temp.expect('reviewer reads only assigned questions', pg_temp.probe(:REVIEWER, 'select * from public.questions'), '^allowed:1$');
select pg_temp.expect('sign-up cannot read projects', pg_temp.probe(:SIGNUP, 'select * from public.projects'), '^allowed:0$');
select pg_temp.expect('sign-up cannot promote itself', pg_temp.probe(:SIGNUP, $q$update public.profiles set role = 'admin' where id = auth.uid()$q$), '^allowed:0$');
select pg_temp.expect('reviewer cannot promote itself', pg_temp.probe(:REVIEWER, $q$update public.profiles set role = 'admin' where id = auth.uid()$q$), '^allowed:0$');
select pg_temp.expect('sign-up cannot read other profiles', pg_temp.probe(:SIGNUP, 'select * from public.profiles'), '^allowed:1$');
select pg_temp.expect('sign-up cannot edit a question', pg_temp.probe(:SIGNUP, format($q$select public.edit_question(%L,'x','["a","b","c","d"]'::jsonb,'b','x')$q$, :'qid')), '^denied');
select pg_temp.expect('sign-up cannot verify a question', pg_temp.probe(:SIGNUP, format($q$select public.verify_question(%L,'a')$q$, :'qid')), '^denied');
select pg_temp.expect('sign-up cannot assign itself', pg_temp.probe(:SIGNUP, format($q$select public.assign_reviewer(%L, auth.uid(), null, null)$q$, :'pid')), '^denied');
select pg_temp.expect('sign-up cannot upload a source PDF', pg_temp.probe(:SIGNUP, format($q$insert into storage.objects (bucket_id, name) values ('source-pdfs', %L)$q$, :'pid' || '/x/x.pdf')), '^denied');
select pg_temp.expect('sign-up cannot start extraction', pg_temp.probe(:SIGNUP, format($q$select public.create_extraction_job(%L, gen_random_uuid(), '[1]'::jsonb)$q$, :'pid')), '^denied');

-- ── Notifications (S-11, migration 20261222000001) ───────────────────────
select pg_temp.expect('sign-up cannot notify the admin', pg_temp.probe(:SIGNUP, format($q$select public.create_notification(%L, %L, null, 'extraction_started', 'x', 'y')$q$, '00000000-0000-0000-0000-00000000000a', :'pid')), 'only notify yourself');
select pg_temp.expect('reviewer cannot notify the admin', pg_temp.probe(:REVIEWER, format($q$select public.create_notification(%L, %L, null, 'extraction_started', 'x', 'y')$q$, '00000000-0000-0000-0000-00000000000a', :'pid')), 'only notify yourself');
select pg_temp.expect('a user can notify themselves', pg_temp.probe(:REVIEWER, format($q$select public.create_notification(auth.uid(), %L, null, 'extraction_started', 'x', 'y')$q$, :'pid')), '^allowed:1$');
select pg_temp.expect('admin can notify a reviewer', pg_temp.probe(:ADMIN, format($q$select public.create_notification(%L, %L, null, 'extraction_started', 'x', 'y')$q$, '00000000-0000-0000-0000-00000000000c', :'pid')), '^allowed:1$');
select pg_temp.expect('the worker can notify even without a role claim in its key', pg_temp.probe('service-no-claim', format($q$select public.create_notification(%L, %L, null, 'extraction_started', 'x', 'y')$q$, '00000000-0000-0000-0000-00000000000a', :'pid')), '^allowed:1$');
select pg_temp.expect('a caller with no user id cannot notify anyone', pg_temp.probe('no-user', format($q$select public.create_notification(%L, %L, null, 'extraction_started', 'x', 'y')$q$, '00000000-0000-0000-0000-00000000000a', :'pid')), 'notify yourself');
select pg_temp.expect('the worker (service role) can notify', pg_temp.probe('service', format($q$select public.create_notification(%L, %L, null, 'extraction_started', 'x', 'y')$q$, '00000000-0000-0000-0000-00000000000a', :'pid')), '^allowed:1$');

-- ── Content audit log (migration 20261222000002) ─────────────────────────
select pg_temp.expect('sign-ups were logged with their role',
  (select count(*)::text from public.content_audit_log where action = 'profile.created' and after->>'role' = 'pending'
     and entity_key in ('00000000-0000-0000-0000-00000000000a', '00000000-0000-0000-0000-00000000000b', '00000000-0000-0000-0000-00000000000c')), '^3$');

begin;
select pg_temp.as_user(:ADMIN);
update public.published_papers set title = 'Biology 2017 (corrected)' where pack_id = 'biology-2017-natural_science' and pack_version = '1.0.0';
commit;
reset role;
select pg_temp.expect('a catalog change is logged with its admin',
  (select actor_id::text || '|' || db_role || '|' || entity_key from public.content_audit_log where action = 'published_paper.update' and entity_key like 'biology-2017-natural_science@%' order by id desc limit 1),
  '^00000000-0000-0000-0000-00000000000a\|authenticated\|biology-2017-natural_science@1\.0\.0$');

update public.profiles set role = 'admin' where id = '00000000-0000-0000-0000-00000000000b';
select pg_temp.expect('a role change from the SQL editor is logged without an actor',
  (select coalesce(actor_id::text, 'none') || '|' || db_role || '|' || (before->>'role') || '>' || (after->>'role')
     from public.content_audit_log where action = 'profile.role_changed' order by id desc limit 1),
  '^none\|postgres\|pending>admin$');
update public.profiles set role = 'pending' where id = '00000000-0000-0000-0000-00000000000b';

begin;
select pg_temp.as_user(:ADMIN);
select public.revoke_review_assignment((select id from public.review_assignments where project_id = :'pid' limit 1));
commit;
reset role;
select pg_temp.expect('revoking an assignment is logged',
  (select after->>'status' from public.content_audit_log where action = 'review_assignment.status_changed' order by id desc limit 1), '^completed$');

insert into public.published_papers (pack_id, subject_slug, subject_title, stream, year, title, question_count, pack_version, size_bytes, storage_path, minimum_app_version)
  values ('x','x','x','natural_science',2017,'x',1,'9.9.9',1,'x/9.9.9.zip','1.0.0');
begin;
select pg_temp.as_user('service');
delete from public.published_papers where pack_id = 'x';
commit;
reset role;
select pg_temp.expect('a delete by the service role is logged',
  (select db_role from public.content_audit_log where action = 'published_paper.delete' order by id desc limit 1), '^service_role$');

select pg_temp.expect('admins can read the log', pg_temp.probe(:ADMIN, 'select * from public.content_audit_log'), '^allowed:[1-9]');
select pg_temp.expect('reviewers cannot read the log', pg_temp.probe(:REVIEWER, 'select * from public.content_audit_log'), '^allowed:0$');
select pg_temp.expect('anon cannot read the log', pg_temp.probe(null, 'select * from public.content_audit_log'), '^denied');
select pg_temp.expect('nobody can write the log through the API', pg_temp.probe(:ADMIN,
  $q$insert into public.content_audit_log (db_role, action, entity) values ('x','x','x')$q$), '^denied');
select pg_temp.expect('admins cannot erase the log', pg_temp.probe(:ADMIN, 'delete from public.content_audit_log'), '^(allowed:0|denied)');
select pg_temp.expect('the service role cannot erase the log', pg_temp.probe('service', 'delete from public.content_audit_log'), 'append-only|denied');
select pg_temp.expect('the service role cannot rewrite the log', pg_temp.probe('service', $q$update public.content_audit_log set action = 'x'$q$), 'append-only|denied');
select pg_temp.expect('the service role cannot forge log entries', pg_temp.probe('service',
  $q$insert into public.content_audit_log (db_role, action, entity) values ('x','forged','x')$q$), '^denied');
select pg_temp.expect('the service role cannot truncate the log', pg_temp.probe('service', 'truncate public.content_audit_log'), 'append-only|denied');
select pg_temp.expect('the database owner cannot truncate the log without dropping the guard',
  pg_temp.probe('owner', 'truncate public.content_audit_log'), 'append-only');
select pg_temp.expect('the audit writer is not callable from the API', pg_temp.probe(:ADMIN,
  $q$select public.content_audit_write('x','x','x',null,null)$q$), '^denied');

-- ── Download log and rate limits (20261222000003) ────────────────────────
select pg_temp.expect('anon cannot call the download limiter', pg_temp.probe(null,
  $q$select * from public.record_paper_download('p','1.0.0','h',null,600,60,200)$q$), '^denied');
select pg_temp.expect('signed-in users cannot call the download limiter', pg_temp.probe(:ADMIN,
  $q$select * from public.record_paper_download('p','1.0.0','h',null,600,60,200)$q$), '^denied');
select pg_temp.expect('anon cannot read the download log', pg_temp.probe(null, 'select * from public.download_events'), '^denied');
select pg_temp.expect('admins cannot write the download log', pg_temp.probe(:ADMIN,
  $q$insert into public.download_events (pack_id, pack_version, client_hash, allowed) values ('x','1.0.0','x',true)$q$), '^denied');

-- dl(network, install, limits) → 'true:' or 'false:<reason>', called as the studio server.
create function pg_temp.dl(client text, install text, net int, ih int, iday int) returns text language plpgsql as $$
declare r record;
begin
  perform pg_temp.as_user('service');
  select * into r from public.record_paper_download('biology-2017-natural_science', '1.0.0', client, install, net, ih, iday);
  perform set_config('role', 'postgres', true);
  return r.allowed::text || ':' || coalesce(r.reason, '');
end $$;

select pg_temp.expect('a first download is allowed', pg_temp.dl('netA', 'inst1', 3, 2, 5), '^true:$');
select pg_temp.expect('a second download is allowed', pg_temp.dl('netA', 'inst1', 3, 2, 5), '^true:$');
select pg_temp.expect('one phone hits its hourly limit', pg_temp.dl('netA', 'inst1', 3, 2, 5), '^false:install_hour$');
select pg_temp.expect('another phone on the same school network still downloads', pg_temp.dl('netA', 'inst2', 3, 2, 5), '^true:$');
select pg_temp.expect('the network hits its hourly limit', pg_temp.dl('netA', 'inst3', 3, 2, 5), '^false:network_hour$');
select pg_temp.expect('old apps without an install id hit the network limit too', pg_temp.dl('netA', null, 3, 2, 5), '^false:network_hour$');
select pg_temp.expect('other networks are unaffected', pg_temp.dl('netB', null, 3, 2, 5), '^true:$');
select pg_temp.expect('refusals are logged at most once a minute per network',
  (select count(*)::text from public.download_events where client_hash = 'netA' and not allowed), '^1$');
select pg_temp.expect('allowed downloads are logged',
  (select count(*)::text from public.download_events where client_hash = 'netA' and allowed), '^3$');
insert into public.download_events (at, pack_id, pack_version, client_hash, install_hash, allowed)
  select now() - interval '3 hours', 'p', '1.0.0', 'netC', 'inst9', true from generate_series(1, 5);
select pg_temp.expect('a phone hits its daily limit', pg_temp.dl('netC', 'inst9', 100, 10, 5), '^false:install_day$');
select pg_temp.expect('the service role cannot write the download log directly', pg_temp.probe('service',
  $q$insert into public.download_events (pack_id, pack_version, client_hash, allowed) values ('x','1.0.0','x',true)$q$), '^denied');
select pg_temp.expect('the service role cannot wipe the download log', pg_temp.probe('service', 'delete from public.download_events'), '^denied');
select pg_temp.expect('admins can read the download log', pg_temp.probe(:ADMIN, 'select * from public.download_events'), '^allowed:[1-9]');
select pg_temp.expect('reviewers cannot read the download log', pg_temp.probe(:REVIEWER, 'select * from public.download_events'), '^allowed:0$');

-- ── Lifetime unlock (20261223000000) ─────────────────────────────────────
-- svc(query) runs a scalar query as the studio server and returns it as text.
create function pg_temp.svc(q text) returns text language plpgsql as $$
declare r text;
begin
  perform pg_temp.as_user('service');
  execute q into r;
  perform set_config('role', 'postgres', true);
  return r;
end $$;

insert into auth.users (id, email, raw_app_meta_data) values
  ('00000000-0000-0000-0000-0000000000d1', 'student1@test', '{"account_type":"student"}'),
  ('00000000-0000-0000-0000-0000000000d2', 'student2@test', '{"account_type":"student"}');
\set STUDENT '''00000000-0000-0000-0000-0000000000d1'''
\set STUDENT2 '''00000000-0000-0000-0000-0000000000d2'''

select pg_temp.expect('a student account gets no studio profile',
  (select count(*)::text from public.profiles where id in (:STUDENT, :STUDENT2)), '^0$');
select pg_temp.expect('account kind: student', pg_temp.svc($q$select public.account_kind('STUDENT1@test')$q$), '^student$');
select pg_temp.expect('account kind: staff', pg_temp.svc($q$select public.account_kind('admin@test')$q$), '^staff$');
select pg_temp.expect('account kind: none', pg_temp.svc($q$select public.account_kind('nobody@test')$q$), '^none$');
select pg_temp.expect('clients cannot look up account kinds', pg_temp.probe(:STUDENT, $q$select public.account_kind('admin@test')$q$), '^denied');

select pg_temp.expect('a student sees no projects', pg_temp.probe(:STUDENT, 'select * from public.projects'), '^allowed:0$');
select pg_temp.expect('a student sees no questions', pg_temp.probe(:STUDENT, 'select * from public.questions'), '^allowed:0$');
select pg_temp.expect('a student sees no profiles', pg_temp.probe(:STUDENT, 'select * from public.profiles'), '^allowed:0$');
select pg_temp.expect('a student sees no catalog rows', pg_temp.probe(:STUDENT, 'select * from public.published_papers'), '^(allowed:0|denied)');
select pg_temp.expect('a student sees no source documents', pg_temp.probe(:STUDENT, 'select * from public.source_documents'), '^(allowed:0|denied)');
select pg_temp.expect('a student cannot list published files', pg_temp.probe(:STUDENT,
  $q$select * from storage.objects where bucket_id = 'published-papers'$q$), '^(allowed:0|denied)');
select pg_temp.expect('anon cannot list published files', pg_temp.probe(null,
  $q$select * from storage.objects where bucket_id = 'published-papers'$q$), '^(allowed:0|denied)');
select pg_temp.expect('a student cannot create a project', pg_temp.probe(:STUDENT,
  $q$select public.create_project('x', 2017, 'Biology', 'natural_science')$q$), '^denied');

-- Tiers
select pg_temp.expect('an unlisted paper is paid', pg_temp.svc($q$select public.paper_tier('biology-2017-natural_science')$q$), '^paid$');
insert into public.paper_access_tiers (pack_id, tier) values ('biology-2016-natural_science', 'trial');
select pg_temp.expect('a listed trial paper is trial', pg_temp.svc($q$select public.paper_tier('biology-2016-natural_science')$q$), '^trial$');
select pg_temp.expect('anon cannot read tiers', pg_temp.probe(null, 'select * from public.paper_access_tiers'), '^denied');
select pg_temp.expect('a student cannot make a paper free', pg_temp.probe(:STUDENT,
  $q$insert into public.paper_access_tiers (pack_id, tier) values ('biology-2017-natural_science', 'trial')$q$), '^denied');
select pg_temp.expect('a student cannot call the tier lookup', pg_temp.probe(:STUDENT, $q$select public.paper_tier('x')$q$), '^denied');
select pg_temp.expect('admins can change tiers', pg_temp.probe(:ADMIN,
  $q$update public.paper_access_tiers set tier = 'paid' where pack_id = 'biology-2016-natural_science'$q$), '^allowed:1$');
select pg_temp.expect('tier changes are audited',
  (select count(*)::text from public.content_audit_log where action = 'paper_tier.insert'), '^1$');

-- Least-privilege sign-up (20261223000002)
select pg_temp.expect('a self-signup gets the pending role', (select role::text from public.profiles where id = :SIGNUP), '^pending$');
select pg_temp.expect('a pending account cannot be assigned as reviewer', pg_temp.probe(:ADMIN,
  format($q$select public.assign_reviewer(%L, %L, null, null)$q$, :'pid', '00000000-0000-0000-0000-00000000000b')), '^denied');
select pg_temp.expect('a reviewer cannot change its own role', pg_temp.probe(:REVIEWER,
  $q$update public.profiles set role = 'admin' where id = auth.uid()$q$), '^(allowed:0|denied)');
insert into auth.users (id, email) values ('00000000-0000-0000-0000-0000000000e1', 'admin2@test');
update public.profiles set role = 'admin' where id = '00000000-0000-0000-0000-0000000000e1';
\set ADMIN2 '''00000000-0000-0000-0000-0000000000e1'''
select pg_temp.expect('an admin cannot make someone an owner', pg_temp.probe(:ADMIN2,
  format($q$update public.profiles set role = 'owner' where id = %L$q$, '00000000-0000-0000-0000-00000000000c')), 'only an owner');
select pg_temp.expect('an admin cannot demote the owner', pg_temp.probe(:ADMIN2,
  format($q$update public.profiles set role = 'reviewer' where id = %L$q$, '00000000-0000-0000-0000-00000000000a')), 'only an owner');
select pg_temp.expect('an admin can make a pending account a reviewer', pg_temp.probe(:ADMIN2,
  format($q$update public.profiles set role = 'reviewer' where id = %L$q$, '00000000-0000-0000-0000-00000000000b')), '^allowed:1$');
select pg_temp.expect('the service key cannot mint an administrator', pg_temp.probe('service',
  format($q$update public.profiles set role = 'admin' where id = %L$q$, '00000000-0000-0000-0000-00000000000b')), 'service key|denied');
select pg_temp.expect('nor with a key whose JWT has no role claim', pg_temp.probe('service-no-claim',
  format($q$update public.profiles set role = 'owner' where id = %L$q$, '00000000-0000-0000-0000-00000000000b')), 'service key|denied');
select pg_temp.expect('the owner can appoint an admin', pg_temp.probe(:ADMIN,
  format($q$update public.profiles set role = 'admin' where id = %L$q$, '00000000-0000-0000-0000-00000000000b')), '^allowed:1$');

-- Student phone numbers
select pg_temp.expect('a malformed phone is refused', pg_temp.svc(format($q$select public.set_student_phone(%L, '0911')::text$q$, :STUDENT)), '^false$');
select pg_temp.expect('a phone is stored', pg_temp.svc(format($q$select public.set_student_phone(%L, '+251911223344')::text$q$, :STUDENT)), '^true$');
select pg_temp.expect('a student reads their own phone', pg_temp.probe(:STUDENT, 'select * from public.student_accounts'), '^allowed:1$');
select pg_temp.expect('another student cannot read it', pg_temp.probe(:STUDENT2, 'select * from public.student_accounts'), '^allowed:0$');
select pg_temp.expect('a reviewer cannot read phones', pg_temp.probe(:REVIEWER, 'select * from public.student_accounts'), '^allowed:0$');
select pg_temp.expect('a student cannot write a phone directly', pg_temp.probe(:STUDENT,
  format($q$insert into public.student_accounts (user_id, phone) values (%L, '+251911000000')$q$, :STUDENT2)), '^denied');
select pg_temp.expect('a student cannot call the phone setter', pg_temp.probe(:STUDENT,
  format($q$select public.set_student_phone(%L, '+251911000000')$q$, :STUDENT2)), '^denied');

-- run_as(persona, query) → result text, committed (unlike probe).
create function pg_temp.run_as(uid text, q text) returns text language plpgsql as $$
declare r text;
begin
  perform pg_temp.as_user(uid);
  execute q into r;
  perform set_config('role', 'postgres', true);
  return r;
exception when others then
  perform set_config('role', 'postgres', true);
  return 'error:' || sqlerrm;
end $$;

-- Orders (manual transfer)
select pg_temp.expect('no orders before a price is set', pg_temp.svc(
  format($q$select result from public.create_purchase_order(%L, 'all_papers_lifetime', 'key-00000001')$q$, :STUDENT)), '^not_for_sale$');
update public.products set price_minor = 50000, currency = 'ETB' where id = 'all_papers_lifetime';
select pg_temp.expect('no orders before a payment method is set up', pg_temp.svc(
  format($q$select result from public.create_purchase_order(%L, 'all_papers_lifetime', 'key-00000001')$q$, :STUDENT)), '^no_payment_method$');
select pg_temp.expect('a method cannot be enabled without account details', pg_temp.probe('owner',
  $q$update public.payment_methods set enabled = true where id = 'telebirr'$q$), 'payment_methods_complete');
select pg_temp.expect('a student cannot set up payment details', pg_temp.probe(:STUDENT,
  $q$update public.payment_methods set account_number = '0000', account_name = 'Me', enabled = true$q$), '^(denied|allowed:0)');
select pg_temp.expect('a reviewer cannot set up payment details', pg_temp.probe(:REVIEWER,
  $q$update public.payment_methods set account_number = '0000', account_name = 'Me', enabled = true$q$), '^(denied|allowed:0)');
select pg_temp.expect('an admin sets up a method', pg_temp.run_as(:ADMIN,
  $q$with u as (update public.payment_methods set account_name = 'Test Account', account_number = '0900000000', enabled = true where id = 'telebirr' returning 1) select count(*)::text from u$q$), '^1$');
select pg_temp.expect('payment detail changes are audited',
  (select count(*)::text from public.content_audit_log where action = 'payment_methods.update'), '^1$');

select pg_temp.svc(format($q$select order_id::text from public.create_purchase_order(%L, 'all_papers_lifetime', 'key-00000001')$q$, :STUDENT)) as order1 \gset
select pg_temp.expect('an order takes the server price and awaits payment',
  (select amount_minor || ' ' || currency || ' ' || status from public.purchase_orders where id = :'order1'), '^50000 ETB awaiting_payment$');
select pg_temp.expect('an order gets a readable reference', (select reference from public.purchase_orders where id = :'order1'), '^EUEE-[2-9A-HJKMNP-Z]{8}$');
select pg_temp.expect('asking again returns the open order', pg_temp.svc(
  format($q$select order_id::text || ':' || result from public.create_purchase_order(%L, 'all_papers_lifetime', 'key-00000002')$q$, :STUDENT)), '^' || :'order1' || ':existing$');
select pg_temp.expect('an unknown product is refused', pg_temp.svc(
  format($q$select result from public.create_purchase_order(%L, 'free_stuff', 'key-00000003')$q$, :STUDENT)), '^unknown_product$');

-- Forgery attempts by clients
select pg_temp.expect('a student cannot grant themself an entitlement', pg_temp.probe(:STUDENT,
  format($q$insert into public.user_entitlements (user_id, product_id, status, granted_at) values (%L, 'all_papers_lifetime', 'active', now())$q$, :STUDENT)), '^denied');
select pg_temp.expect('a student cannot change their order status', pg_temp.probe(:STUDENT,
  $q$update public.purchase_orders set status = 'approved'$q$), '^(denied|allowed:0)');
select pg_temp.expect('a student cannot change the expected amount', pg_temp.probe(:STUDENT,
  $q$update public.purchase_orders set amount_minor = 1$q$), '^(denied|allowed:0)');
select pg_temp.expect('a student cannot create orders directly', pg_temp.probe(:STUDENT,
  format($q$select * from public.create_purchase_order(%L, 'all_papers_lifetime', 'key-00000009')$q$, :STUDENT)), '^denied');
select pg_temp.expect('a student cannot submit through the API directly', pg_temp.probe(:STUDENT,
  format($q$select public.submit_payment(%L, %L, 'telebirr', 'ABC123', 50000, now(), null)$q$, :STUDENT, :'order1')), '^denied');
select pg_temp.expect('a student cannot approve their own payment', pg_temp.probe(:STUDENT,
  format($q$select public.approve_payment(%L, 50000)$q$, :'order1')), 'only an administrator|denied');
select pg_temp.expect('a student cannot change the price', pg_temp.probe(:STUDENT, $q$update public.products set price_minor = 1$q$), '^(denied|allowed:0)');
select pg_temp.expect('a student reads their own order', pg_temp.probe(:STUDENT, 'select id, status, rejection_reason from public.purchase_orders'), '^allowed:1$');
select pg_temp.expect('another student cannot read it', pg_temp.probe(:STUDENT2, 'select id from public.purchase_orders'), '^allowed:0$');
select pg_temp.expect('a reviewer cannot read orders', pg_temp.probe(:REVIEWER, 'select id from public.purchase_orders'), '^allowed:0$');
select pg_temp.expect('anon reads no orders', pg_temp.probe(null, 'select * from public.purchase_orders'), '^denied');
select pg_temp.expect('the service role cannot write orders directly', pg_temp.probe('service',
  $q$update public.purchase_orders set status = 'approved'$q$), '^denied');
select pg_temp.expect('the service role cannot write entitlements directly', pg_temp.probe('service',
  format($q$insert into public.user_entitlements (user_id, product_id, status, granted_at) values (%L, 'all_papers_lifetime', 'active', now())$q$, :STUDENT)), '^denied');
select pg_temp.expect('the service role cannot approve (needs a signed-in admin)', pg_temp.probe('service',
  format($q$select public.approve_payment(%L, 50000)$q$, :'order1')), '^denied');

-- Nothing to review before the student reports a transfer
select pg_temp.expect('an unsubmitted order cannot be approved', pg_temp.run_as(:ADMIN,
  format($q$select public.approve_payment(%L, 50000)$q$, :'order1')), '^invalid_state$');

-- Submission
select pg_temp.expect('another student cannot submit for this order', pg_temp.svc(
  format($q$select public.submit_payment(%L, %L, 'telebirr', 'ABC123', 50000, now(), null)$q$, :STUDENT2, :'order1')), '^not_found$');
select pg_temp.expect('a disabled method is refused', pg_temp.svc(
  format($q$select public.submit_payment(%L, %L, 'cbe', 'ABC123', 50000, now(), null)$q$, :STUDENT, :'order1')), '^invalid_method$');
select pg_temp.expect('a malformed reference is refused', pg_temp.svc(
  format($q$select public.submit_payment(%L, %L, 'telebirr', 'x;drop', 50000, now(), null)$q$, :STUDENT, :'order1')), '^invalid_reference$');
select pg_temp.expect('a future date is refused', pg_temp.svc(
  format($q$select public.submit_payment(%L, %L, 'telebirr', 'ABC123', 50000, now() + interval '1 day', null)$q$, :STUDENT, :'order1')), '^invalid_date$');
select pg_temp.expect('a submission is pending, not paid', pg_temp.svc(
  format($q$select public.submit_payment(%L, %L, 'telebirr', ' abc 123 ', 50000, now(), 'Abebe K')$q$, :STUDENT, :'order1')), '^submitted$');
select pg_temp.expect('the reference is normalised', (select transaction_reference from public.purchase_orders where id = :'order1'), '^ABC123$');
select pg_temp.expect('submitting grants nothing', pg_temp.svc(format($q$select public.has_entitlement(%L, 'all_papers_lifetime')::text$q$, :STUDENT)), '^false$');
select pg_temp.expect('an order is submitted once', pg_temp.svc(
  format($q$select public.submit_payment(%L, %L, 'telebirr', 'ZZZ999', 50000, now(), null)$q$, :STUDENT, :'order1')), '^invalid_state$');
select pg_temp.expect('a submitted order cannot be cancelled by the student', pg_temp.svc(
  format($q$select public.cancel_purchase_order(%L, %L)$q$, :STUDENT, :'order1')), '^invalid_state$');

-- The same transfer cannot back two orders
select pg_temp.svc(format($q$select order_id::text from public.create_purchase_order(%L, 'all_papers_lifetime', 'key-00000004')$q$, :STUDENT2)) as order2 \gset
select pg_temp.expect('a reference already claimed is refused', pg_temp.svc(
  format($q$select public.submit_payment(%L, %L, 'telebirr', 'ABC123', 50000, now(), null)$q$, :STUDENT2, :'order2')), '^reference_in_use$');

-- Review
select pg_temp.expect('a reviewer cannot approve', pg_temp.run_as(:REVIEWER,
  format($q$select public.approve_payment(%L, 50000)$q$, :'order1')), 'only an administrator');
select pg_temp.expect('a pending account cannot approve', pg_temp.run_as(:SIGNUP,
  format($q$select public.approve_payment(%L, 50000)$q$, :'order1')), 'only an administrator');
select pg_temp.expect('an admin starts the review', pg_temp.run_as(:ADMIN,
  format($q$select public.start_payment_review(%L)$q$, :'order1')), '^under_review$');
select pg_temp.expect('approval needs the amount the admin saw arrive', pg_temp.run_as(:ADMIN,
  format($q$select public.approve_payment(%L, 49000)$q$, :'order1')), '^amount_mismatch$');
select pg_temp.expect('still no entitlement', pg_temp.svc(format($q$select public.has_entitlement(%L, 'all_papers_lifetime')::text$q$, :STUDENT)), '^false$');
select pg_temp.expect('an admin approves a verified payment', pg_temp.run_as(:ADMIN,
  format($q$select public.approve_payment(%L, 50000, 'Seen in Telebirr statement')$q$, :'order1')), '^approved$');
select pg_temp.expect('the student is entitled', pg_temp.svc(format($q$select public.has_entitlement(%L, 'all_papers_lifetime')::text$q$, :STUDENT)), '^true$');
select pg_temp.expect('another student is not', pg_temp.svc(format($q$select public.has_entitlement(%L, 'all_papers_lifetime')::text$q$, :STUDENT2)), '^false$');
select pg_temp.expect('approving twice is idempotent', pg_temp.run_as(:ADMIN2,
  format($q$select public.approve_payment(%L, 50000)$q$, :'order1')), '^already_approved$');
select pg_temp.expect('one entitlement, decided by the first admin',
  (select (select count(*) from public.user_entitlements) || '/' || (select decided_by::text from public.purchase_orders where id = :'order1')
     || '/' || (select granted_by::text from public.user_entitlements)),
  '^1/00000000-0000-0000-0000-00000000000a/00000000-0000-0000-0000-00000000000a$');
select pg_temp.expect('an owner cannot buy again', pg_temp.svc(
  format($q$select result from public.create_purchase_order(%L, 'all_papers_lifetime', 'key-00000005')$q$, :STUDENT)), '^already_owned$');
select pg_temp.expect('an approved order cannot be rejected', pg_temp.run_as(:ADMIN,
  format($q$select public.reject_payment(%L, 'changed my mind')$q$, :'order1')), '^invalid_state$');
select pg_temp.expect('the student reads their entitlement', pg_temp.probe(:STUDENT, 'select * from public.user_entitlements'), '^allowed:1$');
select pg_temp.expect('the approval is audited without the payer name',
  (select count(*) || ':' || bool_and(after ? 'payer_name')::text from public.content_audit_log where action = 'purchase_order.approved'), '^1:false$');
select pg_temp.expect('the grant is audited',
  (select count(*)::text from public.content_audit_log where action = 'entitlement.granted'), '^1$');

select pg_temp.expect('a reviewer cannot read the review queue', pg_temp.run_as(:REVIEWER,
  $q$select count(*)::text from public.payment_review_list(array['submitted'])$q$), 'only an administrator');
select pg_temp.expect('a student cannot read the review queue', pg_temp.run_as(:STUDENT,
  $q$select count(*)::text from public.payment_review_list(array['submitted'])$q$), 'only an administrator');
select pg_temp.expect('the service role cannot read the review queue', pg_temp.probe('service',
  $q$select * from public.payment_review_list(array['submitted'])$q$), '^denied');
select pg_temp.expect('an admin sees the approved order with the student''s email and phone', pg_temp.run_as(:ADMIN,
  $q$select email || '|' || phone || '|' || student_has_entitlement::text from public.payment_review_list(array['approved'])$q$),
  '^student1@test\|\+251911223344\|true$');

-- Rejection
select pg_temp.expect('student 2 reports another transfer', pg_temp.svc(
  format($q$select public.submit_payment(%L, %L, 'telebirr', 'FAKE0001', 50000, now(), null)$q$, :STUDENT2, :'order2')), '^submitted$');
select pg_temp.expect('rejection needs a reason', pg_temp.run_as(:ADMIN,
  format($q$select public.reject_payment(%L, '')$q$, :'order2')), 'reason is required');
select pg_temp.expect('a forged reference is rejected', pg_temp.run_as(:ADMIN,
  format($q$select public.reject_payment(%L, 'No such transfer in the Telebirr statement')$q$, :'order2')), '^rejected$');
select pg_temp.expect('a rejected order grants nothing', pg_temp.svc(format($q$select public.has_entitlement(%L, 'all_papers_lifetime')::text$q$, :STUDENT2)), '^false$');
select pg_temp.expect('a rejected order cannot be approved later', pg_temp.run_as(:ADMIN,
  format($q$select public.approve_payment(%L, 50000)$q$, :'order2')), '^invalid_state$');
select pg_temp.expect('after a rejection the student can start a new order', pg_temp.svc(
  format($q$select result from public.create_purchase_order(%L, 'all_papers_lifetime', 'key-00000006')$q$, :STUDENT2)), '^created$');
select pg_temp.svc(format($q$select order_id::text from public.create_purchase_order(%L, 'all_papers_lifetime', 'key-00000006')$q$, :STUDENT2)) as order3 \gset
select pg_temp.expect('the student can cancel an order they have not paid', pg_temp.svc(
  format($q$select public.cancel_purchase_order(%L, %L)$q$, :STUDENT2, :'order3')), '^cancelled$');

-- An admin cannot approve their own purchase
select pg_temp.svc(format($q$select order_id::text from public.create_purchase_order(%L, 'all_papers_lifetime', 'key-00000007')$q$, '00000000-0000-0000-0000-00000000000a')) as order4 \gset
select pg_temp.svc(format($q$select public.submit_payment(%L, %L, 'telebirr', 'OWN0001', 50000, now(), null)$q$, '00000000-0000-0000-0000-00000000000a', :'order4'));
select pg_temp.expect('an admin cannot approve their own order', pg_temp.run_as(:ADMIN,
  format($q$select public.approve_payment(%L, 50000)$q$, :'order4')), '^own_order$');

-- Revocation
select pg_temp.expect('revocation needs a reason', pg_temp.run_as(:ADMIN,
  format($q$select public.revoke_payment(%L, '')$q$, :'order1')), 'reason is required');
select pg_temp.expect('a reviewer cannot revoke', pg_temp.run_as(:REVIEWER,
  format($q$select public.revoke_payment(%L, 'refund')$q$, :'order1')), 'only an administrator');
select pg_temp.expect('an admin revokes after a confirmed refund', pg_temp.run_as(:ADMIN,
  format($q$select public.revoke_payment(%L, 'Refunded on request, ticket 12')$q$, :'order1')), '^revoked$');
select pg_temp.expect('a revoked student is not entitled', pg_temp.svc(format($q$select public.has_entitlement(%L, 'all_papers_lifetime')::text$q$, :STUDENT)), '^false$');
select pg_temp.expect('revoking twice is idempotent', pg_temp.run_as(:ADMIN,
  format($q$select public.revoke_payment(%L, 'again')$q$, :'order1')), '^already_revoked$');
select pg_temp.expect('a client cannot re-activate it', pg_temp.probe(:STUDENT,
  $q$update public.user_entitlements set status = 'active'$q$), '^(denied|allowed:0)');
select pg_temp.expect('the revocation is audited with who and why',
  (select (after->>'revoked_by') || '|' || (after->>'revoke_reason') from public.content_audit_log
     where action = 'purchase_order.revoked' order by id desc limit 1),
  '^00000000-0000-0000-0000-00000000000a\|Refunded on request, ticket 12$');

-- Rate limiter
select pg_temp.expect('limiter allows within the limit', pg_temp.svc($q$select public.rate_limit_take('code', 'k1', 2, 60)::text$q$), '^true$');
select pg_temp.expect('limiter allows the second', pg_temp.svc($q$select public.rate_limit_take('code', 'k1', 2, 60)::text$q$), '^true$');
select pg_temp.expect('limiter refuses the third', pg_temp.svc($q$select public.rate_limit_take('code', 'k1', 2, 60)::text$q$), '^false$');
select pg_temp.expect('other keys are separate', pg_temp.svc($q$select public.rate_limit_take('code', 'k2', 2, 60)::text$q$), '^true$');
select pg_temp.expect('clients cannot use the limiter', pg_temp.probe(:STUDENT, $q$select public.rate_limit_take('code', 'k1', 2, 60)$q$), '^denied');

-- Hosted Supabase Auth marks a student in a second statement, after the insert.
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000005a7e01', 'late-student@test'),
  ('00000000-0000-0000-0000-0000005a7e02', 'late-reviewer@test'),
  ('00000000-0000-0000-0000-0000005a7e03', 'late-other@test');
update public.profiles set role = 'reviewer' where id = '00000000-0000-0000-0000-0000005a7e02';
update auth.users set raw_app_meta_data = '{"account_type":"student"}'
  where id in ('00000000-0000-0000-0000-0000005a7e01', '00000000-0000-0000-0000-0000005a7e02');
update auth.users set raw_app_meta_data = '{"provider":"email"}' where id = '00000000-0000-0000-0000-0000005a7e03';
select pg_temp.expect('a student marked after the insert keeps no studio profile',
  (select count(*)::text from public.profiles where id = '00000000-0000-0000-0000-0000005a7e01'), '^0$');
select pg_temp.expect('marking never removes an account that was given a role',
  (select role::text from public.profiles where id = '00000000-0000-0000-0000-0000005a7e02'), '^reviewer$');
select pg_temp.expect('other account updates keep the pending profile',
  (select role::text from public.profiles where id = '00000000-0000-0000-0000-0000005a7e03'), '^pending$');

-- Notes: admins publish, the server reads, nobody else sees the table.
\set NOTE '$q$insert into public.note_packs (subject_slug, version, size_bytes, unit_count) values (''chemistry'', ''1.0.0'', 10, 5)$q$'
select pg_temp.expect('an admin can publish notes', pg_temp.probe(:ADMIN, :NOTE), '^allowed');
select pg_temp.expect('a reviewer cannot publish notes', pg_temp.probe(:REVIEWER, :NOTE), '^denied');
select pg_temp.expect('a student cannot publish notes', pg_temp.probe(:STUDENT, :NOTE), '^denied');
select pg_temp.expect('anon cannot publish notes', pg_temp.probe(null, :NOTE), '^denied');
insert into public.note_packs (subject_slug, version, size_bytes, unit_count) values ('chemistry', '1.0.0', 10, 5);
select pg_temp.expect('anon cannot list notes', pg_temp.probe(null, 'select * from public.note_packs'), '^denied');
select pg_temp.expect('a student sees no notes', pg_temp.probe(:STUDENT, 'select * from public.note_packs'), '^allowed:0$');
select pg_temp.expect('the server lists notes', pg_temp.svc('select version from public.note_packs'), '^1.0.0$');
select pg_temp.expect('a published version cannot be edited', pg_temp.probe(:ADMIN, 'update public.note_packs set size_bytes = 1'), '^denied');
select pg_temp.expect('publishing notes is audited',
  (select entity_key from public.content_audit_log where action = 'note_pack.insert' order by id desc limit 1), '^chemistry@1.0.0$');

\echo 'all database access checks passed'
