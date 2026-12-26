-- Source imports, change review, revision history and the rights gate
-- (migration 20261224000000). Run by run.sh after access.sql, against the same
-- throwaway database. Every check raises an exception on failure.

\set ON_ERROR_STOP 1
set client_min_messages = warning;

\set OWNER '''00000000-0000-0000-0000-0000000005a1'''
\set ADMIN '''00000000-0000-0000-0000-0000000005a2'''
\set REVIEWER '''00000000-0000-0000-0000-0000000005a3'''
\set OTHER '''00000000-0000-0000-0000-0000000005a4'''

insert into auth.users (id, email) values
  (:OWNER, 'src-owner@test'), (:ADMIN, 'src-admin@test'), (:REVIEWER, 'src-reviewer@test'), (:OTHER, 'src-other@test');
update public.profiles set role = 'owner' where id = :OWNER;
update public.profiles set role = 'admin' where id = :ADMIN;
update public.profiles set role = 'reviewer' where id in (:REVIEWER, :OTHER);

create function pg_temp.as_user(uid text) returns void language plpgsql as $$
begin
  if uid is null then
    perform set_config('role', 'anon', true);
    perform set_config('request.jwt.claim.sub', '', true);
    perform set_config('request.jwt.claim.role', 'anon', true);
  else
    perform set_config('role', 'authenticated', true);
    perform set_config('request.jwt.claim.sub', uid, true);
    perform set_config('request.jwt.claim.role', 'authenticated', true);
  end if;
end $$;

-- run_as(persona, scalar query) → result text, committed; 'error:<message>' on failure (rolled back).
create function pg_temp.run_as(uid text, q text) returns text language plpgsql as $$
declare r text;
begin
  begin
    perform pg_temp.as_user(uid);
    execute q into r;
    perform set_config('role', 'postgres', true);
    return coalesce(r, '');
  exception when others then
    perform set_config('role', 'postgres', true);
    return 'error:' || sqlerrm;
  end;
end $$;

-- probe(persona, statement) → 'allowed:<rows>' or 'denied:<message>'; always rolled back.
create function pg_temp.probe(uid text, stmt text) returns text language plpgsql as $$
declare n bigint; msg text;
begin
  begin
    perform pg_temp.as_user(uid);
    execute stmt;
    get diagnostics n = row_count;
    raise exception 'rollback:%', n;
  exception when others then
    msg := sqlerrm;
  end;
  perform set_config('role', 'postgres', true);
  if msg like 'rollback:%' then return 'allowed:' || substr(msg, 10); end if;
  return 'denied:' || msg;
end $$;

create function pg_temp.expect(label text, actual text, pattern text) returns void language plpgsql as $$
begin
  if actual is null or actual !~ pattern then
    raise exception 'FAILED %: got % (expected %)', label, coalesce(actual, 'null'), pattern;
  end if;
  raise notice 'ok  %', label;
end $$;

-- A question as the content repository gives it.
create function pg_temp.q(n int, prompt text, answer int default 0, expl text default 'Because.', fig text default null) returns jsonb
language sql as $$
  select jsonb_build_object('source_key', '2016/physics#' || n, 'number', n, 'prompt', prompt,
    'choices', jsonb_build_array('a' || n, 'b' || n, 'c' || n, 'd' || n), 'correct_choice_index', answer,
    'explanation', expl, 'source_page', 1 + n / 10, 'figure_sha256', fig);
$$;

create function pg_temp.payload(commit_char text, questions jsonb, rights text default 'public_exam_unverified') returns text
language sql as $$
  select jsonb_build_object(
    'source_repository', 'example-owner/example-content',
    'commit_sha', repeat(commit_char, 40),
    'manifest_sha256', repeat('a', 64),
    'paper', jsonb_build_object('paper_key', '2016/physics', 'pack_id', 'physics-2016-natural_science',
      'title', 'EUEE Physics 2016', 'year', 2016, 'subject', 'Physics', 'stream', 'natural_science',
      'question_file_path', 'papers/2016/physics/physics-2016.json', 'question_file_sha256', repeat(commit_char, 64),
      'content_sha256', repeat(commit_char, 64), 'rights_basis', rights,
      'provenance', jsonb_build_object('booklet_code', '175', 'origin_verified', false)),
    'questions', questions)::text;
