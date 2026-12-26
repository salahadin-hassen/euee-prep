-- Rules of migration 20261229000000_studio_fixes.sql, each tried as the person
-- it is meant to stop. Run by run.sh after the other suites.
\set ON_ERROR_STOP 1
set client_min_messages = notice;

create function pg_temp.expect(label text, got text, pattern text) returns void language plpgsql as $$
begin
  if got is null or got !~ pattern then raise exception 'FAIL %: got %, want %', label, coalesce(got, 'null'), pattern; end if;
  raise notice 'ok  %', label;
end $$;
-- Runs a statement as someone and keeps its effect. 'service' is the server key.
create function pg_temp.by(who text, stmt text) returns text language plpgsql as $$
declare r text;
begin
  perform set_config('role', case when who = 'service' then 'service_role' else 'authenticated' end, true);
  perform set_config('request.jwt.claim.role', case when who = 'service' then 'service_role' else 'authenticated' end, true);
  perform set_config('request.jwt.claim.sub', case when who = 'service' then '' else who end, true);
  begin execute stmt into r; r := 'ok:' || coalesce(r, ''); exception when others then r := 'denied:' || sqlerrm; end;
  perform set_config('role', 'postgres', true);
  perform set_config('request.jwt.claim.sub', '', true);
  perform set_config('request.jwt.claim.role', '', true);
  return r;
end $$;

insert into auth.users (id, email, raw_app_meta_data) values
  ('0f000000-0000-0000-0000-00000000000a', 'fix-owner@test', '{}'), ('0f000000-0000-0000-0000-00000000000b', 'fix-admin@test', '{}'),
  ('0f000000-0000-0000-0000-00000000000c', 'fix-rev@test', '{}'), ('0f000000-0000-0000-0000-00000000000d', 'fix-rev2@test', '{}'),
  ('0f000000-0000-0000-0000-0000000000d1', 'fix-student@test', '{"account_type":"student"}'),
  ('0f000000-0000-0000-0000-0000000000d2', 'fix-student2@test', '{"account_type":"student"}');
\set OWNER '''0f000000-0000-0000-0000-00000000000a'''
\set ADMIN '''0f000000-0000-0000-0000-00000000000b'''
\set REV '''0f000000-0000-0000-0000-00000000000c'''
\set REV2 '''0f000000-0000-0000-0000-00000000000d'''
\set STU '''0f000000-0000-0000-0000-0000000000d1'''
\set STU2 '''0f000000-0000-0000-0000-0000000000d2'''
update public.profiles set role = 'owner' where id = :OWNER;
update public.profiles set role = 'admin' where id = :ADMIN;
update public.profiles set role = 'reviewer' where id in (:REV, :REV2);

-- ── Staff roles ──────────────────────────────────────────────────────────
select pg_temp.expect('an admin cannot move the owner''s profile to another account', pg_temp.by(:ADMIN,
  format('update public.profiles set id = %L where id = %L', :STU, :OWNER)), '^denied:permission denied');
do $$ begin
  update public.profiles set id = '0f000000-0000-0000-0000-0000000000d1' where id = '0f000000-0000-0000-0000-00000000000a';
  raise exception 'FAIL a profile was moved';
exception when insufficient_privilege then raise notice 'ok  not even from the SQL editor'; end $$;
select pg_temp.expect('the server key cannot insert an owner', pg_temp.by('service',
  format($q$insert into public.profiles (id, role) values (%L, 'owner')$q$, :STU)), '^denied');
select pg_temp.expect('nor delete a profile to make room for one', pg_temp.by('service',
  format('delete from public.profiles where id = %L', :REV2)), '^denied');
select pg_temp.expect('the server key cannot forge an audit entry', pg_temp.by('service',
  $q$select public.content_audit_write('x', 'x', 'x', null, null)$q$), '^denied');
grant insert on public.profiles to service_role;
select pg_temp.expect('and the guard holds without that grant''s absence', pg_temp.by('service',
  format($q$insert into public.profiles (id, role) values (%L, 'owner')$q$, :STU)), '^denied:administrator roles');
revoke insert on public.profiles from service_role;

