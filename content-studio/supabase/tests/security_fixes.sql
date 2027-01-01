-- Rules of migration 20270102000000_security_fixes.sql (Decision 067). Run by
-- run.sh after phone_sign_in.sql.
\set ON_ERROR_STOP 1
set client_min_messages = notice;

create function pg_temp.expect(label text, got text, want text) returns void language plpgsql as $$
begin
  if got is null or got !~ want then raise exception 'FAIL %: got %, want %', label, coalesce(got, 'null'), want; end if;
  raise notice 'ok  %', label;
end $$;

-- 'admin' has entered the authenticator code, 'password' is the same person without it.
create function pg_temp.by(p_who text, p_sql text) returns text language plpgsql as $$
declare v text;
begin
  perform set_config('role', 'authenticated', true);
  perform set_config('request.jwt.claim.role', 'authenticated', true);
  perform set_config('request.jwt.claim.aal', case when p_who = 'password' then 'aal1' else 'aal2' end, true);
  perform set_config('request.jwt.claim.sub', '0e000000-0000-0000-0000-00000000000a', true);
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

-- A new student's reported transfer. Returns the order id.
create function pg_temp.reported(p_method text, p_ref text) returns uuid language plpgsql as $$
declare v_user uuid := gen_random_uuid(); v_order uuid; v text;
begin
  insert into auth.users (id, email, raw_app_meta_data) values (v_user, v_user || '@students.invalid', '{"account_type":"student"}');
  select order_id into v_order from public.create_purchase_order(v_user, 'all_papers_lifetime', 'sec-' || v_user);
  v := public.submit_payment(v_user, v_order, p_method, p_ref, 50000, now(), null);
  if v <> 'submitted' then raise exception 'submit_payment: %', v; end if;
  return v_order;
end $$;
create function pg_temp.approve(p_order uuid, p_bank text default null) returns text language sql as $$
  select pg_temp.by('admin', case when p_bank is null then format('select public.approve_payment(%L, 50000)', p_order)
    else format('select public.approve_payment(%L, 50000, null, %L)', p_order, p_bank) end);
$$;
create function pg_temp.unlocked(p_order uuid) returns text language sql as $$
  select status || ':' || public.has_entitlement(user_id, product_id)::text from public.purchase_orders where id = p_order;
$$;

insert into auth.users (id, email) values ('0e000000-0000-0000-0000-00000000000a', 'sec-admin@test'), ('0e000000-0000-0000-0000-00000000000b', 'sec-other@test');
update public.profiles set role = 'admin' where id = '0e000000-0000-0000-0000-00000000000a';
update public.products set price_minor = 50000, currency = 'ETB' where id = 'all_papers_lifetime';
update public.payment_methods set account_name = 'Test Account', account_number = '0900000000', enabled = true where id = 'telebirr';
update public.payment_methods set account_name = 'Test Account', account_number = '1000000006171', enabled = true where id = 'cbe';

-- ── A dash does not make a refunded transfer new ───────────────────────────
select pg_temp.reported('telebirr', 'SECDASH001') as d1 \gset
select pg_temp.expect('a Telebirr transfer is approved', pg_temp.approve(:'d1'), '^approved$');
select pg_temp.by('admin', format('select public.revoke_payment(%L, ''refunded'')', :'d1'));
select pg_temp.reported('telebirr', 'SEC-DASH-001') as d2 \gset
select pg_temp.expect('refunded, it does not unlock again with dashes in it', pg_temp.approve(:'d2'), '^error: This transfer already paid for order EUEE-');
select pg_temp.expect('and nothing was unlocked', pg_temp.unlocked(:'d2'), '^submitted:false$');
select pg_temp.reported('telebirr', 'SEC-DASH-002') as d3 \gset
select pg_temp.expect('a transfer first reported with dashes is approved', pg_temp.approve(:'d3'), '^approved$');
select pg_temp.by('admin', format('select public.revoke_payment(%L, ''refunded'')', :'d3'));
select pg_temp.reported('telebirr', 'SECDASH002') as d4 \gset
select pg_temp.expect('and does not unlock again without them', pg_temp.approve(:'d4'), '^error: This transfer already paid for order EUEE-');