$$;

set client_min_messages = notice;

\set FIG '''ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff'''
select pg_temp.payload('1', jsonb_build_array(pg_temp.q(1, 'One?'), pg_temp.q(2, 'Two?', 1), pg_temp.q(4, 'Four?', 2, 'Since.', :FIG))) as p1 \gset

-- ── Who may import ──────────────────────────────────────────────────────
select pg_temp.expect('a reviewer cannot import', pg_temp.run_as(:REVIEWER,
  format($q$select public.import_source_paper(%L::jsonb)::text$q$, :'p1')), '^error:Only admins can import papers');
select pg_temp.expect('anon cannot call the importer', pg_temp.probe(null,
  format($q$select public.import_source_paper(%L::jsonb)$q$, :'p1')), '^denied:permission denied');
select pg_temp.expect('nobody writes import tables directly', pg_temp.probe(:ADMIN,
  $q$insert into public.source_paper_imports (project_id, source_repository, paper_key, pack_id, question_file_path, baseline_commit_sha,
     baseline_question_file_sha256, rights_basis, imported_by) select id, 'a/b', '2016/physics', 'x', 'papers/2016/physics/physics-2016.json',
     repeat('1', 40), repeat('1', 64), 'own_work', created_by from public.projects limit 1$q$), '^denied:permission denied');

-- ── First import ────────────────────────────────────────────────────────
select pg_temp.expect('a dry run says it would create the paper', pg_temp.run_as(:ADMIN,
  format($q$select public.import_source_paper(%L::jsonb, true)->>'result'$q$, :'p1')), '^would_create$');
select pg_temp.expect('the dry run wrote nothing', (select count(*)::text from public.source_paper_imports), '^0$');

select pg_temp.expect('an invalid question rolls back the whole import', pg_temp.run_as(:ADMIN,
  format($q$select public.import_source_paper(%L::jsonb)::text$q$, pg_temp.payload('1',
    jsonb_build_array(pg_temp.q(1, 'One?'), pg_temp.q(2, 'Two?') || '{"choices":["x","y","z"]}'::jsonb)))), '^error:Invalid question 2: needs four choices');
select pg_temp.expect('nothing of the failed import remains',
  (select count(*)::text from public.projects where title = 'EUEE Physics 2016'), '^0$');
select pg_temp.expect('a wrong pack id is refused', pg_temp.run_as(:ADMIN,
  format($q$select public.import_source_paper(jsonb_set(%L::jsonb, '{paper,pack_id}', '"physics-2016-social_science"'))::text$q$, :'p1')),
  '^error:Pack id does not match');
select pg_temp.expect('duplicate source keys are refused', pg_temp.run_as(:ADMIN,
  format($q$select public.import_source_paper(%L::jsonb)::text$q$, pg_temp.payload('1', jsonb_build_array(pg_temp.q(1, 'One?'), pg_temp.q(1, 'Again?'))))),
  '^error:Duplicate source question keys');
select pg_temp.expect('a key that does not match its number is refused', pg_temp.run_as(:ADMIN,
  format($q$select public.import_source_paper(%L::jsonb)::text$q$, pg_temp.payload('1', jsonb_build_array(pg_temp.q(1, 'One?') || '{"number": 7}'::jsonb)))),
  '^error:Invalid question 1: source_key');
select pg_temp.expect('repeated choices are refused', pg_temp.run_as(:ADMIN,
  format($q$select public.import_source_paper(%L::jsonb)::text$q$, pg_temp.payload('1', jsonb_build_array(pg_temp.q(1, 'One?') || '{"choices":["a","a","b","c"]}'::jsonb)))),
  '^error:Invalid question 1: choices are not distinct');
select pg_temp.expect('a missing rights basis is refused', pg_temp.run_as(:ADMIN,
  format($q$select public.import_source_paper(%L::jsonb)::text$q$, pg_temp.payload('1', jsonb_build_array(pg_temp.q(1, 'One?')), ''))),
  '^error:Missing rights basis');

