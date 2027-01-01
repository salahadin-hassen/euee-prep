-- The admin site's functions (migration 20261228000000, Decision 056). Run by
-- run.sh after payment_checker.sql, against the same throwaway database.

\set ON_ERROR_STOP 1
set client_min_messages = notice;

create function pg_temp.expect(label text, got text, want text) returns void language plpgsql as $$
begin
  if got is null or got !~ want then raise exception 'FAIL %: got %, want %', label, coalesce(got, 'null'), want; end if;
  raise notice 'ok  %', label;
end $$;

-- who: 'owner' (both steps), 'password' (the owner, password only), 'reviewer',
-- 'student', 'service', 'anon'.
create function pg_temp.by(p_who text, p_sql text) returns text language plpgsql as $$
declare v text; v_role text := case p_who when 'service' then 'service_role' when 'anon' then 'anon' else 'authenticated' end;
begin
  perform set_config('role', v_role, true);
  perform set_config('request.jwt.claim.role', v_role, true);
  perform set_config('request.jwt.claim.aal', case when p_who = 'password' then 'aal1' else 'aal2' end, true);
  perform set_config('request.jwt.claim.sub', case p_who when 'owner' then '00000000-0000-0000-0000-00000000000a' when 'password' then '00000000-0000-0000-0000-00000000000a'
    when 'reviewer' then '00000000-0000-0000-0000-00000000000c' when 'student' then '00000000-0000-0000-0000-0000000ad001' else '' end, true);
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

insert into auth.users (id, email, raw_app_meta_data) values
  ('00000000-0000-0000-0000-0000000ad001', 'Buyer.One@test', '{"account_type":"student"}'),
  ('00000000-0000-0000-0000-0000000ad002', 'friend@test', '{"account_type":"student"}');
insert into public.student_accounts (user_id, phone) values
  ('00000000-0000-0000-0000-0000000ad001', '+251911223344'), ('00000000-0000-0000-0000-0000000ad002', '+251711223344');
update public.payment_checker_settings set mode = 'off';
select order_id as o1 from public.create_purchase_order('00000000-0000-0000-0000-0000000ad001', 'all_papers_lifetime', 'admin-site-1') \gset
select public.submit_payment('00000000-0000-0000-0000-0000000ad001', :'o1', 'telebirr', 'ADMSITE001', 50000, now(), 'Buyer One') as x \gset
insert into public.published_papers (pack_id, subject_slug, subject_title, stream, year, title, question_count, pack_version, size_bytes, storage_path, minimum_app_version)
  select 'admin-test-paper', 'physics', 'Physics', 'natural_science', 2016, 'Test', 60, v, 10, 'admin-test-paper/' || v || '.zip', '1.0.0' from unnest(array['1.0.9', '1.0.10']) v;

-- ── Only an administrator, and only after both sign-in steps ───────────────
create temp table calls (f text, q text);
insert into calls values
  ('home', 'select left(public.admin_home()::text, 1)'), ('payments', 'select left(public.admin_payments(''all'')::text, 1)'),
  ('payment', format('select left(public.admin_payment(%L)::text, 1)', :'o1')), ('students', 'select left(public.admin_students()::text, 1)'),
  ('student', 'select left(public.admin_student(''00000000-0000-0000-0000-0000000ad001'')::text, 1)'), ('content', 'select left(public.admin_content()::text, 1)'),
  ('health', 'select left(public.admin_health()::text, 1)'), ('history', 'select left(public.admin_history()::text, 1)'), ('settings', 'select left(public.admin_settings()::text, 1)');
select pg_temp.expect('the owner reads ' || f, pg_temp.by('owner', q), '^\{') from calls;
insert into calls values
  ('hide', 'select public.admin_set_hidden(''admin-test-paper'', true, ''test reason'')'),
  ('give access', 'select public.admin_set_access(''00000000-0000-0000-0000-0000000ad001'', true, ''test reason'')'),
  ('save price', 'select public.admin_save_price(100)'), ('save account', 'select public.admin_save_method(''telebirr'', ''x y'', ''0911111111'', null, true)'),
  ('save checker', 'select public.admin_save_checker(''on'', 5, false)'), ('set free', 'select public.admin_set_free(''admin-test-paper'', true)'),
  ('export', 'select public.admin_payments_export(current_date, current_date)::text'),
  ('mark fixed', 'select public.admin_mark_error_fixed(''x'')'),
  ('approve', format('select public.approve_payment(%L, 50000)', :'o1')), ('reject', format('select public.reject_payment(%L, ''test reason'')', :'o1')),
  ('refund', format('select public.revoke_payment(%L, ''test reason'')', :'o1')), ('old review list', 'select count(*)::text from public.payment_review_list(array[''submitted''])');
