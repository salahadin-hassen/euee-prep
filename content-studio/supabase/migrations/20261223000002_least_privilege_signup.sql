-- Self-signups get no studio rights (security review, finding H-1).
--
-- Until now every new auth user got a 'reviewer' profile, so anyone who used
-- the public sign-up endpoint with the publishable key became an assignable
-- studio reviewer. Now:
--   * students (app_metadata.account_type = 'student', set only by the studio
--     server) get no profile at all;
--   * everyone else gets 'pending', which no policy or function accepts, until
--     an owner promotes them.
-- Existing profiles keep their roles.
alter table public.profiles alter column role set default 'pending';

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if coalesce(new.raw_app_meta_data ->> 'account_type', '') = 'student' then
    return new;
  end if;
  insert into public.profiles (id, display_name, role)
  values (new.id, coalesce(new.raw_user_meta_data ->> 'display_name', new.email), 'pending');
  return new;
end;
$$;
revoke execute on function public.handle_new_user() from public, anon, authenticated;

-- Only an owner may grant or remove the owner and admin roles (finding M-1).
-- The SQL editor (no signed-in user) is still allowed, and logged. The service
-- role is not: a leaked service key must not be able to mint an administrator
-- who could then approve payments.
create or replace function public.guard_profile_role()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid();
begin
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
revoke execute on function public.guard_profile_role() from public, anon, authenticated;
drop trigger if exists guard_profile_role on public.profiles;
create trigger guard_profile_role before update of role on public.profiles
  for each row execute function public.guard_profile_role();