-- ── A CBE receipt link is approved under the bank's own number ─────────────
select pg_temp.reported('cbe', 'FTSEC0000001') as c1 \gset
select pg_temp.expect('the bank''s own number needs nothing more', pg_temp.approve(:'c1'), '^approved$');
select pg_temp.reported('cbe', 'v2-secReceipt000001') as c2 \gset
select pg_temp.expect('a receipt link needs the bank''s number', pg_temp.approve(:'c2'), '^bank_number_needed$');
select pg_temp.expect('a number of another form is refused', pg_temp.approve(:'c2', 'v2-secReceipt000001'), '^bank_number_needed$');
select pg_temp.expect('the same transfer by its link does not unlock a second account', pg_temp.approve(:'c2', 'ftsec0000001'), '^error: This transfer already paid for order EUEE-');
select pg_temp.expect('and nothing was unlocked for it', pg_temp.unlocked(:'c2'), '^submitted:false$');
select pg_temp.expect('another transfer does, typed with spaces and small letters', pg_temp.approve(:'c2', ' ft sec0000002 '), '^approved$');
select pg_temp.expect('the bank''s number is what is used up', (select provider_reference from public.settled_transfers where order_id = :'c2'), '^FTSEC0000002$');
select pg_temp.reported('cbe', 'FTSEC0000002') as c3 \gset
select pg_temp.expect('so the number alone does not unlock another', pg_temp.approve(:'c3'), '^error: This transfer already paid for order EUEE-');
select pg_temp.reported('cbe', 'v2-secReceipt000003') as c4 \gset
update public.payment_checks set provider_reference = 'FTSEC0000004' where order_id = :'c4';
select pg_temp.expect('nothing is asked when the checker read the number', pg_temp.approve(:'c4'), '^approved$');
select pg_temp.expect('a student cannot read the bank''s number column', has_column_privilege('authenticated', 'public.purchase_orders', 'bank_reference', 'select')::text, '^false$');

-- ── A password alone is not an administrator, anywhere ─────────────────────
select pg_temp.by('admin', $$select public.create_project('Second step paper', 2016, 'Physics', 'natural_science')::text$$) as pid \gset
insert into public.questions (project_id, order_index, question_text, choices, correct_answer) values (:'pid', 0, 'Secret?', '["a","b","c","d"]', 'a');
select pg_temp.expect('with the code, drafts can be read', pg_temp.by('admin', format('select count(*)::text from public.questions where project_id = %L', :'pid')), '^1$');
select pg_temp.expect('a password alone reads no ' || t, pg_temp.by('password', format('select count(*)::text from public.%I', t)), '^0$')
  from unnest(array['questions', 'projects', 'question_revisions', 'audit_events', 'source_paper_imports', 'published_papers', 'download_events']) t;
select pg_temp.expect('a password alone reads only its own profile', pg_temp.by('password', 'select count(*)::text from public.profiles'), '^1$');
select pg_temp.expect('a password alone cannot create a paper', pg_temp.by('password', $$select public.create_project('X', 2016, 'Physics', 'natural_science')::text$$), '^(denied|error)');
select pg_temp.expect('nor add questions', pg_temp.by('password', format($$select public.import_manual_questions(%L, '[{"prompt":"x","choices":["a","b"]}]', null)::text$$, :'pid')), '^denied');
select id as qid from public.questions where project_id = :'pid' \gset
insert into storage.objects (bucket_id, name) values ('question-images', :'pid' || '/' || :'qid' || '/' || :'qid' || '.png');
select pg_temp.expect('with the code, a draft''s picture can be seen', pg_temp.by('admin', format('select count(*)::text from storage.objects where name like %L', :'pid' || '/%')), '^1$');
select pg_temp.expect('a password alone sees no stored file', pg_temp.by('password', 'select count(*)::text from storage.objects'), '^0$');

-- No rule may ask for the role alone: a new one written that way would fail here.
select pg_temp.expect('the role check itself asks for the code', pg_temp.by('password', 'select public.is_admin_or_owner()::text'), '^false$');
select pg_temp.expect('and passes with it', pg_temp.by('admin', 'select public.is_admin_or_owner()::text'), '^true$');

\echo ' all security fix checks passed'