select pg_temp.expect(who || ' cannot call ' || f, pg_temp.by(who, q), '^denied') from calls, unnest(array['password', 'reviewer', 'student', 'service', 'anon']) who;
select pg_temp.expect('the internal order function is closed to ' || who, pg_temp.by(who, 'select public.admin_order_json(null)::text'), '^denied')
  from unnest(array['owner', 'reviewer', 'service', 'anon']) who;

-- The same, straight at the tables.
select pg_temp.expect('a password alone reads no ' || t, pg_temp.by('password', format('select count(*)::text from public.%I', t)), '^0$')
  from unnest(array['payment_checks', 'settled_transfers', 'products', 'payment_methods', 'content_audit_log', 'payment_checker_settings', 'paper_access_tiers']) t;
select pg_temp.expect('a password alone reads nobody else''s ' || t, pg_temp.by('password', format('select count(*)::text from public.%I where user_id <> auth.uid()', t)), '^0$')
  from unnest(array['purchase_orders', 'student_accounts', 'user_entitlements']) t;
select pg_temp.expect('a password alone cannot ' || w, pg_temp.by('password', q), '^(0|denied.*)$') from (values
  ('change the price', 'with u as (update public.products set price_minor = 1, currency = ''ETB'' returning 1) select count(*)::text from u'),
  ('change the account', 'with u as (update public.payment_methods set account_number = ''0999999999'' returning 1) select count(*)::text from u'),
  ('switch the checker on', 'with u as (update public.payment_checker_settings set mode = ''on'' returning 1) select count(*)::text from u'),
  ('make a paper free', 'with u as (insert into public.paper_access_tiers (pack_id, tier) values (''admin-test-paper'', ''trial'') returning 1) select count(*)::text from u'),
  ('promote someone', 'with u as (update public.profiles set role = ''admin'' where role = ''reviewer'' returning 1) select count(*)::text from u')) c(w, q);

-- Papers and their files: the second step for every kind of change.
insert into storage.objects (bucket_id, name) values ('published-papers', 'admin-test-paper/1.0.9.zip');
insert into calls values
  ('paper: change a paper', 'with u as (update public.published_papers set title = title where pack_id = ''admin-test-paper'' returning 1) select count(*)::text from u'),
  ('paper: read the papers', 'select count(*)::text from public.published_papers where pack_id = ''admin-test-paper'''),
  ('paper: read the files', 'select count(*)::text from storage.objects where name = ''admin-test-paper/1.0.9.zip'''),
  ('paper: replace a file', 'with u as (update storage.objects set metadata = ''{}'' where name = ''admin-test-paper/1.0.9.zip'' returning 1) select count(*)::text from u'),
  ('paper: list a paper', 'with u as (insert into public.published_papers (pack_id, subject_slug, subject_title, stream, year, title, question_count, pack_version, size_bytes, storage_path, minimum_app_version) values (''second-step'', ''x'', ''x'', ''natural_science'', 2017, ''x'', 1, ''1.0.0'', 1, ''second-step/1.0.0.zip'', ''1.0.0'') returning 1) select count(*)::text from u'),
  ('paper: store a file', 'with u as (insert into storage.objects (bucket_id, name) values (''published-papers'', ''second-step/1.0.0.zip'') returning 1) select count(*)::text from u'),
  ('paper: remove a file', 'with u as (delete from storage.objects where name = ''second-step/1.0.0.zip'' returning 1) select count(*)::text from u'),
  ('paper: remove a paper', 'with u as (delete from public.published_papers where pack_id = ''second-step'' returning 1) select count(*)::text from u');