select pg_temp.run_as(:ADMIN, format($q$select public.import_source_paper(%L::jsonb)::text$q$, :'p1')) as r1 \gset
select pg_temp.expect('the admin imports the paper', (:'r1'::jsonb)->>'result', '^created$');
select (:'r1'::jsonb)->>'project_id' as pid \gset
select pg_temp.expect('three questions in file order', (select string_agg(source_key, ',' order by order_index) from public.questions where project_id = :'pid'),
  '^2016/physics#1,2016/physics#2,2016/physics#4$');
select pg_temp.expect('imported questions are unverified with no answer chosen',
  (select string_agg(status || '/' || correct_answer || '/' || coalesce(verified_by::text, '-'), ',') from public.questions where project_id = :'pid'),
  '^unverified//-,unverified//-,unverified//-$');
select pg_temp.expect('the source answer is only a suggestion',
  (select string_agg(ai_predicted_choice_index::text, ',' order by order_index) from public.questions where project_id = :'pid'), '^0,1,2$');
select pg_temp.expect('the source explanation is a draft',
  (select string_agg(coalesce(explanation_draft, '-') || '|' || explanation, ',' order by order_index) from public.questions where project_id = :'pid'),
  '^Because\.\|,Because\.\|,Since\.\|$');
select pg_temp.expect('the result lists the figure to upload',
  (select string_agg(coalesce(e->>'figure_sha256', '-'), ',') from jsonb_array_elements((:'r1'::jsonb)->'questions') e), '^-,-,f{64}$');
select pg_temp.expect('the paper is a project in review, not approved',
  (select status::text from public.projects where id = :'pid'), '^in_review$');
select pg_temp.expect('provenance records the commit and file hash',
  (select baseline_commit_sha || '|' || baseline_question_file_sha256 || '|' || rights_basis || '|' || (provenance->>'origin_verified')
     from public.source_paper_imports where project_id = :'pid'), '^1{40}\|1{64}\|public_exam_unverified\|false$');
select pg_temp.expect('the import run is recorded with who imported it',
  (select result || '|' || r.imported_by::text from public.source_import_runs r join public.source_paper_imports i on i.id = r.import_id where i.project_id = :'pid'),
  '^created\|00000000-0000-0000-0000-0000000005a2$');

-- ── Idempotency ─────────────────────────────────────────────────────────
select pg_temp.expect('importing the same commit again does nothing', pg_temp.run_as(:ADMIN,
  format($q$select public.import_source_paper(%L::jsonb)->>'result'$q$, :'p1')), '^already_imported$');
select pg_temp.expect('no duplicate project or questions',
  (select count(*)::text || '/' || (select count(*) from public.questions where project_id = :'pid') from public.source_paper_imports), '^1/3$');

-- ── Review happens; the same content arrives in a new commit ────────────
select pg_temp.expect('the admin assigns a reviewer', pg_temp.run_as(:ADMIN,
  format($q$select public.assign_reviewer(%L, %L, null, null)::text$q$, :'pid', :REVIEWER)), '^[0-9a-f-]{36}$');
select id as q1 from public.questions where project_id = :'pid' and source_key = '2016/physics#1' \gset
select id as q2 from public.questions where project_id = :'pid' and source_key = '2016/physics#2' \gset
select id as q4 from public.questions where project_id = :'pid' and source_key = '2016/physics#4' \gset
select pg_temp.expect('the reviewer corrects a typo', pg_temp.run_as(:REVIEWER,
  format($q$select public.edit_question(%L, 'One (corrected)?', '["a1","b1","c1","d1"]'::jsonb, '', 'Because.')::text$q$, :'q1')), '^$');
select pg_temp.expect('the correction is in the revision history with who made it',
  (select reason is null and actor_id::text = '00000000-0000-0000-0000-0000000005a3' and fields = '{question_text}'
          and before->>'question_text' = 'One?' and after->>'question_text' = 'One (corrected)?'
   from public.question_revisions where question_id = :'q1')::text, '^true$');
select pg_temp.expect('the reviewer verifies it', pg_temp.run_as(:REVIEWER,
  format($q$select public.verify_question(%L, 'a1')::text$q$, :'q1')), '^in_review$');
select pg_temp.expect('a reviewer cannot read import runs', pg_temp.run_as(:REVIEWER,
  $q$select count(*)::text from public.source_import_runs$q$), '^0$');
