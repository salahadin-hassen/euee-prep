-- Importing papers from the private content repository (docs/content-pipeline.md).
--
-- A paper is imported from one pinned commit of that repository as a draft
-- project. Every imported question keeps its source identity
-- (`<year>/<folder>#<booklet number>`) and per-field hashes of the source
-- values, so a later import of a newer commit can tell what changed in the
-- source without touching what reviewers have done. Changes wait in
-- source_question_changes until an administrator accepts or rejects each one.
--
-- Imported questions start unverified, with the source answer as the AI-style
-- suggestion (ai_predicted_choice_index) and the source explanation as the
-- draft, exactly like the existing "Import questions" upload.
--
-- Also:
--   * question_revisions: append-only before/after history of every change to
--     a question's content, from any path (studio, RPC, SQL editor).
--   * content_rights_exceptions: an owner-recorded, documented legal exception
--     that lets a paper whose rights are unverified be published. Nothing
--     creates one automatically.
--   * paper_distribution_eligibility(): the rights and review gate the publish
--     action checks for source-imported papers.
--
-- Additive only: new tables and functions, two nullable columns on questions,
-- one trigger on questions. Existing rows, policies and functions are not
-- changed, so manually uploaded papers behave exactly as before.

-- ── Import records ──────────────────────────────────────────────────────

create table public.source_paper_imports (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null unique references public.projects(id) on delete cascade,
  source_repository text not null check (source_repository ~ '^[A-Za-z0-9_.-]{1,100}/[A-Za-z0-9_.-]{1,100}$'),
  paper_key text not null check (paper_key ~ '^[0-9]{4}/[a-z0-9]+(-[a-z0-9]+)*$'),
  pack_id text not null check (pack_id ~ '^[a-z0-9][a-z0-9_-]*$'),
  question_file_path text not null check (question_file_path ~ '^papers/[0-9]{4}/[a-z0-9-]+/[a-z0-9-]+\.json$'),
  -- The commit whose content the project now reflects: the import commit,
  -- advanced only when every change from a later commit has been resolved.
  baseline_commit_sha text not null check (baseline_commit_sha ~ '^[0-9a-f]{40}$'),
  baseline_question_file_sha256 text not null check (baseline_question_file_sha256 ~ '^[0-9a-f]{64}$'),
  -- Copied from the source repository's provenance record; never set here.
  rights_basis text not null check (rights_basis ~ '^[a-z_]{3,40}$'),
  -- Small, non-sensitive provenance summary (booklet code, origin verified or
  -- not, known limits). No scan contents, no personal data.
  provenance jsonb not null default '{}'::jsonb check (jsonb_typeof(provenance) = 'object' and length(provenance::text) <= 8000),
  imported_by uuid not null references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (source_repository, paper_key)
);

create table public.source_import_runs (
  id uuid primary key default gen_random_uuid(),
  import_id uuid not null references public.source_paper_imports(id) on delete cascade,
  commit_sha text not null check (commit_sha ~ '^[0-9a-f]{40}$'),
  manifest_sha256 text not null check (manifest_sha256 ~ '^[0-9a-f]{64}$'),
  question_file_sha256 text not null check (question_file_sha256 ~ '^[0-9a-f]{64}$'),
  -- SHA-256 over the paper's questions as imported: the content version.
  content_sha256 text not null check (content_sha256 ~ '^[0-9a-f]{64}$'),
  rights_basis text not null check (rights_basis ~ '^[a-z_]{3,40}$'),
  result text not null check (result in ('created', 'identical', 'changes_pending')),
  change_count integer not null default 0 check (change_count >= 0),
  imported_by uuid not null references auth.users(id),
  imported_at timestamptz not null default now(),
  unique (import_id, commit_sha)
);

create index source_import_runs_import_idx on public.source_import_runs (import_id, imported_at desc);

alter table public.questions
  add column if not exists source_key text
    check (source_key is null or source_key ~ '^[0-9]{4}/[a-z0-9]+(-[a-z0-9]+)*#[0-9]{1,4}$'),
  -- Hashes of the source values this question was last reconciled with:
  -- {prompt, choices, explanation, figure: sha256 hex or null; answer, page,
  -- position: integers}. Compared with the next import's source, never with
  -- the reviewed text, so reviewer edits are not mistaken for source changes.
  add column if not exists source_hashes jsonb
    check (source_hashes is null or jsonb_typeof(source_hashes) = 'object');