set storage.allow_delete_query = 'true';
select pg_temp.expect(who || ' cannot ' || f, pg_temp.by(who, q), '^(0|denied.*)$') from calls, unnest(array['password', 'reviewer', 'student', 'anon']) who where f like 'paper: %';
select pg_temp.expect('the owner with both steps can ' || f, pg_temp.by('owner', q), '^[12]$') from (select * from calls where f like 'paper: %') c;
delete from calls where f like 'paper: %';
delete from storage.objects where name = 'admin-test-paper/1.0.9.zip';

-- A change that cannot be written into the history does not happen.
alter table public.content_audit_log add constraint history_is_full check (action = 'never') not valid;
select pg_temp.expect('without a history entry: ' || w, pg_temp.by('owner', q), 'history_is_full') from (values
  ('no approval', format('select public.approve_payment(%L, 50000)', :'o1')),
  ('no new price', 'select public.admin_save_price(12345)'),
  ('no paper made free', 'select public.admin_set_free(''admin-test-paper'', true)')) c(w, q);
alter table public.content_audit_log drop constraint history_is_full;
select pg_temp.expect('and nothing changed', (select o.status || ':' || (select count(*) from public.products where price_minor = 12345) || ':' || public.paper_tier('admin-test-paper')
  from public.purchase_orders o where o.id = :'o1'), '^submitted:0:paid$');
select pg_temp.expect('a student still reads their own order', pg_temp.by('student', 'select count(*)::text from public.purchase_orders'), '^1$');
select pg_temp.expect('and their own phone, nobody else''s', pg_temp.by('student', 'select count(*)::text from public.student_accounts'), '^1$');
select pg_temp.expect('nobody writes hidden papers directly: ' || who, pg_temp.by(who, 'with u as (delete from public.content_hidden returning 1) select count(*)::text from u'), '^denied')
  from unnest(array['owner', 'service', 'student']) who;
select pg_temp.expect('nobody reads app errors directly: ' || who, pg_temp.by(who, 'select count(*)::text from public.app_errors'), '^denied')
  from unnest(array['owner', 'service', 'student', 'anon']) who;

-- ── Finding things ─────────────────────────────────────────────────────────
select pg_temp.expect('search by ' || w, pg_temp.by('owner', format('select (public.admin_payments(''waiting'', %L))->>''total''', q)), '^1$') from (values
  ('email, any capitals', 'BUYER.one'), ('phone', '911223344'), ('transfer number', 'admsite001'), ('payer', 'buyer one'), ('order reference', (select reference from public.purchase_orders where id = :'o1'))) s(w, q);
select pg_temp.expect('% is a character, not a wildcard', pg_temp.by('owner', 'select (public.admin_payments(''all'', ''%''))->>''total'''), '^0$');
select pg_temp.expect('an unknown view is refused', pg_temp.by('owner', 'select (public.admin_payments(''x''))::text'), '^error');
select pg_temp.expect('pages hold 25 and do not overlap', pg_temp.by('owner', $q$
  select (public.admin_payments('all')->>'total')::int > 25 and jsonb_array_length(public.admin_payments('all')->'rows') = 25
     and not exists (select 1 from jsonb_array_elements(public.admin_payments('all')->'rows') a, jsonb_array_elements(public.admin_payments('all', null, 25)->'rows') b where a->>'id' = b->>'id')$q$), '^t');
select pg_temp.expect('waiting is oldest first', pg_temp.by('owner', $q$
  select (r->0->>'submitted_at')::timestamptz <= (r->-1->>'submitted_at')::timestamptz from (select public.admin_payments('waiting')->'rows' r) x$q$), '^t');
select pg_temp.expect('one payment, with its history', pg_temp.by('owner', format('select p->>''email'' || jsonb_array_length(p->''history'') from public.admin_payment(%L) p', :'o1')), '^Buyer.One@test2$');
select pg_temp.expect('students: found by phone, no access yet', pg_temp.by('owner', 'select public.admin_students(''none'', ''711223344'')->''rows''->0->>''access'''), '^none$');
select pg_temp.expect('content shows the newest version by number', pg_temp.by('owner',
  'select p->>''version'' from jsonb_array_elements(public.admin_content()->''papers'') p where p->>''id'' = ''admin-test-paper'''), '^1\.0\.10$');

