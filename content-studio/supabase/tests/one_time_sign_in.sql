-- A phone that comes back is signed in by itself (migration 20270103000000,
-- Decision 068). Run by run.sh after security_fixes.sql.

\set ON_ERROR_STOP 1
set client_min_messages = notice;

create function pg_temp.expect(label text, got text, want text) returns void language plpgsql as $$
begin
  if got is distinct from want then raise exception 'FAIL %: got %, want %', label, coalesce(got, 'null'), coalesce(want, 'null'); end if;
  raise notice 'ok  %', label;
end $$;
-- Asked as the studio server asks.
create function pg_temp.back(p_phone text) returns text language plpgsql as $$
declare v text;
begin
  perform set_config('role', 'service_role', true);
  select email || ' ' || phone into v from public.returning_student(p_phone);
  perform set_config('role', 'postgres', true);
  return v;
end $$;
create function pg_temp.claim(p_user uuid, p_phone text) returns text language plpgsql as $$
declare v text;
begin
  perform set_config('role', 'service_role', true);
  v := public.claim_student_phone(p_user, p_phone);
  perform set_config('role', 'postgres', true);
  return v;
end $$;

\set C '''00000000-0000-0000-0000-0000000c0001'''
\set D '''00000000-0000-0000-0000-0000000c0002'''
insert into auth.users (id, email, raw_app_meta_data) values
  (:C, 'cccc@students.invalid', '{"account_type":"student"}'), (:D, 'dddd@students.invalid', '{"account_type":"student"}');

select pg_temp.expect('a phone nobody used', pg_temp.back('one-time-phone-aaaa'), null);
select public.register_student(:C, '+251911700001', 'Chaltu', 'one-time-phone-aaaa');
select pg_temp.expect('after signing up the phone comes back', pg_temp.back('one-time-phone-aaaa'), 'cccc@students.invalid +251911700001');
select pg_temp.expect('another phone does not', pg_temp.back('one-time-phone-bbbb'), null);
select pg_temp.expect('nor one that does not say which it is', pg_temp.back(null), null);

-- Two students sharing a phone: the last one to sign in.
select public.register_student(:D, '+251911700002', 'Dawit', 'one-time-phone-aaaa');
select pg_temp.expect('the last to sign up on a shared phone', pg_temp.back('one-time-phone-aaaa'), 'dddd@students.invalid +251911700002');
select pg_temp.expect('the other signs in', pg_temp.claim(:C, 'one-time-phone-aaaa'), 'ok');
select pg_temp.expect('and is the one who comes back', pg_temp.back('one-time-phone-aaaa'), 'cccc@students.invalid +251911700001');

-- Signing out is remembered, and never brings the other student back instead.
set role service_role;
select public.forget_student_phone('one-time-phone-aaaa');
reset role;
select pg_temp.expect('after signing out nobody comes back', pg_temp.back('one-time-phone-aaaa'), null);
select pg_temp.expect('the phone still holds the account', public.is_student_phone(:C, 'one-time-phone-aaaa')::text, 'true');
select pg_temp.expect('signing in again', pg_temp.claim(:C, 'one-time-phone-aaaa'), 'ok');
select pg_temp.expect('makes it come back again', pg_temp.back('one-time-phone-aaaa'), 'cccc@students.invalid +251911700001');

-- Moved, released, freed or staff accounts.
select pg_temp.expect('the account moves', pg_temp.claim(:C, 'one-time-phone-bbbb'), 'ok');
select pg_temp.expect('the old phone no longer comes back', pg_temp.back('one-time-phone-aaaa'), null);
select pg_temp.expect('the new one does', pg_temp.back('one-time-phone-bbbb'), 'cccc@students.invalid +251911700001');
insert into public.user_entitlements (user_id, product_id, status, granted_at) values (:C, 'all_papers_lifetime', 'active', now());
select pg_temp.expect('an unlocked account refuses a third phone', pg_temp.claim(:C, 'one-time-phone-cccc'), 'other_phone');
select pg_temp.expect('which does not come back to it', pg_temp.back('one-time-phone-cccc'), null);
update public.student_accounts set device_hash = null, device_bound_at = null where user_id = :C; -- as admin_release_phone does
select pg_temp.expect('a released phone does not come back', pg_temp.back('one-time-phone-bbbb'), null);
select pg_temp.claim(:D, 'one-time-phone-dddd');
update public.student_accounts set login_phone = null where user_id = :D; -- as admin_change_number does
select pg_temp.expect('nor an account whose number was freed', pg_temp.back('one-time-phone-dddd'), null);
update public.student_accounts set login_phone = '+251911700002' where user_id = :D;
update auth.users set raw_app_meta_data = '{}' where id = :D;
select pg_temp.expect('nor one that is not a student', pg_temp.back('one-time-phone-dddd'), null);

select pg_temp.expect('only the server may ask or forget', (
  select string_agg(r || ':' || f, ', ') from unnest(array['anon', 'authenticated']) r,
    unnest(array['public.returning_student(text)', 'public.forget_student_phone(text)', 'public.claim_student_phone(uuid, text)', 'public.register_student(uuid, text, text, text)']) f
  where has_function_privilege(r, f, 'execute')), null);
select 'one-time sign-in checks passed' as result;