create unique index if not exists questions_project_source_key_unique
  on public.questions (project_id, source_key) where source_key is not null;

create table public.source_question_changes (
  id uuid primary key default gen_random_uuid(),
  run_id uuid not null references public.source_import_runs(id) on delete cascade,
  import_id uuid not null references public.source_paper_imports(id) on delete cascade,
  question_id uuid references public.questions(id) on delete set null,
  source_key text not null check (source_key ~ '^[0-9]{4}/[a-z0-9]+(-[a-z0-9]+)*#[0-9]{1,4}$'),
  kind text not null check (kind in (
    'added', 'removed', 'prompt_changed', 'choices_changed', 'answer_suggestion_changed',
    'explanation_changed', 'figure_changed', 'source_page_changed', 'reordered')),
  before jsonb,
  after jsonb,
  status text not null default 'pending' check (status in ('pending', 'accepted', 'rejected')),
  resolved_by uuid references auth.users(id),
  resolved_at timestamptz,
  note text check (note is null or length(note) <= 2000),
  created_at timestamptz not null default now(),
  check ((status = 'pending') = (resolved_by is null and resolved_at is null))
);

create index source_question_changes_import_idx on public.source_question_changes (import_id, status);
create index source_question_changes_run_idx on public.source_question_changes (run_id);

-- ── Revision history ────────────────────────────────────────────────────

create table public.question_revisions (
  id bigint generated always as identity primary key,
  question_id uuid not null,      -- no foreign key: history outlives deleted questions
  project_id uuid not null,
  revision integer not null check (revision >= 1),
  at timestamptz not null default now(),
  actor_id uuid,
  db_role text not null,
  reason text,
  fields text[] not null,
  before jsonb not null,
  after jsonb not null,
  unique (question_id, revision)
);

create index question_revisions_project_idx on public.question_revisions (project_id, at desc);

create or replace function public.question_revisions_immutable()
returns trigger
language plpgsql
as $$
begin
  raise exception 'question_revisions is append-only' using errcode = '42501';
end;
$$;

create trigger question_revisions_immutable
  before update or delete on public.question_revisions
  for each row execute function public.question_revisions_immutable();
create trigger question_revisions_no_truncate
  before truncate on public.question_revisions
  for each statement execute function public.question_revisions_immutable();

create or replace function public.record_question_revision()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  changed text[] := '{}';
  b jsonb := '{}'::jsonb;
  a jsonb := '{}'::jsonb;
  next_revision integer;
begin
  if new.question_text is distinct from old.question_text then
    changed := array_append(changed, 'question_text'::text); b := b || jsonb_build_object('question_text', old.question_text); a := a || jsonb_build_object('question_text', new.question_text);
  end if;
  if new.choices is distinct from old.choices then
    changed := array_append(changed, 'choices'::text); b := b || jsonb_build_object('choices', old.choices); a := a || jsonb_build_object('choices', new.choices);
  end if;
  if new.correct_answer is distinct from old.correct_answer then
    changed := array_append(changed, 'correct_answer'::text); b := b || jsonb_build_object('correct_answer', old.correct_answer); a := a || jsonb_build_object('correct_answer', new.correct_answer);
  end if;
  if new.explanation is distinct from old.explanation then
    changed := array_append(changed, 'explanation'::text); b := b || jsonb_build_object('explanation', old.explanation); a := a || jsonb_build_object('explanation', new.explanation);
  end if;
  if new.explanation_draft is distinct from old.explanation_draft then
    changed := array_append(changed, 'explanation_draft'::text); b := b || jsonb_build_object('explanation_draft', old.explanation_draft); a := a || jsonb_build_object('explanation_draft', new.explanation_draft);
  end if;
  if new.image_path is distinct from old.image_path then
    changed := array_append(changed, 'image_path'::text); b := b || jsonb_build_object('image_path', old.image_path); a := a || jsonb_build_object('image_path', new.image_path);
  end if;
  if new.source_pdf_page is distinct from old.source_pdf_page then
    changed := array_append(changed, 'source_pdf_page'::text); b := b || jsonb_build_object('source_pdf_page', old.source_pdf_page); a := a || jsonb_build_object('source_pdf_page', new.source_pdf_page);
  end if;
  if new.ai_predicted_choice_index is distinct from old.ai_predicted_choice_index then
    changed := array_append(changed, 'ai_predicted_choice_index'::text); b := b || jsonb_build_object('ai_predicted_choice_index', old.ai_predicted_choice_index); a := a || jsonb_build_object('ai_predicted_choice_index', new.ai_predicted_choice_index);
  end if;
  if cardinality(changed) = 0 then
    return new;
  end if;
  select coalesce(max(revision), 0) + 1 into next_revision from public.question_revisions where question_id = new.id;
  insert into public.question_revisions (question_id, project_id, revision, actor_id, db_role, reason, fields, before, after)
  values (new.id, new.project_id, next_revision, (select auth.uid()),
          coalesce(nullif((select auth.role()), ''), current_user),
          nullif(current_setting('app.revision_reason', true), ''), changed, b, a);
  return new;
