-- Studio fixes from the December 2026 audit (docs/decisions.md 057).
-- Additive: no table, row or file is removed.
--
--   1. Staff roles: a profile row cannot be moved or inserted as an administrator.
--   2. Reviewers lose access when their assignment or role is taken away.
--   3. A paper that is approved cannot change without being reopened, and a
--      wrong verified answer can be reopened at any time before that.
--   4. Papers the app would refuse are stopped at review and approval.
--   5. Payments: honest re-reports work; admin notes are not shown to students.
--   6. The PDF extraction tool is retired: its functions are closed.

-- ── 1. Staff roles ───────────────────────────────────────────────────────
revoke all on public.profiles from anon, authenticated;
grant select on public.profiles to authenticated;
grant update (role, display_name) on public.profiles to authenticated;
-- Sign-up creates profiles through its trigger; the server key never does.
revoke insert, delete, truncate on public.profiles from service_role;

create or replace function public.guard_profile_role()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $$
declare v_uid uuid := auth.uid();
begin
  if tg_op = 'INSERT' then
    if new.role in ('owner', 'admin') and (coalesce(auth.role(), '') = 'service_role' or current_setting('role', true) = 'service_role') then
      raise exception 'administrator roles cannot be given with the service key' using errcode = '42501';
    end if;
    if new.role in ('owner', 'admin') and v_uid is not null
       and not exists (select 1 from profiles where id = v_uid and role = 'owner') then
      raise exception 'only an owner can appoint an administrator' using errcode = '42501';
    end if;
    return new;
  end if;
  if new.id is distinct from old.id then
    raise exception 'a profile cannot be moved to another account' using errcode = '42501';
  end if;
  if new.role is distinct from old.role
     and (new.role in ('owner', 'admin') or old.role in ('owner', 'admin'))
     and (coalesce(auth.role(), '') = 'service_role' or current_setting('role', true) = 'service_role') then
    raise exception 'administrator roles cannot be changed with the service key' using errcode = '42501';
  end if;
  if new.role is distinct from old.role
     and (new.role in ('owner', 'admin') or old.role in ('owner', 'admin'))
     and v_uid is not null
     and not exists (select 1 from profiles where id = v_uid and role = 'owner') then
    raise exception 'only an owner can change administrator roles' using errcode = '42501';
  end if;
  if new.role is distinct from old.role and v_uid is not null and v_uid = new.id then
    raise exception 'you cannot change your own role' using errcode = '42501';
  end if;
  return new;
end;
$$;
drop trigger guard_profile_role on public.profiles;
create trigger guard_profile_role before insert or update of id, role on public.profiles
  for each row execute function public.guard_profile_role();


-- Written only through functions: no direct writes, whatever the row rules say.
revoke insert, update, delete, truncate on public.review_assignments, public.notifications, public.manual_imports, public.source_documents,
  public.extraction_jobs, public.extraction_job_pages, public.extraction_questions, public.extraction_visual_assets from anon, authenticated;
revoke truncate on public.projects, public.project_members, public.questions, public.audit_events, public.published_papers from anon, authenticated;

-- The server key cannot forge audit entries; the triggers that write them run as the owner.
revoke execute on function public.content_audit_write(text, text, text, jsonb, jsonb) from public, anon, authenticated, service_role;

-- ── 2. Reviewers ─────────────────────────────────────────────────────────
alter table public.review_assignments add column if not exists revoked_at timestamptz;