select pg_temp.expect('the assigned reviewer can see where the paper came from', pg_temp.run_as(:REVIEWER,
  format($q$select paper_key from public.source_paper_imports where project_id = %L$q$, :'pid')), '^2016/physics$');
select pg_temp.expect('another reviewer cannot', pg_temp.run_as(:OTHER,
  $q$select count(*)::text from public.source_paper_imports$q$), '^0$');

select pg_temp.payload('2', jsonb_build_array(pg_temp.q(1, 'One?'), pg_temp.q(2, 'Two?', 1), pg_temp.q(4, 'Four?', 2, 'Since.', :FIG))) as p2 \gset
select pg_temp.expect('a dry run of unchanged content says identical', pg_temp.run_as(:ADMIN,
  format($q$select public.import_source_paper(%L::jsonb, true)->>'result'$q$, :'p2')), '^identical$');
select pg_temp.expect('unchanged content in a new commit is recorded as identical', pg_temp.run_as(:ADMIN,
  format($q$select public.import_source_paper(%L::jsonb)->>'result'$q$, :'p2')), '^identical$');
select pg_temp.expect('the reviewed text and verification survive',
  (select question_text || '|' || status from public.questions where id = :'q1'), '^One \(corrected\)\?\|verified$');
select pg_temp.expect('the baseline moves to the new commit',
  (select baseline_commit_sha from public.source_paper_imports where project_id = :'pid'), '^2{40}$');

-- ── The source changes ──────────────────────────────────────────────────
select pg_temp.payload('3', jsonb_build_array(
  pg_temp.q(1, 'One, reworded?'), pg_temp.q(2, 'Two?', 3, 'A better reason.'), pg_temp.q(5, 'Five?'))) as p3 \gset
select pg_temp.expect('a dry run lists the changes without writing', pg_temp.run_as(:ADMIN,
  format($q$select (select string_agg(c->>'kind', ',' order by c->>'kind') from jsonb_array_elements(public.import_source_paper(%L::jsonb, true)->'changes') c)$q$, :'p3')),
  '^added,answer_suggestion_changed,explanation_changed,prompt_changed,removed$');
select pg_temp.expect('the dry run left no change rows', (select count(*)::text from public.source_question_changes), '^0$');
select pg_temp.expect('the import records changes for review', pg_temp.run_as(:ADMIN,
  format($q$select public.import_source_paper(%L::jsonb)->>'change_count'$q$, :'p3')), '^5$');
select pg_temp.expect('nothing reviewed was overwritten',
  (select question_text || '|' || status || '|' || ai_predicted_choice_index from public.questions where id = :'q1'), '^One \(corrected\)\?\|verified\|0$');
select pg_temp.expect('the removed question is still there',
  (select count(*)::text from public.questions where project_id = :'pid'), '^3$');
select pg_temp.expect('the baseline does not move while changes wait',
  (select baseline_commit_sha from public.source_paper_imports where project_id = :'pid'), '^2{40}$');
select pg_temp.expect('another commit cannot be imported until they are resolved', pg_temp.run_as(:ADMIN,
  format($q$select public.import_source_paper(%L::jsonb)::text$q$, pg_temp.payload('4', jsonb_build_array(pg_temp.q(1, 'x?'))))),
  '^error:Resolve the pending source changes');
select pg_temp.expect('a dry run reports the block', pg_temp.run_as(:ADMIN,
  format($q$select public.import_source_paper(%L::jsonb, true)->>'result'$q$, pg_temp.payload('4', jsonb_build_array(pg_temp.q(1, 'x?'))))),
  '^blocked_pending$');
select pg_temp.expect('pending changes block publication', pg_temp.run_as(:ADMIN,
  format($q$select public.paper_distribution_eligibility(%L)->>'reason'$q$, :'pid')), 'source change\(s\) are waiting');

select id as c_prompt from public.source_question_changes where kind = 'prompt_changed' \gset
select id as c_answer from public.source_question_changes where kind = 'answer_suggestion_changed' \gset
select id as c_expl from public.source_question_changes where kind = 'explanation_changed' \gset
select id as c_removed from public.source_question_changes where kind = 'removed' \gset
select id as c_added from public.source_question_changes where kind = 'added' \gset