-- ── Money adds up ──────────────────────────────────────────────────────────
select pg_temp.by('owner', 'select public.admin_home()->''payments''->>''earned_total''') as before \gset
select pg_temp.expect('approving', pg_temp.by('owner', format('select public.approve_payment(%L, 50000)', :'o1')), '^approved$');
select pg_temp.expect('earned grows by the price', (pg_temp.by('owner', 'select public.admin_home()->''payments''->>''earned_total''')::bigint - :'before'::bigint)::text, '^50000$');
select pg_temp.expect('today''s bar matches the approvals of today', (pg_temp.by('owner', 'select public.admin_home()->''days''->-1->>''earned''') =
  (select sum(verified_amount_minor)::text from public.purchase_orders where status in ('approved', 'revoked')
    and (decided_at at time zone 'Africa/Addis_Ababa')::date = (now() at time zone 'Africa/Addis_Ababa')::date))::text, '^true$');
select pg_temp.expect('thirty days, today last', pg_temp.by('owner', $q$
  select jsonb_array_length(d) || ':' || ((d->-1->>'day')::date = (now() at time zone 'Africa/Addis_Ababa')::date) from (select public.admin_home()->'days' d) x$q$), '^30:true$');
select pg_temp.expect('paid access is ended only by a refund', pg_temp.by('owner', 'select public.admin_set_access(''00000000-0000-0000-0000-0000000ad001'', false, ''by mistake'')'), '^paid_order$');
select pg_temp.expect('a refund', pg_temp.by('owner', format('select public.revoke_payment(%L, ''refunded'')', :'o1')), '^revoked$');
select pg_temp.expect('takes it off the total again', (pg_temp.by('owner', 'select public.admin_home()->''payments''->>''earned_total''')::bigint - :'before'::bigint)::text, '^0$');

-- ── Access given for free ──────────────────────────────────────────────────
create function pg_temp.access(p_give text, p_reason text) returns text language sql as $$
  select pg_temp.by('owner', format('select public.admin_set_access(''00000000-0000-0000-0000-0000000ad002'', %s, %L)', p_give, p_reason)) $$;
select pg_temp.expect('needs a reason', pg_temp.access('true', ' '), '^reason_required$');
select pg_temp.expect('given', pg_temp.access('true', 'helped with testing'), '^given$');
select pg_temp.expect('the student has it', public.has_entitlement('00000000-0000-0000-0000-0000000ad002', 'all_papers_lifetime')::text, '^true$');
select pg_temp.expect('twice changes nothing', pg_temp.access('true', 'again and again'), '^already_has_access$');
select pg_temp.expect('it is not counted as money', pg_temp.by('owner', 'select public.admin_students(''given'', ''friend'')->>''total'''), '^1$');
select pg_temp.expect('the log has who and why', (select (actor_id is not null)::text || (after->>'reason') from public.content_audit_log where action = 'access.given_free' order by id desc limit 1), '^truehelped with testing$');
select pg_temp.expect('taken back', pg_temp.access('false', 'no longer testing'), '^removed$');
select pg_temp.expect('gone', public.has_entitlement('00000000-0000-0000-0000-0000000ad002', 'all_papers_lifetime')::text, '^false$');
select pg_temp.expect('not for yourself', pg_temp.by('owner', 'select public.admin_set_access(''00000000-0000-0000-0000-00000000000a'', true, ''for me'')'), '^own_account$');
select pg_temp.expect('not for a stranger', pg_temp.by('owner', 'select public.admin_set_access(gen_random_uuid(), true, ''who is this'')'), '^not_found$');

-- ── Hiding ─────────────────────────────────────────────────────────────────
select pg_temp.expect('hide needs a reason', pg_temp.by('owner', 'select public.admin_set_hidden(''admin-test-paper'', true)'), '^reason_required$');
select pg_temp.expect('hide', pg_temp.by('owner', 'select public.admin_set_hidden(''admin-test-paper'', true, ''wrong answer in 12'')'), '^hidden$');
select pg_temp.expect('the student server sees it', pg_temp.by('service', 'select reason from public.content_hidden where content_id = ''admin-test-paper'''), '^wrong answer in 12$');
select pg_temp.expect('show again', pg_temp.by('owner', 'select public.admin_set_hidden(''admin-test-paper'', false)'), '^shown$');
select pg_temp.expect('nothing to hide', pg_temp.by('owner', 'select public.admin_set_hidden(''no-such-paper'', true, ''test'')'), '^not_found$');

