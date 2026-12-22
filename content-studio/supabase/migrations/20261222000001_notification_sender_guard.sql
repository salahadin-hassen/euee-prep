-- create_notification ran with owner rights and checked nothing, so any
-- signed-in account (including a self sign-up) could put any title and text
-- in any user's studio notifications (docs/security-review.md, S-11).
--
-- Callers today, all still allowed:
--   * the extraction screen notifies the signed-in user themselves;
--   * assign_reviewer, run by an admin, notifies the reviewer;
--   * the worker routes use the service role.
-- Signatures and grants are unchanged.
--
-- The service role is recognised by its JWT claim (auth.role()) or by the
-- database role the API switched to (the 'role' setting), so it works with
-- both legacy service_role JWTs and newer secret API keys. API users cannot
-- change the 'role' setting themselves.

create or replace function public.create_notification(
  p_user_id uuid, p_project_id uuid, p_job_id uuid,
  p_kind public.notification_kind, p_title text, p_body text default null
) returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  new_id uuid;
begin
  if not (
    coalesce(p_user_id = (select auth.uid()), false)
    or public.is_admin_or_owner()
    or coalesce((select auth.role()), '') = 'service_role'
    or current_setting('role', true) = 'service_role'
  ) then
    raise exception 'You can only notify yourself' using errcode = '42501';
  end if;
  insert into public.notifications (user_id, project_id, job_id, kind, title, body)
  values (p_user_id, p_project_id, p_job_id, p_kind, left(btrim(p_title), 200), nullif(btrim(p_body), ''))
  returning id into new_id;
  return new_id;
end;
$$;

create or replace function public.create_notification(
  p_user_id uuid, p_project_id uuid, p_job_id uuid,
  p_kind public.notification_kind, p_title text, p_body text, p_assignment_id uuid
) returns uuid
language plpgsql
security definer
set search_path = public
as $$
declare
  new_id uuid;
begin
  if not (
    coalesce(p_user_id = (select auth.uid()), false)
    or public.is_admin_or_owner()
    or coalesce((select auth.role()), '') = 'service_role'
    or current_setting('role', true) = 'service_role'
  ) then
    raise exception 'You can only notify yourself' using errcode = '42501';
  end if;
  insert into public.notifications (user_id, project_id, job_id, assignment_id, kind, title, body)
  values (p_user_id, p_project_id, p_job_id, p_assignment_id, p_kind, left(btrim(p_title), 200), nullif(btrim(p_body), ''))
  returning id into new_id;
  return new_id;
end;
$$;