select pg_temp.expect('a reviewer cannot resolve source changes', pg_temp.run_as(:REVIEWER,
  format($q$select public.resolve_source_change(%L, true)::text$q$, :'c_prompt')), '^error:Only admins');
select pg_temp.expect('a reviewer cannot read source changes', pg_temp.run_as(:REVIEWER,
  $q$select count(*)::text from public.source_question_changes$q$), '^0$');

-- Reject: the reviewed explanation stays.
select pg_temp.expect('the admin rejects the explanation change', pg_temp.run_as(:ADMIN,
  format($q$select public.resolve_source_change(%L, false, 'Our explanation is clearer')::text$q$, :'c_expl')), :'q2');
select pg_temp.expect('the explanation is unchanged',
  (select explanation_draft from public.questions where id = :'q2'), '^Because\.$');
select pg_temp.expect('resolving twice is refused', pg_temp.run_as(:ADMIN,
  format($q$select public.resolve_source_change(%L, false)::text$q$, :'c_expl')), '^error:This source change is already resolved');

-- Accept: the source wording replaces the reviewed text, and review starts again.
select pg_temp.expect('the admin accepts the reworded prompt', pg_temp.run_as(:ADMIN,
  format($q$select public.resolve_source_change(%L, true, 'Source rewording is right')::text$q$, :'c_prompt')), :'q1');
select pg_temp.expect('the question has the new text and needs review again',
  (select question_text || '|' || status || '|' || coalesce(verified_by::text, '-') from public.questions where id = :'q1'), '^One, reworded\?\|unverified\|-$');
select pg_temp.expect('the revision records the reason',
  (select reason from public.question_revisions where question_id = :'q1' order by revision desc limit 1), '^source change prompt_changed accepted \(Source rewording is right\)$');
select pg_temp.expect('the answer suggestion change is accepted', pg_temp.run_as(:ADMIN,
  format($q$select public.resolve_source_change(%L, true)::text$q$, :'c_answer')), :'q2');
select pg_temp.expect('the suggestion is updated and the question is unverified',
  (select ai_predicted_choice_index || '|' || status from public.questions where id = :'q2'), '^3\|unverified$');
select pg_temp.expect('the removal is accepted as a flag, not a deletion', pg_temp.run_as(:ADMIN,
  format($q$select public.resolve_source_change(%L, true)::text$q$, :'c_removed')), :'q4');
select pg_temp.expect('the removed question is flagged and kept',
  (select status || '|' || flag_note from public.questions where id = :'q4'), '^flagged\|Removed from the source repository');
select pg_temp.run_as(:ADMIN, format($q$select public.resolve_source_change(%L, true)::text$q$, :'c_added')) as q5 \gset
select pg_temp.expect('the addition becomes a new unverified question at the end',
  (select source_key || '|' || status || '|' || order_index from public.questions where id = :'q5'), '^2016/physics#5\|unverified\|3$');
select pg_temp.expect('with every change resolved the baseline is the new commit',
  (select baseline_commit_sha from public.source_paper_imports where project_id = :'pid'), '^3{40}$');

-- The rejected explanation is not raised again by the same source.
select pg_temp.payload('5', jsonb_build_array(
  pg_temp.q(1, 'One, reworded?'), pg_temp.q(2, 'Two?', 3, 'A better reason.'), pg_temp.q(5, 'Five?'))) as p5 \gset
select pg_temp.expect('a rejected change is not raised again', pg_temp.run_as(:ADMIN,
  format($q$select public.import_source_paper(%L::jsonb)->>'result'$q$, :'p5')), '^identical$');

-- Reordering is recorded, never applied.
select pg_temp.payload('6', jsonb_build_array(
  pg_temp.q(2, 'Two?', 3, 'A better reason.'), pg_temp.q(1, 'One, reworded?'), pg_temp.q(5, 'Five?'))) as p6 \gset
select pg_temp.expect('a reorder is detected', pg_temp.run_as(:ADMIN,
  format($q$select (select string_agg(c->>'source_key', ',' order by c->>'source_key') from jsonb_array_elements(public.import_source_paper(%L::jsonb, true)->'changes') c)$q$, :'p6')),
  '^2016/physics#1,2016/physics#2$');
