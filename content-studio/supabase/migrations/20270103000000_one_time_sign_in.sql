-- Signing up once is enough (Decision 068). The phone that holds an account is
-- signed back in without its password after a reinstall, or when its session
-- was lost. Signing out on the phone ends that until the next sign-in.
--
-- The phone's own id (kept only as a hash) is what proves it. It already
-- decides which phone may use an account; a released phone holds nothing, so
-- it is never let back in.
--
-- Additive: servers that do not know these functions work as before.

alter table public.student_accounts
  -- When this account last signed in on its phone; null after signing out.
  add column returns_at timestamptz;

create index student_accounts_returns_idx on public.student_accounts (device_hash) where returns_at is not null;

-- Accounts signed in today count as signed in; on a shared phone, the last one.
update public.student_accounts s set returns_at = s.device_bound_at
  from (select distinct on (device_hash) user_id from public.student_accounts
         where device_hash is not null order by device_hash, device_bound_at desc nulls last, user_id) last
 where last.user_id = s.user_id;

-- The last account to sign in on a phone is the one that comes back to it.
create function public.keep_signed_in(p_user_id uuid, p_device_hash text)
returns void language sql security definer set search_path = public as $$
  update student_accounts set returns_at = null where device_hash = p_device_hash and user_id <> p_user_id and returns_at is not null;
  update student_accounts set returns_at = now() where user_id = p_user_id and device_hash = p_device_hash;
$$;
revoke execute on function public.keep_signed_in(uuid, text) from public, anon, authenticated, service_role;

-- As before, and the phone is remembered.
create or replace function public.register_student(p_user_id uuid, p_phone text, p_name text, p_device_hash text)
returns text language plpgsql security definer set search_path = public as $$
begin
  if p_phone !~ '^\+251[79][0-9]{8}$' or char_length(btrim(coalesce(p_name, ''))) not between 2 and 60 or p_device_hash is null then
    return 'invalid';
  end if;
  insert into student_accounts (user_id, phone, login_phone, name, device_hash, device_bound_at)
    values (p_user_id, p_phone, p_phone, btrim(p_name), p_device_hash, now())
    on conflict do nothing;
  if not found then return 'taken'; end if;
  perform public.keep_signed_in(p_user_id, p_device_hash);
  return 'registered';
end;
$$;

create or replace function public.claim_student_phone(p_user_id uuid, p_device_hash text)
returns text language plpgsql security definer set search_path = public as $$
declare v_held text;
begin
  if p_device_hash is null then return 'other_phone'; end if;
  select device_hash into v_held from student_accounts where user_id = p_user_id for update;
  if not found then return 'not_found'; end if;
  if v_held is distinct from p_device_hash then
    if v_held is not null and public.has_entitlement(p_user_id, 'all_papers_lifetime') then return 'other_phone'; end if;
    update student_accounts set device_hash = p_device_hash, device_bound_at = now(), updated_at = now() where user_id = p_user_id;
  end if;
  perform public.keep_signed_in(p_user_id, p_device_hash);
  return 'ok';
end;
$$;

-- ── Called by the studio server only ───────────────────────────────────────
-- The account to sign back in on a phone; no row when there is none.
create function public.returning_student(p_device_hash text)
returns table (email text, phone text) language sql stable security definer set search_path = public, auth as $$
  select u.email::text, s.login_phone from student_accounts s join users u on u.id = s.user_id
   where s.device_hash = p_device_hash and s.returns_at is not null and s.login_phone is not null
     and u.raw_app_meta_data ->> 'account_type' = 'student'
   order by s.returns_at desc limit 1;
$$;

-- The student signed out on this phone. It still holds the account.
create function public.forget_student_phone(p_device_hash text)
returns void language sql security definer set search_path = public as $$
  update student_accounts set returns_at = null where device_hash = p_device_hash and returns_at is not null;
$$;

do $$
declare f text;
begin
  foreach f in array array['returning_student(text)', 'forget_student_phone(text)'] loop
    execute format('revoke execute on function public.%s from public, anon, authenticated', f);
    execute format('grant execute on function public.%s to service_role', f);
  end loop;
end $$;