create or replace function public.can_review_question(p_question_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $$
  select public.is_admin_or_owner()
    or exists (
      select 1
      from public.questions q
      join public.review_assignments ra on ra.project_id = q.project_id
      where q.id = p_question_id
        and ra.reviewer_id = (select auth.uid())
        and ra.revoked_at is null
        and exists (select 1 from public.profiles p where p.id = ra.reviewer_id and p.role = 'reviewer')
        and (ra.start_order_index is null or q.order_index >= ra.start_order_index)
        and (ra.end_order_index is null or q.order_index <= ra.end_order_index)
    );
$$;

create or replace function public.is_project_member(target_project_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $$
  select public.is_admin_or_owner()
    or (exists (select 1 from public.profiles where id = (select auth.uid()) and role in ('reviewer', 'uploader'))
      and (exists (
      select 1 from public.project_members
      where project_id = target_project_id and user_id = (select auth.uid())
    )
    or exists (
      select 1 from public.projects
      where id = target_project_id and created_by = (select auth.uid())
    )));
$$;

create or replace function public.revoke_review_assignment(p_assignment_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $$
declare a public.review_assignments%rowtype;
begin
  if not public.is_admin_or_owner() then
    raise exception 'Only admins can revoke reviewer assignments' using errcode = '42501';
  end if;
  update public.review_assignments
  set status = 'completed', completed_at = coalesce(completed_at, now()), revoked_at = coalesce(revoked_at, now())
  where id = p_assignment_id returning * into a;
  if not found then raise exception 'Assignment not found' using errcode = 'P0002'; end if;
  -- The last live assignment on the paper gone: so is the membership that shows its files.
  if not exists (select 1 from public.review_assignments where project_id = a.project_id and reviewer_id = a.reviewer_id and revoked_at is null) then
    delete from public.project_members where project_id = a.project_id and user_id = a.reviewer_id and role = 'reviewer';
  end if;
end;
$$;


-- ── 3 and 4. Reviewing and approving ─────────────────────────────────────
-- True when a question was declined a source figure on purpose, so a missing
-- picture is a decision and not a failed upload.
alter table public.questions add column if not exists source_figure_declined boolean not null default false;

-- What the app accepts: at least two choices, none blank, none repeated.
create function public.choices_are_usable(p_choices jsonb) returns boolean
language sql immutable set search_path to 'public' as $$
  select case when jsonb_typeof(p_choices) = 'array' then
    (select count(*) >= 2 and count(*) = count(distinct btrim(c #>> '{}')) and bool_and(jsonb_typeof(c) = 'string' and btrim(c #>> '{}') <> '')
       from jsonb_array_elements(p_choices) c)
  else false end;
$$;

-- Locks the paper, then the question, always in that order, after checking that
-- the caller may work on the question and the paper is still open.
create function public.lock_question_for_review(p_question_id uuid) returns public.questions
language plpgsql security definer set search_path to 'public' as $$
declare q public.questions%rowtype; s public.project_status;
begin
  select * into q from public.questions where id = p_question_id;
  if not found then raise exception 'Question not found' using errcode = 'P0002'; end if;
  if not public.can_edit_question(p_question_id) then raise exception 'You cannot change this question' using errcode = '42501'; end if;
  select status into s from public.projects where id = q.project_id for update;
  if s not in ('draft', 'in_review', 'blocked', 'ready_for_approval') then
    raise exception 'This paper is %. Reopen it before changing a question', s using errcode = '55000';
  end if;
  select * into q from public.questions where id = p_question_id for update;
  return q;
end;
$$;
revoke execute on function public.lock_question_for_review(uuid) from public, anon, authenticated, service_role;
revoke execute on function public.choices_are_usable(jsonb) from public, anon;

drop function public.edit_question(uuid, text, jsonb, text, text);
create or replace function public.edit_question(p_question_id uuid, p_question_text text, p_choices jsonb, p_correct_answer text, p_explanation text, p_expected_updated_at timestamp with time zone DEFAULT NULL::timestamp with time zone)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $$
declare question_row public.questions%rowtype;
begin
  question_row := public.lock_question_for_review(p_question_id);
  -- Not 40001 (serialization failure): the API server retries that one for ever.
  if p_expected_updated_at is not null and p_expected_updated_at is distinct from question_row.updated_at then
    raise exception 'This question changed since you opened it. Reload the page and try again' using errcode = '55000';
  end if;
  if question_row.status = 'verified' then raise exception 'Verified questions must be explicitly reopened before editing' using errcode = '55000'; end if;
  if nullif(btrim(p_question_text), '') is null then raise exception 'Question text is required' using errcode = '22023'; end if;
  if jsonb_typeof(p_choices) <> 'array' or jsonb_array_length(p_choices) <> 4
     or exists (select 1 from jsonb_array_elements(p_choices) choice where jsonb_typeof(choice) <> 'string' or nullif(btrim(choice #>> '{}'), '') is null) then
    raise exception 'Questions require exactly four non-empty choices' using errcode = '22023';
  end if;
  if not public.choices_are_usable(p_choices) then
    raise exception 'Two choices are the same' using errcode = '22023';
  end if;
  if nullif(btrim(coalesce(p_correct_answer, '')), '') is not null
     and not (p_choices @> jsonb_build_array(btrim(p_correct_answer))) then
    raise exception 'Correct answer must match one of the choices' using errcode = '22023';
  end if;
  update public.questions
  set question_text = btrim(p_question_text), choices = p_choices,
      correct_answer = coalesce(btrim(p_correct_answer), ''),
      explanation_draft = coalesce(nullif(btrim(p_explanation), ''), explanation_draft), updated_at = now()
  where id = p_question_id;
  perform public.write_audit_event('question.updated', 'question', p_question_id,
    jsonb_build_object('project_id', question_row.project_id, 'fields', jsonb_build_array('question_text', 'choices', 'correct_answer', 'explanation')));
end;
$$;
revoke execute on function public.edit_question(uuid, text, jsonb, text, text, timestamptz) from public, anon;
grant execute on function public.edit_question(uuid, text, jsonb, text, text, timestamptz) to authenticated;

create or replace function public.flag_question(p_question_id uuid, p_flag_note text DEFAULT ''::text)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $$
declare question_row public.questions%rowtype;
begin
  question_row := public.lock_question_for_review(p_question_id);
  if question_row.status = 'verified' then raise exception 'Verified questions must be explicitly reopened before flagging' using errcode = '55000'; end if;
  update public.questions set status = 'flagged', flag_note = left(coalesce(p_flag_note, ''), 2000), updated_at = now()
  where id = p_question_id;
  perform public.write_audit_event('question.flagged', 'question', p_question_id,
    jsonb_build_object('project_id', question_row.project_id, 'has_note', nullif(btrim(coalesce(p_flag_note, '')), '') is not null));
end;
$$;

create or replace function public.verify_question(p_question_id uuid, p_correct_answer text)
 RETURNS project_status
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $$
declare
  question_row public.questions%rowtype;
  project_status_value public.project_status;
  remaining_count integer;
begin
  question_row := public.lock_question_for_review(p_question_id);
  if question_row.status not in ('unverified', 'flagged') then
    raise exception 'Only unverified or flagged questions can be verified' using errcode = '55000';
  end if;
  if nullif(btrim(p_correct_answer), '') is null or not (question_row.choices @> jsonb_build_array(btrim(p_correct_answer))) then
    raise exception 'Select one of the four choices as the verified answer' using errcode = '22023';
  end if;

  if not public.choices_are_usable(question_row.choices) then
    raise exception 'Fix the choices first: every choice needs text and no two may be the same' using errcode = '22023';
  end if;

  select status into project_status_value from public.projects where id = question_row.project_id;

  update public.questions
  set status = 'verified', correct_answer = btrim(p_correct_answer),
      verified_by = (select auth.uid()), verified_at = now(), flag_note = null, updated_at = now()
  where id = p_question_id;

  update public.review_assignments ra
  set status = 'in_progress'
  where ra.project_id = question_row.project_id
    and ra.reviewer_id = (select auth.uid())
    and ra.status = 'assigned'
    and (ra.start_order_index is null or question_row.order_index >= ra.start_order_index)
    and (ra.end_order_index is null or question_row.order_index <= ra.end_order_index);

  select count(*) into remaining_count
  from public.questions q
  where q.project_id = question_row.project_id and q.status <> 'verified';

  if remaining_count = 0 then
    update public.projects set status = 'ready_for_approval', updated_at = now()
    where id = question_row.project_id;
  elsif project_status_value in ('draft', 'blocked') then
    update public.projects set status = 'in_review', updated_at = now()
    where id = question_row.project_id;
  end if;

  update public.review_assignments ra
  set status = 'completed', completed_at = now()
  where ra.project_id = question_row.project_id
    and ra.reviewer_id = (select auth.uid())
    and ra.status <> 'completed'
    and (ra.start_order_index is null or question_row.order_index >= ra.start_order_index)
    and (ra.end_order_index is null or question_row.order_index <= ra.end_order_index)
    and not exists (
      select 1 from public.questions q
      where q.project_id = ra.project_id and q.status <> 'verified'
        and (ra.start_order_index is null or q.order_index >= ra.start_order_index)
        and (ra.end_order_index is null or q.order_index <= ra.end_order_index)
    );

  perform public.write_audit_event(
    'question.verified', 'question', p_question_id,
    jsonb_build_object('project_id', question_row.project_id, 'correct_answer', btrim(p_correct_answer))
  );
  return case when remaining_count = 0 then 'ready_for_approval'::public.project_status else 'in_review'::public.project_status end;
end;
$$;

create or replace function public.save_question_explanation(p_question_id uuid, p_explanation_draft text, p_explanation text, p_mark_verified boolean DEFAULT false)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $$
declare
  question_row public.questions%rowtype;
begin
  question_row := public.lock_question_for_review(p_question_id);
  if question_row.status <> 'verified' then
    raise exception 'Verify the answer before saving a final explanation' using errcode = '55000';
  end if;
  update public.questions
  set explanation_draft = nullif(btrim(p_explanation_draft), ''),
      explanation = coalesce(btrim(p_explanation), explanation),
      explanation_verified_by = case when p_mark_verified then (select auth.uid()) else explanation_verified_by end,
      explanation_verified_at = case when p_mark_verified then now() else explanation_verified_at end,
      updated_at = now()
  where id = p_question_id;
end;
$$;

-- The review form's one save: the answer and the explanation succeed or fail
-- together. The explanation given here is what students read; blank means none.
create function public.review_question(p_question_id uuid, p_correct_answer text, p_explanation text) returns public.project_status
language plpgsql security definer set search_path to 'public' as $$
declare s public.project_status;
begin
  s := public.verify_question(p_question_id, p_correct_answer);
  perform public.save_question_explanation(p_question_id, '', coalesce(p_explanation, ''), true);
  return s;
end;
$$;
revoke execute on function public.review_question(uuid, text, text) from public, anon;
grant execute on function public.review_question(uuid, text, text) to authenticated;

create or replace function public.reopen_question(p_question_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $$
declare
  question_row public.questions%rowtype;
  project_status_value public.project_status;
begin
  select project_id into question_row.project_id from public.questions where id = p_question_id;
  if not found then raise exception 'Question not found' using errcode = 'P0002'; end if;
  select status into project_status_value from public.projects where id = question_row.project_id for update;
  if not public.is_admin_or_owner() then raise exception 'Only admins can reopen questions' using errcode = '42501'; end if;
  if project_status_value in ('archived') then
    raise exception 'An archived paper cannot be reopened' using errcode = '55000';
  end if;
  select * into question_row from public.questions where id = p_question_id for update;
  if question_row.status <> 'verified' then raise exception 'Only verified questions can be reopened' using errcode = '55000'; end if;
  update public.questions
  set status = 'unverified', verified_by = null, verified_at = null, explanation_verified_by = null, explanation_verified_at = null, flag_note = null, updated_at = now()
  where id = p_question_id;
  update public.projects set status = 'in_review', updated_at = now() where id = question_row.project_id;
  perform public.write_audit_event(
    'question.reopened', 'question', p_question_id,
    jsonb_build_object('project_id', question_row.project_id, 'from_status', 'verified')
  );
  perform public.write_audit_event(
    'project.status_changed', 'project', question_row.project_id,
    jsonb_build_object('from_status', project_status_value, 'to_status', 'in_review', 'reason', 'explicit question reopen')
  );
end;
$$;

create or replace function public.set_question_image_path(p_question_id uuid, p_project_id uuid, p_image_path text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'storage'
AS $$
declare old_path text; q public.questions%rowtype;
begin
  q := public.lock_question_for_review(p_question_id);
  old_path := q.image_path;
  if q.project_id is distinct from p_project_id then raise exception 'Question does not belong to this paper' using errcode = '42501'; end if;
  if p_image_path is not null and not public.is_valid_question_image_path(p_project_id, p_question_id, p_image_path) then
    raise exception 'Image path does not belong to this question or object is missing' using errcode = '22023';
  end if;
  update public.questions set image_path = p_image_path, updated_at = now(),
    source_figure_declined = p_image_path is null and nullif(source_hashes->>'figure', '') is not null
  where id = p_question_id;
  -- The picture is part of what was checked: a verified question is checked again.
  if q.status = 'verified' and old_path is distinct from p_image_path then
    update public.questions set status = 'unverified', verified_by = null, verified_at = null where id = p_question_id;
    update public.projects set status = 'in_review', updated_at = now() where id = p_project_id and status = 'ready_for_approval';
  end if;
  perform public.write_audit_event('question.image_changed', 'question', p_question_id,
    jsonb_build_object('project_id', p_project_id, 'attached', p_image_path is not null));
  return old_path;
end;
$$;

create or replace function public.approve_project(p_project_id uuid)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'storage'
AS $$
declare
  project_status_value public.project_status;
  question_count integer;
  invalid_count integer;
begin
  if not public.is_admin_or_owner() then raise exception 'Only admins can approve papers' using errcode = '42501'; end if;
  select status into project_status_value from public.projects where id = p_project_id for update;
  if not found then raise exception 'Project not found' using errcode = 'P0002'; end if;
  if project_status_value <> 'ready_for_approval' then raise exception 'Paper is not ready for approval' using errcode = '55000'; end if;
  perform 1 from public.questions where project_id = p_project_id for update;
  select count(*) into question_count from public.questions where project_id = p_project_id;
  if question_count = 0 then raise exception 'A paper must contain questions' using errcode = '55000'; end if;
  select count(*) into invalid_count
  from public.questions q
  where q.project_id = p_project_id
    and (
      q.status <> 'verified'
      or q.verified_by is null
      or q.verified_at is null
      or (q.image_path is not null and not public.is_valid_question_image_path(p_project_id, q.id, q.image_path))
    );
  if invalid_count > 0 then raise exception 'Every question and attached image must be verified and valid' using errcode = '55000'; end if;
  if exists (select 1 from public.questions where project_id = p_project_id and not public.choices_are_usable(choices)) then
    raise exception 'A question has a blank or repeated choice. Reopen and fix it first' using errcode = '55000';
  end if;
  if exists (select 1 from public.questions where project_id = p_project_id and image_path is null
             and nullif(source_hashes->>'figure', '') is not null and not source_figure_declined) then
    raise exception 'A question is missing its picture from the source. Attach it first' using errcode = '55000';
  end if;
  update public.projects set status = 'approved', updated_at = now() where id = p_project_id;
  perform public.write_audit_event('project.approved', 'project', p_project_id, jsonb_build_object('question_count', question_count));
end;
$$;

create or replace function public.paper_distribution_eligibility(p_project_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $$
declare
  imp public.source_paper_imports%rowtype;
  exc public.content_rights_exceptions%rowtype;
  pending integer;
  missing integer;
begin
  if not public.is_admin_or_owner() then
    raise exception 'Only admins can check distribution eligibility' using errcode = '42501';
  end if;
  select * into imp from public.source_paper_imports where project_id = p_project_id;
  if not found then
    return jsonb_build_object('source_imported', false, 'eligible', true, 'reason', 'Not imported from the content repository; not gated.');
  end if;
  select count(*) into pending from public.source_question_changes where import_id = imp.id and status = 'pending';
  if pending > 0 then
    return jsonb_build_object('source_imported', true, 'eligible', false, 'rights_basis', imp.rights_basis,
      'reason', format('%s source change(s) are waiting for review.', pending));
  end if;
  select count(*) into missing from public.questions where project_id = p_project_id and image_path is null
    and nullif(source_hashes->>'figure', '') is not null and not source_figure_declined;
  if missing > 0 then
    return jsonb_build_object('source_imported', true, 'eligible', false, 'rights_basis', imp.rights_basis,
      'reason', format('%s question(s) are missing their picture from the source.', missing));
  end if;
  if public.rights_basis_allows_distribution(imp.rights_basis) then
    return jsonb_build_object('source_imported', true, 'eligible', true, 'rights_basis', imp.rights_basis, 'reason', 'Rights basis allows distribution.');
  end if;
  select * into exc from public.content_rights_exceptions
  where source_repository = imp.source_repository and paper_key = imp.paper_key and revoked_at is null;
  if found then
    return jsonb_build_object('source_imported', true, 'eligible', true, 'rights_basis', imp.rights_basis,
      'exception_id', exc.id, 'reason', 'Documented rights exception recorded by the owner.');
  end if;
  return jsonb_build_object('source_imported', true, 'eligible', false, 'rights_basis', imp.rights_basis,
    'reason', format('Rights basis is %s and no documented exception is recorded. Publishing is blocked.', imp.rights_basis));
end;
$$;

create or replace function public.resolve_source_change(p_change_id uuid, p_accept boolean, p_note text DEFAULT NULL::text, p_image_path text DEFAULT NULL::text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'storage'
AS $$
declare
  ch public.source_question_changes%rowtype;
  imp public.source_paper_imports%rowtype;
  project_status_value public.project_status;
  qrow public.questions%rowtype;
  target uuid;
  newq jsonb;
  remaining integer;
  run_commit text;
  run_file_sha text;
begin
  if not public.is_admin_or_owner() then
    raise exception 'Only admins can resolve source changes' using errcode = '42501';
  end if;
  select * into ch from public.source_question_changes where id = p_change_id for update;
  if not found then raise exception 'Source change not found' using errcode = 'P0002'; end if;
  if ch.status <> 'pending' then raise exception 'This source change is already resolved' using errcode = '55000'; end if;
  select * into imp from public.source_paper_imports where id = ch.import_id for update;
  select status into project_status_value from public.projects where id = imp.project_id for update;
  if project_status_value in ('approved', 'exported', 'archived') then
    raise exception 'Reopen the paper before resolving source changes' using errcode = '55000';
  end if;

  target := ch.question_id;
  if target is not null then
    select * into qrow from public.questions where id = target for update;
    if not found or qrow.project_id <> imp.project_id then
      raise exception 'The question for this change no longer exists' using errcode = '55000';
    end if;
  elsif ch.kind <> 'added' then
    raise exception 'The question for this change no longer exists' using errcode = '55000';
  end if;

  perform set_config('app.revision_reason', format('source change %s %s (%s)', ch.kind,
    case when p_accept then 'accepted' else 'rejected' end, left(coalesce(p_note, ''), 200)), true);

  if not p_accept then
    -- Remember the source value so the next import compares against it.
    if ch.kind = 'prompt_changed' then
      update public.questions set source_hashes = source_hashes || jsonb_build_object('prompt', ch.after->>'hash') where id = target;
    elsif ch.kind = 'choices_changed' then
      update public.questions set source_hashes = source_hashes || jsonb_build_object('choices', ch.after->>'hash') where id = target;
    elsif ch.kind = 'answer_suggestion_changed' then
      update public.questions set source_hashes = source_hashes || jsonb_build_object('answer', ch.after->'correct_choice_index') where id = target;
    elsif ch.kind = 'explanation_changed' then
      update public.questions set source_hashes = source_hashes || jsonb_build_object('explanation', ch.after->>'hash') where id = target;
    elsif ch.kind = 'figure_changed' then
      update public.questions set source_hashes = source_hashes || jsonb_build_object('figure', ch.after->'figure_sha256'),
        source_figure_declined = nullif(ch.after->>'figure_sha256', '') is not null where id = target;
    elsif ch.kind = 'source_page_changed' then
      update public.questions set source_hashes = source_hashes || jsonb_build_object('page', ch.after->'source_page') where id = target;
    elsif ch.kind = 'reordered' then
      update public.questions set source_hashes = source_hashes || jsonb_build_object('position', ch.after->'position') where id = target;
    end if;
  else
    if ch.kind = 'figure_changed' and nullif(ch.after->>'figure_sha256', '') is not null and p_image_path is null then
      raise exception 'Upload the new figure before accepting this change' using errcode = '22023';
    end if;

    if ch.kind = 'added' then
      newq := ch.after->'question';
      insert into public.questions (project_id, order_index, question_text, choices, correct_answer, explanation,
        explanation_draft, status, source_pdf_page, ai_predicted_choice_index, source_key, source_hashes)
      values (imp.project_id, (select coalesce(max(order_index), -1) + 1 from public.questions where project_id = imp.project_id),
        btrim(newq->>'prompt'), newq->'choices', '', '', nullif(btrim(coalesce(newq->>'explanation', '')), ''), 'unverified',
        nullif(newq->>'source_page', '')::integer, nullif(newq->>'correct_choice_index', '')::integer,
        ch.source_key, ch.after->'hashes')
      returning id into target;
      -- A figure for the new question is attached afterwards with
      -- set_question_image_path: its storage path needs this question's id.
    elsif ch.kind = 'removed' then
      update public.questions set status = 'flagged', verified_by = null, verified_at = null,
        flag_note = left('Removed from the source repository. ' || coalesce(p_note, ''), 2000), updated_at = now()
      where id = target;
    elsif ch.kind = 'reordered' then
      -- Positions are never changed here: a published paper's question ids
      -- follow its order (docs/content-versioning.md). Recorded only.
      update public.questions set source_hashes = source_hashes || jsonb_build_object('position', ch.after->'position') where id = target;
    elsif ch.kind = 'source_page_changed' then
      update public.questions set source_pdf_page = nullif(ch.after->>'source_page', '')::integer,
        source_hashes = source_hashes || jsonb_build_object('page', ch.after->'source_page'), updated_at = now()
      where id = target;
    else
      if ch.kind = 'prompt_changed' then
        update public.questions set question_text = btrim(ch.after->>'prompt'),
          source_hashes = source_hashes || jsonb_build_object('prompt', ch.after->>'hash') where id = target;
      elsif ch.kind = 'choices_changed' then
        update public.questions set choices = ch.after->'choices',
          correct_answer = case when (ch.after->'choices') @> jsonb_build_array(correct_answer) then correct_answer else '' end,
          source_hashes = source_hashes || jsonb_build_object('choices', ch.after->>'hash') where id = target;
      elsif ch.kind = 'answer_suggestion_changed' then
        update public.questions set ai_predicted_choice_index = nullif(ch.after->>'correct_choice_index', '')::integer,
          source_hashes = source_hashes || jsonb_build_object('answer', ch.after->'correct_choice_index') where id = target;
      elsif ch.kind = 'explanation_changed' then
        update public.questions set explanation_draft = nullif(btrim(coalesce(ch.after->>'explanation', '')), ''), explanation = '',
          explanation_verified_by = null, explanation_verified_at = null,
          source_hashes = source_hashes || jsonb_build_object('explanation', ch.after->>'hash') where id = target;
      elsif ch.kind = 'figure_changed' then
        if p_image_path is not null and not public.is_valid_question_image_path(imp.project_id, target, p_image_path) then
          raise exception 'Image path does not belong to this question or object is missing' using errcode = '22023';
        end if;
        update public.questions set image_path = p_image_path, source_figure_declined = false,
          source_hashes = source_hashes || jsonb_build_object('figure', ch.after->'figure_sha256') where id = target;
      end if;
      -- Content changed: the question needs review again.
      update public.questions set status = 'unverified', verified_by = null, verified_at = null, updated_at = now()
      where id = target;
    end if;

    if ch.kind not in ('reordered', 'source_page_changed') and project_status_value = 'ready_for_approval' then
      update public.projects set status = 'in_review', updated_at = now() where id = imp.project_id;
    end if;
  end if;

  update public.source_question_changes set status = case when p_accept then 'accepted' else 'rejected' end,
    question_id = target, resolved_by = (select auth.uid()), resolved_at = now(), note = left(p_note, 2000)
  where id = ch.id;

  select count(*) into remaining from public.source_question_changes where run_id = ch.run_id and status = 'pending';
  if remaining = 0 then
    select commit_sha, question_file_sha256 into run_commit, run_file_sha from public.source_import_runs where id = ch.run_id;
    update public.source_paper_imports set baseline_commit_sha = run_commit, baseline_question_file_sha256 = run_file_sha, updated_at = now()
    where id = imp.id;
  end if;

  perform public.write_audit_event(case when p_accept then 'source.change_accepted' else 'source.change_rejected' end,
    'question', target, jsonb_build_object('project_id', imp.project_id, 'kind', ch.kind, 'source_key', ch.source_key, 'change_id', ch.id));
  return target;
end;
$$;

create or replace function public.import_manual_questions(p_project_id uuid, p_raw_payload jsonb, p_source_filename text DEFAULT NULL::text)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $$
declare
  question jsonb;
  next_order integer;
  imported_count integer := 0;
  project_status_value public.project_status;
  import_id uuid;
  payload_text text;
  payload_hash text;
  q_prompt text;
  q_choices jsonb;
  q_explanation text;
  q_source_page integer;
  q_correct_index integer;

begin
  if not public.is_admin_or_owner() then
    raise exception 'Only admins can import questions' using errcode = '42501';
  end if;

  select status into project_status_value
  from public.projects where id = p_project_id for update;
  if not found then raise exception 'Project not found' using errcode = '23503'; end if;
  if project_status_value not in ('draft', 'in_review', 'blocked') then
    raise exception 'Questions cannot be imported in the current paper state' using errcode = '55000';
  end if;

  if p_raw_payload is null then
    raise exception 'JSON payload is empty' using errcode = '22023';
  end if;

  payload_text := p_raw_payload::text;
  payload_hash := encode(digest(payload_text, 'sha256'), 'hex');

  if exists (select 1 from public.manual_imports where project_id = p_project_id and payload_sha256 = payload_hash) then
    raise exception 'This file was already imported into this paper' using errcode = '23505';
  end if;

  insert into public.manual_imports(project_id, uploaded_by, source_filename, raw_payload, payload_sha256)
  values (p_project_id, (select auth.uid()), p_source_filename, p_raw_payload, payload_hash)
  returning id into import_id;

  select coalesce(max(order_index), -1) + 1 into next_order
  from public.questions where project_id = p_project_id;

  for question in
    select jsonb_array_elements(
      case
        when jsonb_typeof(p_raw_payload) = 'array' then p_raw_payload
        when p_raw_payload ? 'questions' then p_raw_payload->'questions'
        when p_raw_payload ? 'chapters' then coalesce(
          (
            select jsonb_agg(elem)
            from jsonb_array_elements(
              coalesce(p_raw_payload->'chapters', '[]'::jsonb)
            ) chapter,
            jsonb_array_elements(coalesce(chapter->'topics', '[]'::jsonb)) topic,
            jsonb_array_elements(coalesce(topic->'questions', '[]'::jsonb)) elem
          ),
          '[]'::jsonb
        )
        else '[]'::jsonb
      end
    )
  loop
    q_prompt := nullif(btrim(question->>'prompt'), '');
    if q_prompt is null then
      raise exception 'Each question needs a prompt (question text)' using errcode = '22023';
    end if;

    q_choices := question->'choices';
    if q_choices is null or jsonb_typeof(q_choices) <> 'array' then
      raise exception 'Question needs a choices array' using errcode = '22023';
    end if;

    -- Blank choices are dropped, so the suggested answer moves with its choice.
    q_correct_index := nullif(question->>'correct_choice_index', '')::integer;
    select coalesce(jsonb_agg(btrim(c #>> '{}') order by n), '[]'::jsonb),
           (max(k) filter (where n = q_correct_index + 1) - 1)::integer
    into q_choices, q_correct_index
    from (select c, n, row_number() over (order by n) k
            from jsonb_array_elements(q_choices) with ordinality t(c, n)
           where nullif(btrim(c #>> '{}'), '') is not null) kept;

    while jsonb_array_length(q_choices) < 4 loop
      q_choices := q_choices || '""'::jsonb;
    end loop;

    if jsonb_array_length(q_choices) > 4 then
      q_choices := (select jsonb_agg(val) from jsonb_array_elements(q_choices) with ordinality as t(val, idx) where idx <= 4);
    end if;

    q_explanation := coalesce(question->>'explanation', '');
    q_source_page := nullif(question->>'source_page', '')::integer;
    if q_correct_index > 3 then q_correct_index := null; end if;

    insert into public.questions (
      project_id, order_index, question_text, choices,
      correct_answer, explanation_draft, status, manual_import_id,
      source_pdf_page, ai_predicted_choice_index
    ) values (
      p_project_id, next_order, q_prompt, q_choices,
      '', q_explanation, 'unverified', import_id,
      q_source_page, q_correct_index
    );

    next_order := next_order + 1;
    imported_count := imported_count + 1;
  end loop;

  if imported_count = 0 then
    raise exception 'No questions found in JSON' using errcode = '22023';
  end if;

  if project_status_value = 'draft' then
    update public.projects set status = 'in_review', updated_at = now()
    where id = p_project_id;
  end if;

  perform public.write_audit_event(
    'project.questions_imported', 'project', p_project_id,
    jsonb_build_object('import_id', import_id, 'question_count', imported_count, 'source', p_source_filename)
  );

  return imported_count;
end;
$$;


-- ── 5. Payments ──────────────────────────────────────────────────────────

-- A student whose report was rejected can report the same transfer again with
-- its true date (31 days, as the app offers). Dashes do not make a
-- claimed number look new. (A refunded transfer is held by settled_transfers.)
create or replace function public.submit_payment(p_user_id uuid, p_order_id uuid, p_method text, p_transaction_reference text, p_declared_amount_minor bigint, p_paid_at timestamp with time zone, p_payer_name text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $$
declare
  v_order purchase_orders%rowtype;
  v_raw text := regexp_replace(coalesce(p_transaction_reference, ''), '\s', '', 'g');
  v_ref text := upper(v_raw);
  v_payer text := nullif(btrim(coalesce(p_payer_name, '')), '');
begin
  select * into v_order from purchase_orders where id = p_order_id for update;
  if not found or p_user_id is null or v_order.user_id <> p_user_id then
    return 'not_found';
  end if;
  if v_order.status <> 'awaiting_payment' then
    return 'invalid_state';
  end if;
  if not exists (select 1 from payment_methods where id = p_method and enabled) then
    return 'invalid_method';
  end if;
  if v_ref !~ '^[A-Z0-9-]{4,40}$' then
    return 'invalid_reference';
  end if;
  if p_declared_amount_minor is null or p_declared_amount_minor <= 0 or p_declared_amount_minor > 100000000 then
    return 'invalid_amount';
  end if;
  if p_paid_at is null or p_paid_at > now() + interval '10 minutes' or p_paid_at < now() - interval '31 days' then
    return 'invalid_date';
  end if;
  if v_payer is not null and char_length(v_payer) not between 2 and 80 then
    return 'invalid_payer';
  end if;
  if exists (select 1 from purchase_orders o where o.payment_method = p_method and replace(o.transaction_reference, '-', '') = replace(v_ref, '-', '')
               and o.status in ('submitted', 'under_review', 'approved')) then
    return 'reference_in_use';
  end if;
  update purchase_orders set status = 'submitted', payment_method = p_method, transaction_reference = v_ref,
         receipt_id = case when p_method = 'cbe' and v_raw ~ '^[A-Za-z0-9-]{15,40}$' then v_raw end,
         declared_amount_minor = p_declared_amount_minor, paid_at = p_paid_at, payer_name = v_payer,
         submitted_at = now(), updated_at = now()
    where id = v_order.id;
  return 'submitted';
end;
$$;

drop index public.purchase_orders_txn_once;
create unique index purchase_orders_txn_once on public.purchase_orders (payment_method, replace(transaction_reference, '-', ''))
  where transaction_reference is not null and status in ('submitted', 'under_review', 'approved');

-- Students read their own order, not the administrator's notes on it.
revoke select on public.purchase_orders from authenticated;
grant select (id, reference, user_id, product_id, amount_minor, currency, status, payment_method, transaction_reference,
  declared_amount_minor, paid_at, payer_name, submitted_at, decided_at, rejection_reason, revoked_at, created_at, updated_at)
  on public.purchase_orders to authenticated;

-- The limiter tidies up after itself.
create index if not exists rate_limit_events_at_idx on public.rate_limit_events (at);

create or replace function public.rate_limit_take(p_bucket text, p_key_hash text, p_limit integer, p_window_seconds integer)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $$
begin
  perform pg_advisory_xact_lock(hashtext(p_bucket || ':' || p_key_hash));
  if (select count(*) from rate_limit_events
       where bucket = p_bucket and key_hash = p_key_hash
         and at > now() - make_interval(secs => p_window_seconds)) >= p_limit then
    return false;
  end if;
  if random() < 0.02 then
    delete from rate_limit_events where at < now() - interval '2 days';
  end if;
  insert into rate_limit_events (bucket, key_hash) values (p_bucket, p_key_hash);
  return true;
end;
$$;


-- ── 6. Extraction retired ────────────────────────────────────────────────
-- The tables and files stay as a record. Nothing outside the database can
-- start, feed or finish an extraction any more.
do $$
declare f record;
begin
  for f in select p.oid::regprocedure as sig from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in (
    'create_source_document', 'create_extraction_job', 'cancel_extraction_job', 'can_upload_source_document',
    'claim_extraction_job', 'claim_next_extraction_job', 'renew_extraction_job_lease', 'record_extraction_page_started',
    'record_extraction_page_result', 'record_extraction_page_failure', 'complete_extraction_job', 'promote_extraction_questions')
  loop
    execute format('revoke execute on function %s from public, anon, authenticated, service_role', f.sig);
  end loop;
end $$;
drop policy if exists "authorized users can upload source PDFs" on storage.objects;
drop policy "project members can read extraction questions" on public.extraction_questions;
create policy "admins can read extraction questions" on public.extraction_questions
  for select to authenticated using ((select public.is_admin_or_owner()));

update storage.buckets set file_size_limit = 4194304,
  allowed_mime_types = array['image/png', 'image/jpeg', 'image/webp', 'image/gif'] where id = 'question-images';