select pg_temp.run_as(:ADMIN, format($q$select public.import_source_paper(%L::jsonb)->>'result'$q$, :'p6')) as r6 \gset
select pg_temp.expect('a reorder waits for review', :'r6', '^changes_pending$');
select pg_temp.expect('accepting a reorder keeps the order', pg_temp.run_as(:ADMIN,
  $q$select string_agg(public.resolve_source_change(id, true)::text, ',') from public.source_question_changes where status = 'pending'$q$), '.');
select pg_temp.expect('the studio order is unchanged',
  (select string_agg(source_key, ',' order by order_index) from public.questions where project_id = :'pid'), '^2016/physics#1,2016/physics#2,2016/physics#4,2016/physics#5$');

-- A figure change needs the new figure uploaded first.
select pg_temp.payload('7', jsonb_build_array(
  pg_temp.q(2, 'Two?', 3, 'A better reason.'), pg_temp.q(1, 'One, reworded?', 0, 'Because.', :FIG), pg_temp.q(5, 'Five?'))) as p7 \gset
select pg_temp.expect('a new figure is detected', pg_temp.run_as(:ADMIN,
  format($q$select public.import_source_paper(%L::jsonb)->>'change_count'$q$, :'p7')), '^1$');
select id as c_fig from public.source_question_changes where kind = 'figure_changed' and status = 'pending' \gset
select pg_temp.expect('accepting without the uploaded figure is refused', pg_temp.run_as(:ADMIN,
  format($q$select public.resolve_source_change(%L, true)::text$q$, :'c_fig')), '^error:Upload the new figure');
select pg_temp.expect('a path for another question is refused', pg_temp.run_as(:ADMIN,
  format($q$select public.resolve_source_change(%L, true, null, %L)::text$q$, :'c_fig', :'pid' || '/' || :'q2' || '/x.png')), '^error:Image path does not belong');
insert into storage.objects (bucket_id, name) values ('question-images', :'pid' || '/' || :'q1' || '/' || repeat('f', 64) || '.png');
select pg_temp.expect('with the figure uploaded the change is accepted', pg_temp.run_as(:ADMIN,
  format($q$select public.resolve_source_change(%L, true, null, %L)::text$q$, :'c_fig', :'pid' || '/' || :'q1' || '/' || repeat('f', 64) || '.png')), :'q1');
select pg_temp.expect('the figure is attached', (select image_path from public.questions where id = :'q1'), 'f{64}\.png$');

-- ── Revision history cannot be rewritten ───────────────────────────────
select pg_temp.expect('revisions cannot be edited', pg_temp.probe(:ADMIN,
  $q$update public.question_revisions set reason = 'x'$q$), '^denied');
do $$ begin
  begin
    delete from public.question_revisions;
    raise exception 'FAILED revisions deleted';
  exception when insufficient_privilege then raise notice 'ok  revisions cannot be deleted, even by the database owner';
  end;
end $$;

-- ── Rights gate ─────────────────────────────────────────────────────────
select pg_temp.expect('an unverified-rights paper is not eligible', pg_temp.run_as(:ADMIN,
  format($q$select (public.paper_distribution_eligibility(%L)->>'eligible') || '|' || (public.paper_distribution_eligibility(%L)->>'rights_basis')$q$, :'pid', :'pid')),
  '^false\|public_exam_unverified$');
select pg_temp.expect('an admin cannot record a rights exception', pg_temp.run_as(:ADMIN,
  $q$select public.grant_rights_exception('example-owner/example-content', '2016/physics', 'Letter from the exam authority, ref 123')::text$q$),
  '^error:Only the owner');
select pg_temp.expect('an exception needs its documentation', pg_temp.run_as(:OWNER,
  $q$select public.grant_rights_exception('example-owner/example-content', '2016/physics', ' ')::text$q$), '^error:A rights exception needs');
select pg_temp.run_as(:OWNER,
  $q$select public.grant_rights_exception('example-owner/example-content', '2016/physics', 'Legal opinion on file, ref 2026-12')::text$q$) as exc \gset