end;
$$;

revoke execute on function public.record_question_revision() from public, anon, authenticated;

create trigger questions_record_revision
  after update on public.questions
  for each row execute function public.record_question_revision();

-- ── Rights exceptions ───────────────────────────────────────────────────

create table public.content_rights_exceptions (
  id uuid primary key default gen_random_uuid(),
  source_repository text not null check (source_repository ~ '^[A-Za-z0-9_.-]{1,100}/[A-Za-z0-9_.-]{1,100}$'),
  paper_key text not null check (paper_key ~ '^[0-9]{4}/[a-z0-9]+(-[a-z0-9]+)*$'),
  -- Where the legal basis is kept (a letter, licence or legal opinion,
  -- stored privately). Required: an exception without evidence is refused.
  document_reference text not null check (length(btrim(document_reference)) between 10 and 500),
  note text check (note is null or length(note) <= 2000),
  granted_by uuid not null references auth.users(id),
  granted_at timestamptz not null default now(),
  revoked_by uuid references auth.users(id),
  revoked_at timestamptz,
  revoke_reason text,
  check ((revoked_at is null) = (revoked_by is null))
);

create unique index content_rights_exceptions_active_unique
  on public.content_rights_exceptions (source_repository, paper_key) where revoked_at is null;

-- ── Access: read through RLS, write only through the functions below ────

alter table public.source_paper_imports enable row level security;
alter table public.source_import_runs enable row level security;
alter table public.source_question_changes enable row level security;
alter table public.question_revisions enable row level security;
alter table public.content_rights_exceptions enable row level security;

revoke all on public.source_paper_imports, public.source_import_runs, public.source_question_changes,
  public.question_revisions, public.content_rights_exceptions from public, anon, authenticated, service_role;
grant select on public.source_paper_imports, public.source_import_runs, public.source_question_changes,
  public.question_revisions, public.content_rights_exceptions to authenticated, service_role;

