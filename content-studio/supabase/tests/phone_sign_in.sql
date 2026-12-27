-- Phone and password sign-in, one phone per account with access (migration
-- 20261231000000). Run by run.sh after admin_site.sql.

\set ON_ERROR_STOP 1
set client_min_messages = notice;

create function pg_temp.expect(label text, got text, want text) returns void language plpgsql as $$
begin
  if got is null or got !~ want then raise exception 'FAIL %: got %, want %', label, coalesce(got, 'null'), want; end if;
  raise notice 'ok  %', label;
end $$;

create function pg_temp.by(p_who text, p_sql text) returns text language plpgsql as $$
declare v text; v_role text := case p_who when 'service' then 'service_role' when 'anon' then 'anon' else 'authenticated' end;
begin
  perform set_config('role', v_role, true);
  perform set_config('request.jwt.claim.role', v_role, true);
  perform set_config('request.jwt.claim.aal', case when p_who = 'password' then 'aal1' else 'aal2' end, true);
  perform set_config('request.jwt.claim.sub', case when p_who in ('owner', 'password') then '00000000-0000-0000-0000-00000000000a'
    when p_who = 'student' then '00000000-0000-0000-0000-0000000b0001' else '' end, true);
  begin
    execute p_sql into v;
  exception when insufficient_privilege then v := 'denied: ' || sqlerrm;
            when others then v := 'error: ' || sqlerrm;
  end;
  perform set_config('role', 'postgres', true);
  perform set_config('request.jwt.claim.sub', '', true);
  perform set_config('request.jwt.claim.role', '', true);
  perform set_config('request.jwt.claim.aal', 'aal2', true);
  return v;
end $$;

\set A '''00000000-0000-0000-0000-0000000b0001'''
\set B '''00000000-0000-0000-0000-0000000b0002'''
\set PHONE1 '''device-hash-phone-one'''
\set PHONE2 '''device-hash-phone-two'''
insert into auth.users (id, email, encrypted_password, raw_app_meta_data) values
  (:A, 'aaaa@students.invalid', 'old', '{"account_type":"student"}'), (:B, 'bbbb@students.invalid', 'old', '{"account_type":"student"}');

-- ── Signing up ─────────────────────────────────────────────────────────────
select pg_temp.expect('a number nobody holds', coalesce(pg_temp.by('service', $$select public.student_login('+251911000001')$$), 'none'), '^none$');
select pg_temp.expect('a bad number is refused', pg_temp.by('service', format('select public.register_student(%L, ''0911'', ''Abebe'', %L)', :A, :PHONE1)), '^invalid$');
select pg_temp.expect('a missing name is refused', pg_temp.by('service', format('select public.register_student(%L, ''+251911000001'', '' '', %L)', :A, :PHONE1)), '^invalid$');
select pg_temp.expect('a student signs up', pg_temp.by('service', format('select public.register_student(%L, ''+251911000001'', '' Abebe '', %L)', :A, :PHONE1)), '^registered$');
select pg_temp.expect('the number is then taken', pg_temp.by('service', format('select public.register_student(%L, ''+251911000001'', ''Other'', %L)', :B, :PHONE2)), '^taken$');
select pg_temp.expect('the number leads to the account', pg_temp.by('service', $$select public.student_login('+251911000001')$$), '^aaaa@students.invalid$');
select pg_temp.expect('a number from an old email account is free', coalesce(pg_temp.by('service', $$select public.student_login('+251711223344')$$), 'none'), '^none$');
select pg_temp.expect('and its owner can sign up with it', pg_temp.by('service', format('select public.register_student(%L, ''+251711223344'', ''Sara'', %L)', :B, :PHONE2)), '^registered$');

-- ── One phone once there is access ─────────────────────────────────────────
select pg_temp.expect('without access the account follows the student', pg_temp.by('service', format('select public.claim_student_phone(%L, %L)', :A, :PHONE2)), '^ok$');
select pg_temp.expect('and leaves the first phone', pg_temp.by('service', format('select public.is_student_phone(%L, %L)::text', :A, :PHONE1)), '^false$');
select pg_temp.expect('back again', pg_temp.by('service', format('select public.claim_student_phone(%L, %L)', :A, :PHONE1)), '^ok$');
select pg_temp.expect('access is given', pg_temp.by('owner', format('select public.admin_set_access(%L, true, ''test access'')', :A)), '^given$');
select pg_temp.expect('the same phone signs in again', pg_temp.by('service', format('select public.claim_student_phone(%L, %L)', :A, :PHONE1)), '^ok$');
select pg_temp.expect('another phone is refused', pg_temp.by('service', format('select public.claim_student_phone(%L, %L)', :A, :PHONE2)), '^other_phone$');
select pg_temp.expect('a phone that will not say which it is is refused', pg_temp.by('service', format('select public.claim_student_phone(%L, null)', :A)), '^other_phone$');
select pg_temp.expect('the refused phone does not hold it', pg_temp.by('service', format('select public.is_student_phone(%L, %L)::text', :A, :PHONE2)), '^false$');
select pg_temp.expect('the first phone still does', pg_temp.by('service', format('select public.is_student_phone(%L, %L)::text', :A, :PHONE1)), '^true$');

