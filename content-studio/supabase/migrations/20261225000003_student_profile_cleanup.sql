-- Students get no studio profile, on hosted Supabase too.
--
-- handle_new_user() skips the profile when app_metadata.account_type is
-- 'student'. Hosted Supabase Auth inserts the account first and writes
-- app_metadata in a second statement, so at insert time the marker is missing
-- and every student received a 'pending' profile (found on the staging
-- project, 2026-12-24). 'pending' opens nothing in the studio, but students
-- would fill the list of accounts waiting for a staff role.
--
-- When an account becomes a student, drop its profile, only while the role is
-- still 'pending': an account that was given a staff role is never touched.
-- Rollback: drop trigger on_auth_user_marked_student on auth.users;
--           drop function public.handle_student_marked();
create or replace function public.handle_student_marked()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  delete from profiles where id = new.id and role = 'pending';
  return new;
end;
$$;
revoke execute on function public.handle_student_marked() from public, anon, authenticated, service_role;

drop trigger if exists on_auth_user_marked_student on auth.users;
create trigger on_auth_user_marked_student
  after update of raw_app_meta_data on auth.users
  for each row
  when (new.raw_app_meta_data ->> 'account_type' = 'student'
        and old.raw_app_meta_data ->> 'account_type' is distinct from 'student')
  execute function public.handle_student_marked();

-- Student accounts created before this migration.
delete from public.profiles p using auth.users u
  where u.id = p.id and p.role = 'pending' and u.raw_app_meta_data ->> 'account_type' = 'student';
