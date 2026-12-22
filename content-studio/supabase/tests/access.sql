-- Access-boundary and audit assertions for the studio database.
-- Run by run.sh against a throwaway database with every migration applied.
-- Every check raises an exception on failure (psql runs with ON_ERROR_STOP).

\set ON_ERROR_STOP 1
set client_min_messages = warning;

-- ── Fixtures ─────────────────────────────────────────────────────────────
-- Accounts go through the real sign-up trigger; the paper through the real
-- admin functions.
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'admin@test'),
  ('00000000-0000-0000-0000-00000000000b', 'signup@test'),
  ('00000000-0000-0000-0000-00000000000c', 'reviewer@test');
update public.profiles set role = 'owner' where id = '00000000-0000-0000-0000-00000000000a';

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
  if got !~ pattern then
    raise exception 'FAIL %: expected %, got %', label, pattern, got;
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
  (select count(*)::text from public.content_audit_log where action = 'profile.created' and after->>'role' = 'reviewer'), '^3$');

begin;
select pg_temp.as_user(:ADMIN);
update public.published_papers set title = 'Biology 2017 (corrected)' where pack_version = '1.0.0';
commit;
reset role;
select pg_temp.expect('a catalog change is logged with its admin',
  (select actor_id::text || '|' || db_role || '|' || entity_key from public.content_audit_log where action = 'published_paper.update' order by id desc limit 1),
  '^00000000-0000-0000-0000-00000000000a\|authenticated\|biology-2017-natural_science@1\.0\.0$');

update public.profiles set role = 'admin' where id = '00000000-0000-0000-0000-00000000000b';
select pg_temp.expect('a role change from the SQL editor is logged without an actor',
  (select coalesce(actor_id::text, 'none') || '|' || db_role || '|' || (before->>'role') || '>' || (after->>'role')
     from public.content_audit_log where action = 'profile.role_changed' order by id desc limit 1),
  '^none\|postgres\|reviewer>admin$');
update public.profiles set role = 'reviewer' where id = '00000000-0000-0000-0000-00000000000b';

begin;
select pg_temp.as_user(:ADMIN);
select public.revoke_review_assignment((select id from public.review_assignments limit 1));
commit;
reset role;
select pg_temp.expect('revoking an assignment is logged',
  (select after->>'status' from public.content_audit_log where action = 'review_assignment.status_changed' order by id desc limit 1), '^completed$');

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

\echo 'all database access checks passed'