-- ── A paper ──────────────────────────────────────────────────────────────
select substr(pg_temp.by(:ADMIN, $q$select public.create_project('Fix paper', 2014, 'Physics', 'natural_science')$q$), 4) as pid \gset
select pg_temp.expect('blank choices do not shift the suggested answer', pg_temp.by(:ADMIN,
  format($q$select public.import_manual_questions(%L, '[{"prompt":"A?","choices":["","p","q","r","s"],"correct_choice_index":2},{"prompt":"B?","choices":["p","q"]},{"prompt":"C?","choices":["1","2","3","4"],"explanation":"draft C"}]')$q$, :'pid')), '^ok:3$');
select pg_temp.expect('the suggestion still points at q', (select choices->>ai_predicted_choice_index from public.questions where project_id = :'pid' and order_index = 0), '^q$');
select pg_temp.expect('the same file is not imported twice', pg_temp.by(:ADMIN,
  format($q$select public.import_manual_questions(%L, '[{"prompt":"A?","choices":["","p","q","r","s"],"correct_choice_index":2},{"prompt":"B?","choices":["p","q"]},{"prompt":"C?","choices":["1","2","3","4"],"explanation":"draft C"}]')$q$, :'pid')), 'already imported');
select id as q0 from public.questions where project_id = :'pid' and order_index = 0 \gset
select id as q1 from public.questions where project_id = :'pid' and order_index = 1 \gset
select id as q2 from public.questions where project_id = :'pid' and order_index = 2 \gset
select substr(pg_temp.by(:ADMIN, format('select public.assign_reviewer(%L, %L)', :'pid', :REV)), 4) as a1 \gset
select substr(pg_temp.by(:ADMIN, format('select public.assign_reviewer(%L, %L)', :'pid', :REV2)), 4) as a2 \gset

-- ── Reviewing ────────────────────────────────────────────────────────────
select pg_temp.expect('a question with blank choices cannot be verified', pg_temp.by(:REV, format($q$select public.review_question(%L, 'p', '')$q$, :'q1')), 'Fix the choices first');
select pg_temp.expect('two equal choices cannot be saved', pg_temp.by(:REV, format($q$select public.edit_question(%L, 'B?', '["p","q","q ","s"]', '', null)$q$, :'q1')), 'Two choices are the same');
select updated_at as seen from public.questions where id = :'q1' \gset
select pg_temp.expect('an edit of the version on screen is saved', pg_temp.by(:REV, format($q$select public.edit_question(%L, 'B?', '["p","q","r","s"]', '', null, %L)$q$, :'q1', :'seen')), '^ok');
select pg_temp.expect('an edit of an older version is refused', pg_temp.by(:REV2, format($q$select public.edit_question(%L, 'Old', '["p","q","r","s"]', '', null, %L)$q$, :'q1', :'seen')), 'changed since you opened it');
select pg_temp.expect('answer and explanation are saved together', pg_temp.by(:REV, format($q$select public.review_question(%L, 'p', 'Because p.')$q$, :'q1')), '^ok');
select pg_temp.expect('the explanation is final and marked as checked', (select explanation || '|' || (explanation_verified_by = :REV)::text || '|' || coalesce(explanation_draft, '-') from public.questions where id = :'q1'), '^Because p\.\|true\|-$');
select pg_temp.expect('a bad answer saves neither', pg_temp.by(:REV, format($q$select public.review_question(%L, 'nope', 'typed')$q$, :'q2')), '^denied');
select pg_temp.expect('and the explanation is as it was', (select explanation || '|' || explanation_draft from public.questions where id = :'q2'), '^\|draft C$');

-- ── A wrong verified answer, before approval ─────────────────────────────
select pg_temp.expect('a reviewer cannot reopen', pg_temp.by(:REV, format('select public.reopen_question(%L)', :'q1')), 'Only admins');
select pg_temp.expect('an admin reopens a question while the paper is in review', pg_temp.by(:ADMIN, format('select public.reopen_question(%L)', :'q1')), '^ok');
select pg_temp.expect('it needs checking again', (select status::text from public.questions where id = :'q1'), '^unverified$');

-- ── Pictures ─────────────────────────────────────────────────────────────
select pg_temp.by(:REV, format($q$select public.review_question(%L, 'p', '')$q$, :'q1'));
insert into storage.objects (bucket_id, name) values ('question-images', :'pid' || '/' || :'q1' || '/a.png');
select pg_temp.expect('changing the picture of a verified question', pg_temp.by(:REV, format($q$select public.set_question_image_path(%L, %L, %L)$q$, :'q1', :'pid', :'pid' || '/' || :'q1' || '/a.png')), '^ok');
select pg_temp.expect('sends it back for checking', (select status::text from public.questions where id = :'q1'), '^unverified$');