-- Reviewers see where the paper they review came from; everything else is
-- for administrators.
create or replace function public.can_read_paper_source(p_project_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select public.is_project_member(p_project_id)
    or exists (
      select 1 from public.review_assignments ra
      where ra.project_id = p_project_id
        and ra.reviewer_id = (select auth.uid())
        and ra.status in ('assigned', 'in_progress', 'completed')
    );
$$;
revoke execute on function public.can_read_paper_source(uuid) from public, anon;
grant execute on function public.can_read_paper_source(uuid) to authenticated;

create policy "members can read the source of their paper"
  on public.source_paper_imports for select to authenticated
  using (public.can_read_paper_source(project_id));
create policy "admins can read import runs"
  on public.source_import_runs for select to authenticated using (public.is_admin_or_owner());
create policy "admins can read source changes"
  on public.source_question_changes for select to authenticated using (public.is_admin_or_owner());
create policy "admins can read question revisions"
  on public.question_revisions for select to authenticated using (public.is_admin_or_owner());
create policy "admins can read rights exceptions"
  on public.content_rights_exceptions for select to authenticated using (public.is_admin_or_owner());

-- ── Helpers ─────────────────────────────────────────────────────────────

create or replace function public.source_sha256(p_text text)
returns text
language sql
immutable
set search_path = public
as $$
  select case when p_text is null then null else encode(sha256(convert_to(p_text, 'UTF8')), 'hex') end;
$$;

-- Per-field hashes of one source question (see questions.source_hashes).
create or replace function public.source_question_hashes(p_question jsonb, p_position integer)
returns jsonb
language sql
immutable
set search_path = public
as $$
  select jsonb_build_object(
    'prompt', public.source_sha256(p_question->>'prompt'),
    'choices', public.source_sha256((p_question->'choices')::text),
    'answer', p_question->'correct_choice_index',
    'explanation', public.source_sha256(coalesce(p_question->>'explanation', '')),
    'figure', nullif(p_question->>'figure_sha256', ''),
    'page', p_question->'source_page',
    'position', p_position
  );
$$;

-- The pack id the studio exporter gives a round-1 paper (export-pack.ts).
create or replace function public.source_pack_id(p_subject text, p_year integer, p_stream text)
returns text
language sql
immutable
set search_path = public
as $$
  select trim(both '-' from regexp_replace(lower(p_subject), '[^a-z0-9]+', '-', 'g')) || '-' || p_year || '-' || p_stream;
$$;

revoke execute on function public.source_sha256(text), public.source_question_hashes(jsonb, integer),
  public.source_pack_id(text, integer, text) from public, anon;

-- ── Import ──────────────────────────────────────────────────────────────
--
-- p_payload (built by content-studio/lib/content-pipeline/import-payload.ts):
-- {
--   source_repository, commit_sha, manifest_sha256,
--   paper: { paper_key, pack_id, title, year, subject, stream,
--            question_file_path, question_file_sha256, content_sha256,
--            rights_basis, provenance },
--   questions: [ { source_key, number, prompt, choices[4], correct_choice_index,
--                  explanation, source_page, figure_sha256 } ]   -- in file order
-- }
--
-- Results: created | already_imported | identical | changes_pending, or with
-- p_dry_run: would_create | already_imported | identical | changes |
-- blocked_pending. A dry run writes nothing.
create or replace function public.import_source_paper(p_payload jsonb, p_dry_run boolean default false)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
<<fn>>
declare
  repo text := p_payload->>'source_repository';
  commit_sha text := p_payload->>'commit_sha';
  manifest_sha text := p_payload->>'manifest_sha256';
  paper jsonb := p_payload->'paper';
  qs jsonb := p_payload->'questions';
  paper_key text := paper->>'paper_key';
  imp public.source_paper_imports%rowtype;
  existing_run uuid;
  new_project uuid;
  new_run uuid;
  n integer;
  bad text;
  change_rows jsonb;
  change_total integer;
  created jsonb;
begin
  if not public.is_admin_or_owner() then
    raise exception 'Only admins can import papers' using errcode = '42501';
  end if;

  -- Shape. The server validated the paper already; this is the backstop.
  if repo is null or repo !~ '^[A-Za-z0-9_.-]{1,100}/[A-Za-z0-9_.-]{1,100}$' then raise exception 'Invalid source repository' using errcode = '22023'; end if;
  if commit_sha is null or commit_sha !~ '^[0-9a-f]{40}$' then raise exception 'Invalid commit SHA' using errcode = '22023'; end if;
  if manifest_sha is null or manifest_sha !~ '^[0-9a-f]{64}$' then raise exception 'Invalid manifest hash' using errcode = '22023'; end if;
  if paper_key is null or paper_key !~ '^[0-9]{4}/[a-z0-9]+(-[a-z0-9]+)*$' then raise exception 'Invalid paper key' using errcode = '22023'; end if;
  if coalesce(paper->>'question_file_sha256', '') !~ '^[0-9a-f]{64}$' or coalesce(paper->>'content_sha256', '') !~ '^[0-9a-f]{64}$' then
    raise exception 'Invalid paper hashes' using errcode = '22023';
  end if;
  if (paper->>'stream') not in ('natural_science', 'social_science') then raise exception 'Invalid stream' using errcode = '22023'; end if;
  if (paper->>'year') is null or (paper->>'year')::integer <> split_part(paper_key, '/', 1)::integer then
    raise exception 'Paper year does not match its key' using errcode = '22023';
  end if;
  if paper->>'pack_id' is distinct from public.source_pack_id(paper->>'subject', (paper->>'year')::integer, paper->>'stream') then
    raise exception 'Pack id does not match subject, year and stream' using errcode = '22023';
  end if;
  if coalesce(paper->>'rights_basis', '') !~ '^[a-z_]{3,40}$' then raise exception 'Missing rights basis' using errcode = '22023'; end if;
  if jsonb_typeof(qs) <> 'array' or jsonb_array_length(qs) = 0 then raise exception 'A paper must contain questions' using errcode = '22023'; end if;

  select format('question %s: %s', ord, problem) into bad from (
    select ord, case
      when jsonb_typeof(q) <> 'object' then 'not an object'
      when coalesce(q->>'source_key', '') is distinct from paper_key || '#' || (q->>'number') then 'source_key must be <paper>#<number>'
      when nullif(btrim(coalesce(q->>'prompt', '')), '') is null then 'empty prompt'
      when jsonb_typeof(q->'choices') <> 'array' or jsonb_array_length(q->'choices') <> 4 then 'needs four choices'
      when exists (select 1 from jsonb_array_elements(q->'choices') c where jsonb_typeof(c) <> 'string' or nullif(btrim(c #>> '{}'), '') is null) then 'empty choice'
      when (select count(distinct c) from jsonb_array_elements_text(q->'choices') c) <> 4 then 'choices are not distinct'
      when q->'correct_choice_index' is not null and jsonb_typeof(q->'correct_choice_index') <> 'null'
           and ((q->>'correct_choice_index') !~ '^[0-3]$') then 'answer index out of range'
      when q->'figure_sha256' is not null and jsonb_typeof(q->'figure_sha256') <> 'null' and (q->>'figure_sha256') !~ '^[0-9a-f]{64}$' then 'bad figure hash'
    end as problem
    from jsonb_array_elements(qs) with ordinality as t(q, ord)
  ) x where problem is not null limit 1;
  if bad is not null then raise exception 'Invalid %', bad using errcode = '22023'; end if;
  if (select count(distinct q->>'source_key') from jsonb_array_elements(qs) q) <> jsonb_array_length(qs) then
    raise exception 'Duplicate source question keys' using errcode = '22023';
  end if;

  select * into imp from public.source_paper_imports where source_repository = repo and source_paper_imports.paper_key = fn.paper_key for update;

  -- First import: a new draft project, every question unverified.
  if not found then
    if p_dry_run then
      return jsonb_build_object('result', 'would_create', 'question_count', jsonb_array_length(qs));
    end if;
    new_project := public.create_project(paper->>'title', (paper->>'year')::integer, paper->>'subject', paper->>'stream');
    insert into public.source_paper_imports (project_id, source_repository, paper_key, pack_id, question_file_path,
      baseline_commit_sha, baseline_question_file_sha256, rights_basis, provenance, imported_by)
    values (new_project, repo, paper_key, paper->>'pack_id', paper->>'question_file_path', commit_sha,
      paper->>'question_file_sha256', paper->>'rights_basis', coalesce(paper->'provenance', '{}'::jsonb), (select auth.uid()))
    returning * into imp;
    insert into public.source_import_runs (import_id, commit_sha, manifest_sha256, question_file_sha256, content_sha256, rights_basis, result, imported_by)
    values (imp.id, commit_sha, manifest_sha, paper->>'question_file_sha256', paper->>'content_sha256', paper->>'rights_basis', 'created', (select auth.uid()))
    returning id into new_run;

    perform set_config('app.revision_reason', 'source import', true);
    insert into public.questions (project_id, order_index, question_text, choices, correct_answer, explanation,
      explanation_draft, status, source_pdf_page, ai_predicted_choice_index, source_key, source_hashes)
    select new_project, (ord - 1)::integer, btrim(q->>'prompt'), q->'choices', '', '',
      nullif(btrim(coalesce(q->>'explanation', '')), ''), 'unverified',
      nullif(q->>'source_page', '')::integer, nullif(q->>'correct_choice_index', '')::integer,
      q->>'source_key', public.source_question_hashes(q, (ord - 1)::integer)
    from jsonb_array_elements(qs) with ordinality as t(q, ord);
    get diagnostics n = row_count;

    update public.projects set status = 'in_review', updated_at = now() where id = new_project and status = 'draft';
    perform public.write_audit_event('source.imported', 'project', new_project, jsonb_build_object(
      'source_repository', repo, 'paper_key', paper_key, 'commit_sha', commit_sha, 'question_count', n));

    select jsonb_agg(jsonb_build_object('source_key', q.source_key, 'question_id', q.id, 'figure_sha256', q.source_hashes->>'figure') order by q.order_index)
      into created from public.questions q where q.project_id = new_project;
    return jsonb_build_object('result', 'created', 'project_id', new_project, 'run_id', new_run, 'question_count', n, 'questions', created);
  end if;

  select id into existing_run from public.source_import_runs where import_id = imp.id and source_import_runs.commit_sha = fn.commit_sha;
  if found then
    return jsonb_build_object('result', 'already_imported', 'project_id', imp.project_id, 'run_id', existing_run);
  end if;

  if exists (select 1 from public.source_question_changes where import_id = imp.id and status = 'pending') then
    if p_dry_run then
      return jsonb_build_object('result', 'blocked_pending', 'project_id', imp.project_id);
    end if;
    raise exception 'Resolve the pending source changes for this paper before importing another commit' using errcode = '55000';
  end if;

  -- Compare the new source with the source values each question was last
  -- reconciled with. Reviewer edits are not part of this comparison.
  with incoming as (
    select q->>'source_key' as source_key, q, public.source_question_hashes(q, (ord - 1)::integer) as h, (ord - 1)::integer as pos
    from jsonb_array_elements(qs) with ordinality as t(q, ord)
  ), current_q as (
    select id, source_key, source_hashes as h, question_text, choices, correct_answer, explanation, explanation_draft,
      image_path, source_pdf_page, ai_predicted_choice_index, order_index
    from public.questions where project_id = imp.project_id and source_key is not null
  ), matched as (
    select i.source_key, c.id, i.q, i.h as nh, c.h as oh, c.question_text, c.choices, c.explanation, c.explanation_draft,
      c.image_path, c.source_pdf_page, c.ai_predicted_choice_index,
      rank() over (order by i.pos) as new_rank, rank() over (order by (c.h->>'position')::integer) as old_rank
    from incoming i join current_q c using (source_key)
  ), diffs as (
    select source_key, null::uuid as id, 'added' as kind, null::jsonb as before,
      jsonb_build_object('question', q, 'hashes', h) as after
    from incoming i
    where not exists (select 1 from current_q c where c.source_key = i.source_key)
      and not exists (select 1 from public.source_question_changes r where r.import_id = imp.id and r.source_key = i.source_key
                      and r.kind = 'added' and r.status = 'rejected' and (r.after->'hashes') - 'position' = i.h - 'position')
    union all
    select source_key, id, 'removed', jsonb_build_object('question_text', question_text), null
    from current_q c
    where not exists (select 1 from incoming i where i.source_key = c.source_key)
      and not exists (select 1 from public.source_question_changes r where r.import_id = imp.id and r.source_key = c.source_key
                      and r.kind = 'removed' and r.status in ('accepted', 'rejected'))
    union all
    select source_key, id, 'prompt_changed', jsonb_build_object('question_text', question_text), jsonb_build_object('prompt', q->>'prompt', 'hash', nh->>'prompt')
    from matched where nh->>'prompt' is distinct from oh->>'prompt'
    union all
    select source_key, id, 'choices_changed', jsonb_build_object('choices', choices), jsonb_build_object('choices', q->'choices', 'hash', nh->>'choices')
    from matched where nh->>'choices' is distinct from oh->>'choices'
    union all
    select source_key, id, 'answer_suggestion_changed', jsonb_build_object('ai_predicted_choice_index', ai_predicted_choice_index),
      jsonb_build_object('correct_choice_index', q->'correct_choice_index')
    from matched where nh->'answer' is distinct from oh->'answer'
    union all
    select source_key, id, 'explanation_changed', jsonb_build_object('explanation', explanation, 'explanation_draft', explanation_draft),
      jsonb_build_object('explanation', q->>'explanation', 'hash', nh->>'explanation')
    from matched where nh->>'explanation' is distinct from oh->>'explanation'
    union all
    select source_key, id, 'figure_changed', jsonb_build_object('image_path', image_path, 'figure_sha256', oh->>'figure'),
      jsonb_build_object('figure_sha256', nh->>'figure')
    from matched where nh->>'figure' is distinct from oh->>'figure'
    union all
    select source_key, id, 'source_page_changed', jsonb_build_object('source_pdf_page', source_pdf_page), jsonb_build_object('source_page', q->'source_page')
    from matched where nh->'page' is distinct from oh->'page'
    union all
    select source_key, id, 'reordered', jsonb_build_object('rank', old_rank), jsonb_build_object('rank', new_rank, 'position', nh->'position')
    from matched where new_rank <> old_rank
  )
  select coalesce(jsonb_agg(jsonb_build_object('source_key', source_key, 'question_id', id, 'kind', kind, 'before', before, 'after', after)
           order by kind, source_key), '[]'::jsonb), count(*)
    into change_rows, change_total from diffs;

  if change_total = 0 then
    if p_dry_run then
      return jsonb_build_object('result', 'identical', 'project_id', imp.project_id);
    end if;
    insert into public.source_import_runs (import_id, commit_sha, manifest_sha256, question_file_sha256, content_sha256, rights_basis, result, imported_by)
    values (imp.id, commit_sha, manifest_sha, paper->>'question_file_sha256', paper->>'content_sha256', paper->>'rights_basis', 'identical', (select auth.uid()))
    returning id into new_run;
    update public.source_paper_imports set baseline_commit_sha = commit_sha, baseline_question_file_sha256 = paper->>'question_file_sha256',
      rights_basis = paper->>'rights_basis', provenance = coalesce(paper->'provenance', provenance), updated_at = now()
    where id = imp.id;
    -- Keep stored positions current even when only unrelated lines moved.
    update public.questions qq set source_hashes = qq.source_hashes || jsonb_build_object('position', (ord - 1)::integer)
    from jsonb_array_elements(qs) with ordinality as t(q, ord)
    where qq.project_id = imp.project_id and qq.source_key = q->>'source_key';
    return jsonb_build_object('result', 'identical', 'project_id', imp.project_id, 'run_id', new_run);
  end if;

  if p_dry_run then
    return jsonb_build_object('result', 'changes', 'project_id', imp.project_id, 'change_count', change_total, 'changes', change_rows);
  end if;

  insert into public.source_import_runs (import_id, commit_sha, manifest_sha256, question_file_sha256, content_sha256, rights_basis, result, change_count, imported_by)
  values (imp.id, commit_sha, manifest_sha, paper->>'question_file_sha256', paper->>'content_sha256', paper->>'rights_basis', 'changes_pending', change_total, (select auth.uid()))
  returning id into new_run;
  insert into public.source_question_changes (run_id, import_id, question_id, source_key, kind, before, after)
  select new_run, imp.id, nullif(c->>'question_id', '')::uuid, c->>'source_key', c->>'kind', c->'before', c->'after'
  from jsonb_array_elements(change_rows) c;
  update public.source_paper_imports set rights_basis = paper->>'rights_basis', updated_at = now() where id = imp.id;
  perform public.write_audit_event('source.changes_detected', 'project', imp.project_id, jsonb_build_object(
    'source_repository', repo, 'paper_key', paper_key, 'commit_sha', commit_sha, 'change_count', change_total));
  return jsonb_build_object('result', 'changes_pending', 'project_id', imp.project_id, 'run_id', new_run, 'change_count', change_total);
end;
$$;

-- ── Resolving a source change ───────────────────────────────────────────
--
-- Accepting applies the source value and sends the question back to review
-- (unverified), except for a page-number-only change. Rejecting keeps the
-- reviewed content and records the decision, so the same source value is
-- not raised again. Neither touches a paper that is approved, exported or
-- archived: reopen it first.
--
-- p_image_path: for an accepted figure change, the question-images object the
-- server uploaded for the new figure. An added question's figure is attached
-- afterwards with set_question_image_path, because its path needs the new id.
-- Returns the question id the change applies to (new for an addition).
create or replace function public.resolve_source_change(
  p_change_id uuid, p_accept boolean, p_note text default null, p_image_path text default null
) returns uuid
language plpgsql
security definer
set search_path = public, storage
as $$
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
      update public.questions set source_hashes = source_hashes || jsonb_build_object('figure', ch.after->'figure_sha256') where id = target;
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
        update public.questions set image_path = p_image_path,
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

-- ── Rights gate ─────────────────────────────────────────────────────────

-- Rights bases that allow distribution without an exception. Every paper in
-- the content repository is public_exam_unverified today.
create or replace function public.rights_basis_allows_distribution(p_basis text)
returns boolean
language sql
immutable
set search_path = public
as $$
  select p_basis in ('own_work', 'licensed', 'permission_granted');
$$;

create or replace function public.grant_rights_exception(
  p_source_repository text, p_paper_key text, p_document_reference text, p_note text default null
) returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare new_id uuid;
begin
  if not exists (select 1 from public.profiles where id = (select auth.uid()) and role = 'owner') then
    raise exception 'Only the owner can record a rights exception' using errcode = '42501';
  end if;
  if nullif(btrim(coalesce(p_document_reference, '')), '') is null or length(btrim(p_document_reference)) < 10 then
    raise exception 'A rights exception needs a reference to its legal documentation' using errcode = '22023';
  end if;
  insert into public.content_rights_exceptions (source_repository, paper_key, document_reference, note, granted_by)
  values (p_source_repository, p_paper_key, btrim(p_document_reference), p_note, (select auth.uid()))
  returning id into new_id;
  perform public.content_audit_write('rights_exception.granted', 'content_rights_exception', new_id::text, null,
    jsonb_build_object('source_repository', p_source_repository, 'paper_key', p_paper_key, 'document_reference', btrim(p_document_reference)));
  return new_id;
end;
$$;

create or replace function public.revoke_rights_exception(p_exception_id uuid, p_reason text)
returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  if not exists (select 1 from public.profiles where id = (select auth.uid()) and role = 'owner') then
    raise exception 'Only the owner can revoke a rights exception' using errcode = '42501';
  end if;
  update public.content_rights_exceptions set revoked_by = (select auth.uid()), revoked_at = now(), revoke_reason = left(p_reason, 2000)
  where id = p_exception_id and revoked_at is null;
  if not found then raise exception 'No active rights exception with that id' using errcode = 'P0002'; end if;
  perform public.content_audit_write('rights_exception.revoked', 'content_rights_exception', p_exception_id::text, null,
    jsonb_build_object('reason', p_reason));
end;
$$;

-- Whether a paper may be published. A paper that did not come from the
-- content repository is not gated here (it keeps today's behaviour).
create or replace function public.paper_distribution_eligibility(p_project_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = public
as $$
declare
  imp public.source_paper_imports%rowtype;
  exc public.content_rights_exceptions%rowtype;
  pending integer;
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

revoke execute on function public.import_source_paper(jsonb, boolean), public.resolve_source_change(uuid, boolean, text, text),
  public.grant_rights_exception(text, text, text, text), public.revoke_rights_exception(uuid, text),
  public.paper_distribution_eligibility(uuid), public.rights_basis_allows_distribution(text) from public, anon;
grant execute on function public.import_source_paper(jsonb, boolean), public.resolve_source_change(uuid, boolean, text, text),
  public.grant_rights_exception(text, text, text, text), public.revoke_rights_exception(uuid, text),
  public.paper_distribution_eligibility(uuid) to authenticated;
