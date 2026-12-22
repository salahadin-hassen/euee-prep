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

-- Orders
select pg_temp.expect('no orders before a price is set', pg_temp.svc(
  format($q$select result from public.create_purchase_order(%L, 'all_papers_lifetime', 'mock', 'key-00000001')$q$, :STUDENT)), '^not_for_sale$');
update public.products set price_minor = 50000, currency = 'ETB' where id = 'all_papers_lifetime';
select pg_temp.expect('a disabled provider cannot take orders', pg_temp.svc(
  format($q$select result from public.create_purchase_order(%L, 'all_papers_lifetime', 'mock', 'key-00000001')$q$, :STUDENT)), '^provider_disabled$');
update public.payment_providers set enabled = true where id = 'mock';
select pg_temp.svc(format($q$select order_id::text from public.create_purchase_order(%L, 'all_papers_lifetime', 'mock', 'key-00000001')$q$, :STUDENT)) as order1 \gset
select pg_temp.expect('an order takes the server price', (select amount_minor || ' ' || currency || ' ' || status from public.purchase_orders where id = :'order1'), '^50000 ETB pending$');
select pg_temp.expect('the same idempotency key returns the same order', pg_temp.svc(
  format($q$select order_id::text || ':' || result from public.create_purchase_order(%L, 'all_papers_lifetime', 'mock', 'key-00000001')$q$, :STUDENT)), '^' || :'order1' || ':existing$');
select pg_temp.expect('an unknown product is refused', pg_temp.svc(
  format($q$select result from public.create_purchase_order(%L, 'free_stuff', 'mock', 'key-00000002')$q$, :STUDENT)), '^unknown_product$');

-- Forgery attempts by clients
select pg_temp.expect('a student cannot grant themself an entitlement', pg_temp.probe(:STUDENT,
  format($q$insert into public.user_entitlements (user_id, product_id, status, granted_at) values (%L, 'all_papers_lifetime', 'active', now())$q$, :STUDENT)), '^denied');
select pg_temp.expect('a student cannot mark their order paid', pg_temp.probe(:STUDENT,
  $q$update public.purchase_orders set status = 'completed'$q$), '^(denied|allowed:0)');
select pg_temp.expect('a student cannot call the payment event function', pg_temp.probe(:STUDENT,
  format($q$select public.apply_payment_event('mock', 'e1', %L, 'r1', 'completed', 50000, 'ETB', repeat('a', 64))$q$, :'order1')), '^denied');
select pg_temp.expect('a student cannot create orders directly', pg_temp.probe(:STUDENT,
  format($q$select * from public.create_purchase_order(%L, 'all_papers_lifetime', 'mock', 'key-00000009')$q$, :STUDENT)), '^denied');
select pg_temp.expect('a student cannot change the price', pg_temp.probe(:STUDENT, $q$update public.products set price_minor = 1$q$), '^denied');
select pg_temp.expect('a student reads their own order', pg_temp.probe(:STUDENT, 'select * from public.purchase_orders'), '^allowed:1$');
select pg_temp.expect('another student cannot read it', pg_temp.probe(:STUDENT2, 'select * from public.purchase_orders'), '^allowed:0$');
select pg_temp.expect('anon reads no orders', pg_temp.probe(null, 'select * from public.purchase_orders'), '^denied');
select pg_temp.expect('the service role cannot write orders directly', pg_temp.probe('service',
  $q$update public.purchase_orders set status = 'completed'$q$), '^denied');
select pg_temp.expect('the service role cannot write entitlements directly', pg_temp.probe('service',
  format($q$insert into public.user_entitlements (user_id, product_id, status, granted_at) values (%L, 'all_papers_lifetime', 'active', now())$q$, :STUDENT)), '^denied');

-- Verified events
select pg_temp.expect('a wrong amount grants nothing', pg_temp.svc(
  format($q$select public.apply_payment_event('mock', 'evt-1', %L, 'ref-1', 'completed', 100, 'ETB', repeat('a', 64))$q$, :'order1')), '^amount_mismatch$');
select pg_temp.expect('an event for an unknown order grants nothing', pg_temp.svc(
  $q$select public.apply_payment_event('mock', 'evt-x', gen_random_uuid(), 'ref-x', 'completed', 50000, 'ETB', repeat('a', 64))$q$), '^unknown_order$');
select pg_temp.expect('no entitlement yet', pg_temp.svc(format($q$select public.has_entitlement(%L, 'all_papers_lifetime')::text$q$, :STUDENT)), '^false$');
select pg_temp.expect('a verified completion grants the entitlement', pg_temp.svc(
  format($q$select public.apply_payment_event('mock', 'evt-2', %L, 'ref-1', 'completed', 50000, 'ETB', repeat('a', 64))$q$, :'order1')), '^granted$');
select pg_temp.expect('the student is entitled', pg_temp.svc(format($q$select public.has_entitlement(%L, 'all_papers_lifetime')::text$q$, :STUDENT)), '^true$');
select pg_temp.expect('another student is not', pg_temp.svc(format($q$select public.has_entitlement(%L, 'all_papers_lifetime')::text$q$, :STUDENT2)), '^false$');
select pg_temp.expect('a replayed event is a duplicate', pg_temp.svc(
  format($q$select public.apply_payment_event('mock', 'evt-2', %L, 'ref-1', 'completed', 50000, 'ETB', repeat('a', 64))$q$, :'order1')), '^duplicate$');