-- ── Who may call what ──────────────────────────────────────────────────────
create temp table server_only (q text);
insert into server_only values (format('select public.claim_student_phone(%L, ''x'')', :A)), (format('select public.is_student_phone(%L, ''x'')::text', :A)),
  ($$select public.student_login('+251911000001')$$), (format('select public.register_student(%L, ''+251911000009'', ''Me'', ''device-hash-phone-one'')', :A)), (format('select public.student_email(%L)', :A));
select pg_temp.expect(w || ' cannot: ' || left(q, 40), pg_temp.by(w, q), '^denied') from server_only, unnest(array['anon', 'student', 'owner']) w;
create temp table support (q text);
insert into support values (format('select public.admin_release_phone(%L, ''test reason'')', :A)), (format('select public.admin_reset_password(%L, ''test reason'')::text', :A)),
  (format('select public.admin_change_number(%L, ''+251911000005'', ''test reason'')', :A));
select pg_temp.expect(w || ' cannot: ' || left(q, 40), pg_temp.by(w, q), '^(denied|error)') from support, unnest(array['anon', 'student', 'service', 'password']) w;
select pg_temp.expect('a student cannot move their own account', pg_temp.by('student', 'with u as (update public.student_accounts set device_hash = null returning 1) select count(*)::text from u'), '^denied');

-- ── Support ────────────────────────────────────────────────────────────────
insert into auth.sessions (user_id) values (:A), (:B);
select pg_temp.expect('releasing needs a reason', pg_temp.by('owner', format('select public.admin_release_phone(%L, '' '')', :A)), '^reason_required$');
select pg_temp.expect('support releases the phone', pg_temp.by('owner', format('select public.admin_release_phone(%L, ''lost phone'')', :A)), '^released$');
select pg_temp.expect('the old phone stops at once', pg_temp.by('service', format('select public.is_student_phone(%L, %L)::text', :A, :PHONE1)), '^false$');
select pg_temp.expect('only that student is signed out', (select string_agg(right(user_id::text, 1), ',') from auth.sessions), '^2$');
select pg_temp.expect('the next phone takes it', pg_temp.by('service', format('select public.claim_student_phone(%L, %L)', :A, :PHONE2)), '^ok$');
select pg_temp.expect('and the old one cannot take it back', pg_temp.by('service', format('select public.claim_student_phone(%L, %L)', :A, :PHONE1)), '^other_phone$');

select pg_temp.by('owner', format('select public.admin_reset_password(%L, ''forgot it'')::text', :A)) as reset \gset
select pg_temp.expect('a new password is made', (:'reset'::jsonb ->> 'password'), '^[a-z2-9]{10}$');
select pg_temp.expect('and it is the one that works', (select (encrypted_password = crypt(:'reset'::jsonb ->> 'password', encrypted_password))::text from auth.users where id = :A), '^true$');
select pg_temp.expect('nobody else''s changed', (select encrypted_password from auth.users where id = :B), '^old$');
select pg_temp.expect('staff passwords cannot be reset here', pg_temp.by('owner', 'select public.admin_reset_password(''00000000-0000-0000-0000-00000000000a'', ''test reason'')::text'), 'not_found');
select pg_temp.expect('the password is not in the history', (select count(*)::text from public.content_audit_log where after::text like '%' || (:'reset'::jsonb ->> 'password') || '%'), '^0$');

select pg_temp.expect('a number in use cannot be given', pg_temp.by('owner', format('select public.admin_change_number(%L, ''+251711223344'', ''wrong number'')', :A)), '^taken$');
select pg_temp.expect('an account with access keeps a number', pg_temp.by('owner', format('select public.admin_change_number(%L, null, ''not theirs'')', :A)), '^has_access$');
select pg_temp.expect('but the number can be corrected', pg_temp.by('owner', format('select public.admin_change_number(%L, ''+251911000002'', ''wrong number'')', :A)), '^changed$');
select pg_temp.expect('the old number is free', coalesce(pg_temp.by('service', $$select public.student_login('+251911000001')$$), 'none'), '^none$');
select pg_temp.expect('a number without access is freed', pg_temp.by('owner', format('select public.admin_change_number(%L, null, ''not theirs'')', :B)), '^freed$');
select pg_temp.expect('and can be used again', coalesce(pg_temp.by('service', $$select public.student_login('+251711223344')$$), 'none'), '^none$');
select pg_temp.expect('each step is in the history', (select count(distinct action)::text from public.content_audit_log where action like 'student.%'), '^4$');

-- ── What the admin site shows ──────────────────────────────────────────────
select pg_temp.expect('the name is shown and the made-up address is not', pg_temp.by('owner', format('select public.admin_student(%L)::text', :A)), '"name": "Abebe"');
select pg_temp.expect('no made-up address in the list', (position('students.invalid' in pg_temp.by('owner', 'select public.admin_students()::text')))::text, '^0$');
select pg_temp.expect('search by name', pg_temp.by('owner', 'select public.admin_students(''all'', ''abebe'')->>''total'''), '^1$');
select pg_temp.expect('made-up addresses cannot be searched', pg_temp.by('owner', 'select public.admin_students(''all'', ''students.invalid'')->>''total'''), '^0$');
select 'phone sign-in checks passed' as result;