select pg_temp.expect('the owner records a documented exception', :'exc', '^[0-9a-f-]{36}$');
select pg_temp.expect('a missing source picture still blocks it', pg_temp.run_as(:ADMIN,
  format($q$select public.paper_distribution_eligibility(%L)->>'reason'$q$, :'pid')), 'missing their picture');
select pg_temp.expect('until an admin says those questions need none', pg_temp.run_as(:ADMIN,
  format($q$select count(public.set_question_image_path(id, project_id, null))::text from public.questions where project_id = %L and image_path is null and source_hashes->>'figure' <> ''$q$, :'pid')), '^0$');
select pg_temp.expect('the paper becomes eligible through the exception', pg_temp.run_as(:ADMIN,
  format($q$select (public.paper_distribution_eligibility(%L)->>'exception_id')$q$, :'pid')), :'exc');
select pg_temp.expect('the exception is in the audit log',
  (select count(*)::text from public.content_audit_log where action = 'rights_exception.granted'), '^1$');
select pg_temp.expect('a second active exception for the same paper is refused', pg_temp.run_as(:OWNER,
  $q$select public.grant_rights_exception('example-owner/example-content', '2016/physics', 'Another document, ref 999')::text$q$), '^error:duplicate key');
select pg_temp.expect('the owner revokes it', pg_temp.run_as(:OWNER,
  format($q$select public.revoke_rights_exception(%L, 'Opinion withdrawn')::text$q$, :'exc')), '^$');
select pg_temp.expect('the paper is blocked again', pg_temp.run_as(:ADMIN,
  format($q$select public.paper_distribution_eligibility(%L)->>'eligible'$q$, :'pid')), '^false$');
select pg_temp.expect('a reviewer cannot check eligibility', pg_temp.run_as(:REVIEWER,
  format($q$select public.paper_distribution_eligibility(%L)::text$q$, :'pid')), '^error:Only admins');

select pg_temp.run_as(:ADMIN, $q$select public.create_project('Manual paper', 2015, 'Chemistry', 'natural_science')::text$q$) as manual \gset
select pg_temp.expect('a manually uploaded paper is not gated', pg_temp.run_as(:ADMIN,
  format($q$select (public.paper_distribution_eligibility(%L)->>'source_imported') || '|' || (public.paper_distribution_eligibility(%L)->>'eligible')$q$, :'manual', :'manual')),
  '^false\|true$');
select pg_temp.expect('the manual upload still works and still makes unverified questions', pg_temp.run_as(:ADMIN,
  format($q$select public.import_manual_questions(%L, '{"questions":[{"prompt":"M?","choices":["1","2","3","4"],"correct_choice_index":1,"explanation":"E"}]}'::jsonb, 'm.json')::text$q$, :'manual')), '^1$');
select pg_temp.expect('manual questions have no source identity',
  (select coalesce(source_key, '-') || '|' || status from public.questions where project_id = :'manual'), '^-\|unverified$');

-- ── Approved papers are not changed under the reviewer's feet ──────────
update public.questions set status = 'verified', verified_by = :REVIEWER, verified_at = now(), correct_answer = choices->>0 where project_id = :'pid';
update public.projects set status = 'approved' where id = :'pid';
select pg_temp.payload('8', jsonb_build_array(
  pg_temp.q(2, 'Two, again?', 3, 'A better reason.'), pg_temp.q(1, 'One, reworded?', 0, 'Because.', :FIG), pg_temp.q(5, 'Five?'))) as p8 \gset
select pg_temp.expect('a change to an approved paper is recorded', pg_temp.run_as(:ADMIN,
  format($q$select public.import_source_paper(%L::jsonb)->>'result'$q$, :'p8')), '^changes_pending$');
select id as c_approved from public.source_question_changes where status = 'pending' \gset
select pg_temp.expect('but cannot be applied until the paper is reopened', pg_temp.run_as(:ADMIN,
  format($q$select public.resolve_source_change(%L, true)::text$q$, :'c_approved')), '^error:Reopen the paper');
select pg_temp.expect('the approved paper is untouched',
  (select string_agg(status::text, ',') from public.questions where project_id = :'pid'), '^verified,verified,verified,verified$');

\echo 'all content source checks passed'