-- ── Approval ─────────────────────────────────────────────────────────────
select pg_temp.by(:REV, format($q$select public.review_question(%L, 'q', '')$q$, :'q0')), pg_temp.by(:REV, format($q$select public.review_question(%L, 'p', '')$q$, :'q1')),
  pg_temp.by(:REV, format($q$select public.review_question(%L, '1', '')$q$, :'q2'));
update public.questions set source_hashes = '{"figure":"abc"}' where id = :'q2';
select pg_temp.expect('a paper with a lost picture cannot be approved', pg_temp.by(:ADMIN, format('select public.approve_project(%L)', :'pid')), 'missing its picture');
select pg_temp.expect('an admin can say it needs none', pg_temp.by(:ADMIN, format('select public.set_question_image_path(%L, %L, null)', :'q2', :'pid')), '^ok');
select pg_temp.expect('then it is approved', pg_temp.by(:ADMIN, format('select public.approve_project(%L)', :'pid')), '^ok');
select pg_temp.expect('nobody changes an approved paper: ' || c.w, pg_temp.by(c.who, format(c.q, :'q1', :'pid')), 'This paper is approved')
from (values ('picture', :REV, 'select public.set_question_image_path(%L, %L, null)'), ('picture, admin', :ADMIN, 'select public.set_question_image_path(%L, %L, null)'),
  ('explanation', :REV, 'select public.save_question_explanation(%L, null, ''x'')'), ('edit', :ADMIN, 'select public.edit_question(%L, ''x'', ''["1","2","3","4"]'', '''', null)'),
  ('flag', :REV, 'select public.flag_question(%L, ''x'')')) c(w, who, q);
select pg_temp.expect('reopening one question reopens the paper', pg_temp.by(:ADMIN, format('select public.reopen_question(%L)', :'q1')) || (select status::text from public.projects where id = :'pid'), '^ok:');
select pg_temp.expect('the paper is in review', (select status::text from public.projects where id = :'pid'), '^in_review$');

-- ── Reviewers who leave ──────────────────────────────────────────────────
select pg_temp.expect('a reviewer sees the assigned questions', pg_temp.by(:REV, 'select count(*) from public.questions'), '^ok:3$');
select pg_temp.by(:ADMIN, format('select public.revoke_review_assignment(%L)', :'a1'));
select pg_temp.expect('a revoked reviewer sees none', pg_temp.by(:REV, 'select count(*) from public.questions'), '^ok:0$');
select pg_temp.expect('and not the paper', pg_temp.by(:REV, format('select count(*) from public.projects where id = %L', :'pid')), '^ok:0$');
update public.profiles set role = 'pending' where id = :REV2;
select pg_temp.expect('the ex-reviewer sees no questions', pg_temp.by(:REV2, 'select count(*) from public.questions'), '^ok:0$');
select pg_temp.expect('nor the paper', pg_temp.by(:REV2, format('select count(*) from public.projects where id = %L', :'pid')), '^ok:0$');
select pg_temp.expect('neither can write: ' || c.w, pg_temp.by(p.who, format(c.q, :'q1', :'pid')), '^denied:You cannot')
from (values (:REV), (:REV2)) p(who), (values ('verify', 'select public.review_question(%L, ''p'', '''')'), ('flag', 'select public.flag_question(%L, ''x'')'),
  ('edit', 'select public.edit_question(%L, ''x'', ''["1","2","3","4"]'', '''', null)'), ('picture', 'select public.set_question_image_path(%L, %L, null)')) c(w, q);

-- ── Payments ─────────────────────────────────────────────────────────────
update public.products set price_minor = 50000, currency = 'ETB', active = true where id = 'all_papers_lifetime';
update public.payment_methods set account_name = 'Test Account', account_number = '0900000000', enabled = true where id = 'telebirr';
create function pg_temp.order_for(u text, k text) returns text language sql as $$
  select substr(pg_temp.by('service', format($q$select order_id::text from public.create_purchase_order(%L, 'all_papers_lifetime', %L)$q$, u, k)), 4) $$;
create function pg_temp.report(u text, o text, ref text, days int) returns text language sql as $$
  select pg_temp.by('service', format($q$select public.submit_payment(%L, %L, 'telebirr', %L, 50000, now() - make_interval(days => %s), null)$q$, u, o, ref, days)) $$;
select pg_temp.order_for(:STU, 'fix-key-0001') as o1 \gset
select pg_temp.expect('a transfer older than the app offers is refused', pg_temp.report(:STU, :'o1', 'FIX-0001', 40), '^ok:invalid_date$');
select pg_temp.expect('a first report', pg_temp.report(:STU, :'o1', 'FIXTYPO1', 3), '^ok:submitted$');
select pg_temp.expect('is rejected', pg_temp.by(:ADMIN, format($q$select public.reject_payment(%L, 'Not found')$q$, :'o1')), '^ok:rejected$');
select pg_temp.order_for(:STU, 'fix-key-0002') as o2 \gset
select pg_temp.expect('the student reports again with the true, earlier date', pg_temp.report(:STU, :'o2', 'FIX-0001', 3), '^ok:submitted$');
select pg_temp.expect('approved', pg_temp.by(:ADMIN, format('select public.approve_payment(%L, 50000)', :'o2')), '^ok:approved$');
select pg_temp.expect('refunded', pg_temp.by(:ADMIN, format($q$select public.revoke_payment(%L, 'Refunded')$q$, :'o2')), '^ok:revoked$');
select pg_temp.order_for(:STU2, 'fix-key-0003') as o3 \gset
select pg_temp.expect('someone else reports the refunded transfer', pg_temp.report(:STU2, :'o3', 'FIX-0001', 3), '^ok:submitted$');
select pg_temp.expect('and cannot be approved with it', pg_temp.by(:ADMIN, format('select public.approve_payment(%L, 50000)', :'o3')), 'already paid for order');
select pg_temp.by(:ADMIN, format($q$select public.reject_payment(%L, 'Refunded transfer')$q$, :'o3'));
select pg_temp.order_for(:STU2, 'fix-key-0004') as o4 \gset
select pg_temp.expect('a rejected number can be reported', pg_temp.report(:STU2, :'o4', 'FIXTYPO1', 3), '^ok:submitted$');
select pg_temp.order_for(:STU, 'fix-key-0005') as o5 \gset
select pg_temp.expect('dashes do not make a claimed number new', pg_temp.report(:STU, :'o5', 'FIX-TYPO-1', 3), '^ok:reference_in_use$');
select pg_temp.expect('a student cannot read the administrator''s note', pg_temp.by(:STU, 'select admin_note from public.purchase_orders limit 1'), '^denied:permission');

-- ── Papers and teams ─────────────────────────────────────────────────────
select substr(pg_temp.by(:ADMIN, $q$select public.create_project('2017 Physics', 2017, 'Physics', 'natural_science')$q$), 4) as p2 \gset
select pg_temp.expect('a new paper is a draft with its creator as a member',
  (select p.status || '/' || m.role from public.projects p join public.project_members m on m.project_id = p.id and m.user_id = :ADMIN where p.id = :'p2'), '^draft/admin$');
select pg_temp.expect('and is in the audit log', (select count(*)::text from public.audit_events where entity_id = :'p2'), '^[1-9]');
update public.profiles set role = 'reviewer' where id = :REV2;
select pg_temp.expect('a reviewer cannot create a paper', pg_temp.by(:REV2, $q$select public.create_project('x', 2017, 'Physics', 'natural_science')$q$), '^denied');
select pg_temp.expect('nor add anyone to one', pg_temp.by(:REV2, format($q$insert into public.project_members (project_id, user_id, role) values (%L, %L, 'reviewer') returning 1$q$, :'p2', :REV2)), '^denied');
select pg_temp.expect('nor assign a reviewer', pg_temp.by(:REV2, format('select public.assign_reviewer(%L, %L, null, null)', :'p2', :REV2)), '^denied');
select pg_temp.expect('an unassigned reviewer does not see the paper', pg_temp.by(:REV2, format('select count(*) from public.projects where id = %L', :'p2')), '^ok:0$');
select pg_temp.expect('an admin assigns one', pg_temp.by(:ADMIN, format('select public.assign_reviewer(%L, %L, null, null)', :'p2', :REV2)), '^ok');
select pg_temp.expect('who now sees it', pg_temp.by(:REV2, format('select count(*) from public.projects where id = %L', :'p2')), '^ok:1$');
select pg_temp.expect('nobody writes the audit log by hand: ' || w.n, pg_temp.by(w.who, $q$insert into public.audit_events (action, entity_type) values ('x', 'y') returning 1$q$), '^denied')
from (values ('admin', :ADMIN), ('reviewer', :REV2)) w(n, who);

\echo 'all studio fix checks passed'
