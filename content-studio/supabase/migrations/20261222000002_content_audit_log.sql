-- Append-only record of the changes that matter most for the content and
-- for who can reach it (docs/content-security-audit.md, finding C-9):
--   * published_papers: every publish, replace and delete
--   * profiles: every role change and every new account
--   * review_assignments: every status change (revoke, complete)
--
-- Written by triggers, so it records changes made through the studio, the
-- SQL editor, the CLI or the service role alike. actor_id is null when there
-- is no signed-in user (SQL editor, service role); db_role says which.
-- A logging failure never blocks the change itself: it raises a warning.
--
-- Additive only: one new table, five functions, five triggers.
-- No existing table, policy, function or row changes.

create table if not exists public.content_audit_log (
  id bigint generated always as identity primary key,
  at timestamptz not null default now(),
  actor_id uuid,                 -- auth.uid(); no foreign key, so history outlives deleted users
  db_role text not null,         -- authenticated / service_role / postgres …
  action text not null,          -- e.g. published_paper.insert, profile.role_changed
  entity text not null,
  entity_key text,
  before jsonb,
  after jsonb
);

create index if not exists content_audit_log_at_idx on public.content_audit_log (at desc);
create index if not exists content_audit_log_entity_idx on public.content_audit_log (entity, entity_key);

alter table public.content_audit_log enable row level security;

revoke all on public.content_audit_log from public, anon, authenticated;
grant select on public.content_audit_log to authenticated;
-- Supabase grants every table to service_role by default. Entries are written
-- only by content_audit_write (security definer, runs as the owner), so the
-- service key gets read access only: it cannot forge, edit or wipe entries.
revoke all on public.content_audit_log from service_role;
grant select on public.content_audit_log to service_role;

drop policy if exists "admins can read the content audit log" on public.content_audit_log;
create policy "admins can read the content audit log"
  on public.content_audit_log for select to authenticated
  using (public.is_admin_or_owner());

-- Rows can't be changed or removed, even by roles that bypass RLS through the
-- API. (A database owner can still drop the trigger; that is itself visible.)
create or replace function public.content_audit_log_immutable()
returns trigger
language plpgsql
as $$
begin
  raise exception 'content_audit_log is append-only' using errcode = '42501';
end;
$$;

drop trigger if exists content_audit_log_immutable on public.content_audit_log;
create trigger content_audit_log_immutable
  before update or delete on public.content_audit_log
  for each row execute function public.content_audit_log_immutable();

-- Row triggers do not fire on TRUNCATE, so block it separately.
drop trigger if exists content_audit_log_no_truncate on public.content_audit_log;
create trigger content_audit_log_no_truncate
  before truncate on public.content_audit_log
  for each statement execute function public.content_audit_log_immutable();

create or replace function public.content_audit_write(
  p_action text, p_entity text, p_key text, p_before jsonb, p_after jsonb
) returns void
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.content_audit_log (actor_id, db_role, action, entity, entity_key, before, after)
  values (
    (select auth.uid()),
    coalesce(nullif((select auth.role()), ''), current_user),
    p_action, p_entity, p_key, p_before, p_after
  );
exception when others then
  raise warning 'content_audit_log write failed: %', sqlerrm;
end;
$$;

revoke execute on function public.content_audit_write(text, text, text, jsonb, jsonb) from public, anon, authenticated;

-- published_papers: the whole row is catalog metadata (no content, no secrets).
create or replace function public.audit_published_papers()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  perform public.content_audit_write(
    'published_paper.' || lower(tg_op),
    'published_papers',
    coalesce(new.pack_id, old.pack_id) || '@' || coalesce(new.pack_version, old.pack_version),
    case when tg_op <> 'INSERT' then to_jsonb(old) end,
    case when tg_op <> 'DELETE' then to_jsonb(new) end
  );
  return coalesce(new, old);
end;
$$;

drop trigger if exists audit_published_papers on public.published_papers;
create trigger audit_published_papers
  after insert or update or delete on public.published_papers
  for each row execute function public.audit_published_papers();

-- profiles: only the role, never names or other fields.
create or replace function public.audit_profile_roles()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if tg_op = 'INSERT' then
    perform public.content_audit_write('profile.created', 'profiles', new.id::text,
      null, jsonb_build_object('role', new.role));
  elsif tg_op = 'DELETE' then
    perform public.content_audit_write('profile.deleted', 'profiles', old.id::text,
      jsonb_build_object('role', old.role), null);
  elsif new.role is distinct from old.role then
    perform public.content_audit_write('profile.role_changed', 'profiles', new.id::text,
      jsonb_build_object('role', old.role), jsonb_build_object('role', new.role));
  end if;
  return coalesce(new, old);
end;
$$;

drop trigger if exists audit_profile_roles on public.profiles;
create trigger audit_profile_roles
  after insert or update of role or delete on public.profiles
  for each row execute function public.audit_profile_roles();

-- review_assignments: status changes (revoking is a status change).
create or replace function public.audit_review_assignment_status()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.status is distinct from old.status then
    perform public.content_audit_write('review_assignment.status_changed', 'review_assignments', new.id::text,
      jsonb_build_object('status', old.status, 'reviewer_id', old.reviewer_id, 'project_id', old.project_id),
      jsonb_build_object('status', new.status));
  end if;
  return new;
end;
$$;

drop trigger if exists audit_review_assignment_status on public.review_assignments;
create trigger audit_review_assignment_status
  after update of status on public.review_assignments
  for each row execute function public.audit_review_assignment_status();

revoke execute on function public.audit_published_papers() from public, anon, authenticated;
revoke execute on function public.audit_profile_roles() from public, anon, authenticated;
revoke execute on function public.audit_review_assignment_status() from public, anon, authenticated;
revoke execute on function public.content_audit_log_immutable() from public, anon, authenticated;