select pg_temp.expect('a second completion event changes nothing', pg_temp.svc(
  format($q$select public.apply_payment_event('mock', 'evt-3', %L, 'ref-1', 'completed', 50000, 'ETB', repeat('a', 64))$q$, :'order1')), '^ignored_completed$');
select pg_temp.expect('one entitlement row, one order, events recorded once',
  (select (select count(*) from public.user_entitlements) || '/' || (select count(*) from public.purchase_orders) || '/' ||
          (select count(*) from public.payment_events where provider_event_id = 'evt-2')), '^1/1/1$');
select pg_temp.expect('an owner cannot buy again', pg_temp.svc(
  format($q$select result from public.create_purchase_order(%L, 'all_papers_lifetime', 'mock', 'key-00000003')$q$, :STUDENT)), '^already_owned$');
select pg_temp.expect('a different reference for the same order is refused', pg_temp.svc(
  format($q$select public.apply_payment_event('mock', 'evt-4', %L, 'ref-OTHER', 'refunded', null, null, repeat('a', 64))$q$, :'order1')), '^reference_mismatch$');
select pg_temp.expect('the student reads their entitlement', pg_temp.probe(:STUDENT, 'select * from public.user_entitlements'), '^allowed:1$');
select pg_temp.expect('the grant is audited',
  (select count(*)::text from public.content_audit_log where action = 'entitlement.granted'), '^1$');

-- Refund
select pg_temp.expect('a verified refund is applied', pg_temp.svc(
  format($q$select public.apply_payment_event('mock', 'evt-5', %L, 'ref-1', 'refunded', null, null, repeat('a', 64))$q$, :'order1')), '^refunded$');
select pg_temp.expect('a refund revokes the entitlement', pg_temp.svc(format($q$select public.has_entitlement(%L, 'all_papers_lifetime')::text$q$, :STUDENT)), '^false$');
select pg_temp.expect('a late completion cannot undo a refund', pg_temp.svc(
  format($q$select public.apply_payment_event('mock', 'evt-6', %L, 'ref-1', 'completed', 50000, 'ETB', repeat('a', 64))$q$, :'order1')), '^ignored_refunded$');

-- Repurchase after refund, then manual revocation
select pg_temp.svc(format($q$select order_id::text from public.create_purchase_order(%L, 'all_papers_lifetime', 'mock', 'key-00000004')$q$, :STUDENT)) as order2 \gset
select pg_temp.expect('a failed payment grants nothing', pg_temp.svc(
  format($q$select public.apply_payment_event('mock', 'evt-7', %L, 'ref-2', 'failed', null, null, repeat('a', 64))$q$, :'order2')), '^failed$');
select pg_temp.expect('a retry after failure can complete', pg_temp.svc(
  format($q$select public.apply_payment_event('mock', 'evt-8', %L, 'ref-2', 'completed', 50000, 'ETB', repeat('a', 64))$q$, :'order2')), '^granted$');
select pg_temp.expect('another order''s provider reference is refused', pg_temp.svc(
  format($q$select public.apply_payment_event('mock', 'evt-9', %L, 'ref-1', 'completed', 50000, 'ETB', repeat('a', 64))$q$, :'order2')), '^reference_mismatch$');
select pg_temp.expect('manual revocation needs a reason', pg_temp.probe('service',
  format($q$select public.revoke_entitlement(%L, 'all_papers_lifetime', '')$q$, :STUDENT)), 'reason is required');
select pg_temp.expect('manual revocation works', pg_temp.svc(
  format($q$select public.revoke_entitlement(%L, 'all_papers_lifetime', 'fraud report 12')::text$q$, :STUDENT)), '^true$');
select pg_temp.expect('a revoked student is not entitled', pg_temp.svc(format($q$select public.has_entitlement(%L, 'all_papers_lifetime')::text$q$, :STUDENT)), '^false$');
select pg_temp.expect('a client cannot re-activate it', pg_temp.probe(:STUDENT,
  $q$update public.user_entitlements set status = 'active'$q$), '^(denied|allowed:0)');

-- Rate limiter
select pg_temp.expect('limiter allows within the limit', pg_temp.svc($q$select public.rate_limit_take('code', 'k1', 2, 60)::text$q$), '^true$');
select pg_temp.expect('limiter allows the second', pg_temp.svc($q$select public.rate_limit_take('code', 'k1', 2, 60)::text$q$), '^true$');
select pg_temp.expect('limiter refuses the third', pg_temp.svc($q$select public.rate_limit_take('code', 'k1', 2, 60)::text$q$), '^false$');
select pg_temp.expect('other keys are separate', pg_temp.svc($q$select public.rate_limit_take('code', 'k2', 2, 60)::text$q$), '^true$');
select pg_temp.expect('clients cannot use the limiter', pg_temp.probe(:STUDENT, $q$select public.rate_limit_take('code', 'k1', 2, 60)$q$), '^denied');

\echo 'all database access checks passed'