-- ── App errors ─────────────────────────────────────────────────────────────
create function pg_temp.err(p_place text, p_version text default '1.2.0', p_client text default 'c1') returns text language sql as $$
  select pg_temp.by('service', format('select public.report_app_error(''StateError'', %L, false, %L, ''android 14'', %L)', p_place, p_version, p_client)) $$;
select pg_temp.expect('students cannot call it directly', pg_temp.by('student', 'select public.report_app_error(''a'', ''b'', false, ''1.0.0'', ''x'', ''c'')'), '^denied');
select pg_temp.expect('recorded', pg_temp.err('home_screen.dart:10'), '^recorded$');
select pg_temp.expect('counted, not repeated', pg_temp.err('home_screen.dart:10') || (select times from public.app_errors where place = 'home_screen.dart:10'), '^recorded');
select pg_temp.expect('two times', (select times || ':' || (select sum(times) from public.app_error_days) from public.app_errors where place = 'home_screen.dart:10'), '^2:2$');
select pg_temp.expect('marked fixed', pg_temp.by('owner', format('select public.admin_mark_error_fixed(%L)', (select fingerprint from public.app_errors limit 1))), '^fixed$');
select pg_temp.err('home_screen.dart:10') as x \gset
select pg_temp.expect('an old app does not reopen it', (select (fixed_at is not null)::text from public.app_errors where place = 'home_screen.dart:10'), '^true$');
select pg_temp.err('home_screen.dart:10', '1.3.0') as x \gset
select pg_temp.expect('a newer one does', (select (fixed_at is null)::text from public.app_errors where place = 'home_screen.dart:10'), '^true$');
select pg_temp.expect('a bad version is refused', pg_temp.err('x.dart:1', '1.2'), '^invalid$');
select pg_temp.expect('a flood from one network stops at 30 an hour', (select count(*) filter (where pg_temp.err('flood.dart:' || n, '1.2.0', 'c2') = 'recorded')::text from generate_series(1, 40) n), '^30$');

-- ── Settings ───────────────────────────────────────────────────────────────
select pg_temp.expect(w, pg_temp.by('owner', q), want) from (values
  ('a price of a few cents is refused', 'select public.admin_save_price(5)', '^invalid_price$'),
  ('the price', 'select public.admin_save_price(12000)', '^saved$'),
  ('the same price again', 'select public.admin_save_price(12000)', '^unchanged$'),
  ('a Telebirr number', 'select public.admin_save_method(''telebirr'', ''Test Account'', ''0911 22 33 44'', '''', true)', '^saved$'),
  ('a mistyped Telebirr number is refused', 'select public.admin_save_method(''telebirr'', ''Test Account'', ''091122334'', '''', true)', '^invalid_number$'),
  ('a CBE number one digit short is refused', 'select public.admin_save_method(''cbe'', ''Test Account'', ''100000000617'', '''', true)', '^invalid_number$'),
  ('a method without a name stays off', 'select public.admin_save_method(''cbe'', '''', ''1000000006171'', '''', true)', '^incomplete$'),
  ('an unknown checker mode is refused', 'select public.admin_save_checker(''auto'', 5, true)', '^invalid$'),
  ('the checker''s settings', 'select public.admin_save_checker(''shadow'', 5, true)', '^saved$'),
  ('a free paper', 'select public.admin_set_free(''admin-test-paper'', true)', '^free$'),
  ('a paper that does not exist', 'select public.admin_set_free(''nope'', true)', '^not_found$'),
  ('and paid again', 'select public.admin_set_free(''admin-test-paper'', false)', '^paid$'),
  ('the export has today''s sales and refunds', 'select (jsonb_array_length(public.admin_payments_export((now() at time zone ''Africa/Addis_Ababa'')::date, (now() at time zone ''Africa/Addis_Ababa'')::date)) > 1)::text', '^true$')) c(w, q, want);
select pg_temp.expect('an existing order keeps its old price', (select amount_minor::text from public.purchase_orders where id = :'o1'), '^50000$');
-- What the race tests after this file expect.
update public.payment_methods set account_name = 'Test Account', account_number = '0900000000' where id = 'telebirr';
update public.products set price_minor = 50000 where id = 'all_papers_lifetime';

\echo all admin site checks passed
