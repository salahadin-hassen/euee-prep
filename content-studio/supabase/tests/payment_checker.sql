-- The payment checker's rules (migration 20261227000000, Decision 055). Run by
-- run.sh after access.sql, against the same throwaway database. Every check
-- raises an exception on failure.

\set ON_ERROR_STOP 1
set client_min_messages = notice;

create function pg_temp.expect(label text, got text, want text) returns void language plpgsql as $$
begin
  if got is null or got !~ want then raise exception 'FAIL %: got %, want %', label, coalesce(got, 'null'), want; end if;
  raise notice 'ok  %', label;
end $$;

-- Runs one statement as a role and returns its text result, or "denied"/the error.
create function pg_temp.as_role(p_role text, p_uid text, p_sql text) returns text language plpgsql as $$
declare v text;
begin
  perform set_config('role', p_role, true);
  perform set_config('request.jwt.claim.sub', coalesce(p_uid, ''), true);
  perform set_config('request.jwt.claim.role', p_role, true);
  begin
    execute p_sql into v;
  exception when insufficient_privilege then v := 'denied: ' || sqlerrm;
            when others then v := 'error: ' || sqlerrm;
  end;
  perform set_config('role', 'postgres', true);
  perform set_config('request.jwt.claim.sub', '', true);
  perform set_config('request.jwt.claim.role', '', true);
  return v;
end $$;

-- A student with a reported order. Returns the order id.
create sequence pg_temp.n;
create function pg_temp.reported(p_method text, p_ref text, p_user uuid default null) returns uuid language plpgsql as $$
declare v_user uuid := p_user; v_order uuid; v text;
begin
  if v_user is null then
    v_user := gen_random_uuid();
    insert into auth.users (id, email, raw_app_meta_data)
      values (v_user, 'checker-' || nextval('pg_temp.n') || '@test', '{"account_type":"student"}');
  end if;
  select order_id into v_order from public.create_purchase_order(v_user, 'all_papers_lifetime', 'chk-' || gen_random_uuid());
  v := public.submit_payment(v_user, v_order, p_method, p_ref, 50000, now(), null);
  if v <> 'submitted' then raise exception 'submit_payment: %', v; end if;
  return v_order;
end $$;

-- Claims this order's check and settles it with a good receipt, changed by
-- p_change. '$ref' in the note stands for the order's own reference.
create function pg_temp.settle(p_order uuid, p_change jsonb default '{}') returns text language plpgsql as $$
declare
  v_order public.purchase_orders%rowtype; v_lease uuid; v_out text; r jsonb;
begin
  select * into v_order from public.purchase_orders where id = p_order;
  update public.payment_checks set next_attempt_at = now() + interval '1 day' where state <> 'done' and order_id <> p_order;
  update public.payment_checks set next_attempt_at = now() where state <> 'done' and order_id = p_order;
  select lease_token into v_lease from public.claim_payment_check() where order_id = p_order;
  if v_lease is null then return 'not claimed'; end if;
  r := jsonb_build_object('ref', case when v_order.payment_method = 'telebirr' then v_order.transaction_reference else 'FT' || upper(substr(md5(p_order::text), 1, 10)) end,
    'status', 'COMPLETED', 'amount', 50000, 'currency', 'ETB', 'paid_at', now(), 'payer', 'Some Payer',
    'name', case when v_order.payment_method = 'telebirr' then 'TEST ACCOUNT' else 'Ato Test  Account' end,
    'account', case when v_order.payment_method = 'telebirr' then '2519****0000' else '1****6171' end, 'note', '$ref') || p_change;
  v_out := public.settle_payment_check(p_order, v_lease, r->>'ref', r->>'status', (r->>'amount')::bigint, r->>'currency',
    (r->>'paid_at')::timestamptz, r->>'payer', r->>'name', r->>'account', replace(r->>'note', '$ref', v_order.reference));
  return v_out || ':' || coalesce((select reason from public.payment_checks where order_id = p_order), '')
    || ':' || (select status from public.purchase_orders where id = p_order)
    || ':' || public.has_entitlement(v_order.user_id, 'all_papers_lifetime')::text;
end $$;

update public.payment_methods set account_name = 'Test Account', account_number = '0900000000' where id = 'telebirr';
update public.payment_methods set account_name = 'Test Account', account_number = '1000000006171', enabled = true where id = 'cbe';

-- ── Off, then trial ────────────────────────────────────────────────────────
select pg_temp.expect('the checker ships switched off', (select mode from public.payment_checker_settings), '^off$');
select pg_temp.reported('telebirr', 'CHKOFF0001') as o_off \gset
select pg_temp.expect('off: nothing is handed out', pg_temp.settle(:'o_off'), '^not claimed$');
select pg_temp.expect('off: the checker is still seen', (select (last_seen_at is not null)::text from public.payment_checker_state), '^true$');
update public.payment_checker_settings set mode = 'shadow';
select pg_temp.expect('trial: a perfect receipt approves nothing', pg_temp.settle(:'o_off'), '^would_approve::submitted:false$');
select pg_temp.expect('trial: nothing is marked used', (select count(*)::text from public.settled_transfers where provider_reference = 'CHKOFF0001'), '^0$');

-- ── On: what unlocks ───────────────────────────────────────────────────────
update public.payment_checker_settings set mode = 'on', daily_limit = 1000;
select pg_temp.reported('telebirr', 'chkgood001') as o_good \gset
select pg_temp.expect('a good Telebirr receipt unlocks', pg_temp.settle(:'o_good'), '^approved::approved:true$');
select pg_temp.expect('the approval names the checker, no person, and the amount',
  (select decision_source || ':' || (decided_by is null)::text || ':' || verified_amount_minor from public.purchase_orders where id = :'o_good'), '^checker:true:50000$');
select pg_temp.expect('the decision is in the audit log, without the payer',
  (select string_agg(action, ',' order by action) || ':' || bool_or(after::text ilike '%Some Payer%')::text from public.content_audit_log l
     join public.purchase_orders o on o.reference = l.entity_key where o.id = :'o_good' and action in ('payment_check.approved', 'purchase_order.approved')),
  '^payment_check.approved,purchase_order.approved:false$');
select pg_temp.reported('cbe', 'v2-aBcDeFgHiJkLmNoP') as o_caps \gset
select pg_temp.expect('a CBE receipt id keeps its capitals',
  (select receipt_id || ' ' || transaction_reference from public.purchase_orders where id = :'o_caps'), '^v2-aBcDeFgHiJkLmNoP V2-ABCDEFGHIJKLMNOP$');
select pg_temp.expect('a good CBE receipt unlocks, title and spacing ignored', pg_temp.settle(pg_temp.reported('cbe', 'v2-goodGoodGood0001')), '^approved::approved:true$');
select pg_temp.expect('a note with other words and spaces still counts',
  pg_temp.settle(pg_temp.reported('telebirr', 'CHKNOTE001'), '{"note":"for $ref thanks"}'), '^approved:');

-- ── On: what never unlocks by itself ───────────────────────────────────────
create function pg_temp.refused(p_label text, p_change jsonb, p_reason text) returns void language sql as $$
  select pg_temp.expect(p_label, pg_temp.settle(pg_temp.reported('telebirr', 'CHKBAD' || lpad(nextval('pg_temp.n')::text, 4, '0')), p_change),
    '^needs_review:' || p_reason || ':submitted:false$')
$$;
select pg_temp.refused('a failed transfer', '{"status":"FAILED"}', 'not_completed');
select pg_temp.refused('a pending transfer', '{"status":"PENDING"}', 'not_completed');
select pg_temp.refused('no status', '{"status":null}', 'not_completed');
select pg_temp.refused('too little', '{"amount":49999}', 'wrong_amount');
select pg_temp.refused('too much (refund by hand)', '{"amount":50001}', 'wrong_amount');
select pg_temp.refused('no amount', '{"amount":null}', 'wrong_amount');
select pg_temp.refused('another currency', '{"currency":"USD"}', 'wrong_currency');
select pg_temp.refused('another number on the receipt', '{"ref":"SOMEOTHER1"}', 'wrong_receipt');
select pg_temp.refused('no number on the receipt', '{"ref":null}', 'receipt_unreadable');
select pg_temp.refused('another account', '{"account":"2519****1111"}', 'wrong_receiver');
select pg_temp.refused('a fully masked account', '{"account":"********"}', 'wrong_receiver');
select pg_temp.refused('no account', '{"account":null}', 'wrong_receiver');
select pg_temp.refused('another name on a matching account', '{"name":"Somebody Else"}', 'wrong_receiver_name');
select pg_temp.refused('no name', '{"name":""}', 'wrong_receiver_name');
select pg_temp.refused('money sent before the order', jsonb_build_object('paid_at', now() - interval '20 minutes'), 'paid_before_order');
select pg_temp.refused('money sent in the future', jsonb_build_object('paid_at', now() + interval '1 hour'), 'wrong_time');
select pg_temp.refused('no time', '{"paid_at":null}', 'wrong_time');
select pg_temp.refused('no order reference in the note', '{"note":"school"}', 'note_missing');
select pg_temp.refused('no note', '{"note":null}', 'note_missing');
select pg_temp.refused('a note naming another order', '{"note":"EUEE-ABCD2345"}', 'note_names_another_order');

update public.payment_checker_settings set require_order_note = false;
select pg_temp.refused('note not required: still not another order''s money', '{"note":"euee abcd 2345"}', 'note_names_another_order');
select pg_temp.expect('note not required: a transfer without one unlocks', pg_temp.settle(pg_temp.reported('telebirr', 'CHKNONOTE1'), '{"note":null}'), '^approved:');

-- ── One transfer pays once ─────────────────────────────────────────────────
select pg_temp.settle(pg_temp.reported('cbe', 'v2-firstUseOfMoney01'), '{"ref":"FTONCE000001"}') as x \gset
select pg_temp.expect('first use of a CBE transfer', :'x', '^approved:');
select pg_temp.expect('the same transfer under another receipt id is refused',
  pg_temp.settle(pg_temp.reported('cbe', 'v2-secondUseMoney002'), '{"ref":"ftonce000001"}'), '^needs_review:transfer_already_used:submitted:false$');
select user_id as u_good from public.purchase_orders where id = :'o_good' \gset
select pg_temp.expect('the admin revokes an automatic approval', pg_temp.as_role('authenticated', '00000000-0000-0000-0000-00000000000a',
  format('select public.revoke_payment(%L, %L)', :'o_good', 'refunded')), '^revoked$');
select pg_temp.expect('refunded money does not unlock again', pg_temp.settle(pg_temp.reported('telebirr', 'CHKGOOD001')), '^needs_review:transfer_already_used:');

-- Approved by hand from its link, before the bank's number was known; refunded; tried again.
select pg_temp.reported('cbe', 'v2-byHandFirst00001') as o_hand \gset
select pg_temp.expect('an admin approves by hand', pg_temp.as_role('authenticated', '00000000-0000-0000-0000-00000000000a',
  format('select public.approve_payment(%L, 50000, null, %L)', :'o_hand', 'FTBYHAND0001')), '^approved$');
select pg_temp.expect('the queue drops what an admin decided', pg_temp.settle(:'o_hand'), '^not claimed$');
select pg_temp.expect('and says so', (select outcome || ':' || reason from public.payment_checks where order_id = :'o_hand'), '^needs_review:taken_by_admin$');
select pg_temp.as_role('authenticated', '00000000-0000-0000-0000-00000000000a', format('select public.revoke_payment(%L, %L)', :'o_hand', 'refunded'));
select pg_temp.expect('the same link does not unlock a second time', pg_temp.settle(pg_temp.reported('cbe', 'v2-byHandFirst00001')), '^needs_review:transfer_already_used:');

-- An admin is stopped too, unless it is the same student after a revocation.
select pg_temp.reported('cbe', 'v2-adminDouble00001') as o_dbl \gset
select pg_temp.settle(:'o_dbl', '{"ref":"FTONCE000001"}');
select pg_temp.expect('an admin cannot approve a transfer that already paid', pg_temp.as_role('authenticated', '00000000-0000-0000-0000-00000000000a',
  format('select public.approve_payment(%L, 50000)', :'o_dbl')), '^error: This transfer already paid for order EUEE-');
select pg_temp.expect('and that approval left nothing behind', (select status || ':' || public.has_entitlement(user_id, product_id)::text from public.purchase_orders where id = :'o_dbl'), '^submitted:false$');
select pg_temp.reported('cbe', 'v2-mistakeRevoked01') as o_mist \gset
select pg_temp.settle(:'o_mist', '{"ref":"FTMISTAKE001"}');
select pg_temp.as_role('authenticated', '00000000-0000-0000-0000-00000000000a', format('select public.revoke_payment(%L, %L)', :'o_mist', 'my mistake'));
select pg_temp.reported('cbe', 'v2-mistakeRevoked02', (select user_id from public.purchase_orders where id = :'o_mist')) as o_mist2 \gset
select pg_temp.expect('after a mistaken revocation the checker still asks a person', pg_temp.settle(:'o_mist2', '{"ref":"FTMISTAKE001"}'), '^needs_review:transfer_already_used:');
select pg_temp.expect('and the admin can give the same student access again', pg_temp.as_role('authenticated', '00000000-0000-0000-0000-00000000000a',
  format('select public.approve_payment(%L, 50000)', :'o_mist2')), '^approved$');

-- Two open orders quoting one transfer. The one named in the note wins; without a note, neither does.
select pg_temp.settle(pg_temp.reported('cbe', 'v2-thiefQuotesIt0001'), '{"ref":"FTSHARED0001","note":"EUEE-ABCD2345"}') as x \gset
select pg_temp.expect('someone else''s transfer is not theirs', :'x', '^needs_review:note_names_another_order:');
select pg_temp.expect('without a note, a transfer two orders name goes to a person',
  pg_temp.settle(pg_temp.reported('cbe', 'v2-alsoQuotesIt00002'), '{"ref":"FTSHARED0001","note":null}'), '^needs_review:transfer_claimed_twice:');
select pg_temp.expect('the order named in the note gets it', pg_temp.settle(pg_temp.reported('cbe', 'v2-realOwnerOfIt0003'), '{"ref":"FTSHARED0001"}'), '^approved:');
update public.payment_checker_settings set require_order_note = true;

-- ── Limits, switches and leases ────────────────────────────────────────────
update public.payment_checker_settings set daily_limit = 1;
select pg_temp.refused('over the daily limit', '{}', 'daily_limit');
update public.payment_checker_settings set daily_limit = 1000;

select pg_temp.reported('telebirr', 'CHKLEASE01') as o_l \gset
update public.payment_checks set next_attempt_at = now() + interval '1 day' where state = 'queued' and order_id <> :'o_l';
select lease_token as l1 from public.claim_payment_check() \gset
select pg_temp.expect('a check in progress is not handed out twice', (select count(*)::text from public.claim_payment_check()), '^0$');
select pg_temp.expect('a wrong lease settles nothing', public.settle_payment_check(:'o_l', gen_random_uuid(), 'CHKLEASE01', 'COMPLETED', 50000, 'ETB', now(), null, 'Test Account', '2519****0000', null), '^lease_lost$');
select pg_temp.expect('no lease settles nothing', public.settle_payment_check(:'o_l', null, 'CHKLEASE01', 'COMPLETED', 50000, 'ETB', now(), null, 'Test Account', '2519****0000', null), '^lease_lost$');
select pg_temp.expect('a wrong lease defers nothing', public.defer_payment_check(:'o_l', gen_random_uuid(), 'bank_unreachable'), '^lease_lost$');
update public.payment_checks set lease_until = now() - interval '1 second' where order_id = :'o_l';
select lease_token as l2 from public.claim_payment_check() \gset
select pg_temp.expect('a crashed checker''s work is handed out again', (:'l2' <> :'l1')::text, '^true$');
select pg_temp.expect('the old lease is dead', public.defer_payment_check(:'o_l', :'l1', 'bank_unreachable'), '^lease_lost$');
update public.payment_checker_settings set mode = 'off';
select pg_temp.expect('switched off while a receipt was on its way: nothing unlocks',
  public.settle_payment_check(:'o_l', :'l2', 'CHKLEASE01', 'COMPLETED', 50000, 'ETB', now(), null, 'Test Account', '2519****0000', (select reference from public.purchase_orders where id = :'o_l')), '^off$');
select pg_temp.expect('and the order still waits', (select status from public.purchase_orders where id = :'o_l'), '^submitted$');
update public.payment_checker_settings set mode = 'on';

select pg_temp.expect('an admin''s review in progress is left alone', (
  select pg_temp.as_role('authenticated', '00000000-0000-0000-0000-00000000000a', format('select public.start_payment_review(%L)', :'o_l'))
    || '/' || pg_temp.settle(:'o_l')), '^under_review/not claimed$');

-- A bank that does not answer is asked again, then a person is.
do $$
declare v_order uuid := pg_temp.reported('telebirr', 'CHKRETRY01'); v_lease uuid; v text; v_tries integer := 0; v_wait interval := '0';
begin
  loop
    update public.payment_checks set next_attempt_at = now() + interval '1 day' where state <> 'done' and order_id <> v_order;
    update public.payment_checks set next_attempt_at = now() where order_id = v_order;
    select lease_token into v_lease from public.claim_payment_check();
    v := public.defer_payment_check(v_order, v_lease, 'bank_unreachable');
    v_tries := v_tries + 1;
    exit when v <> 'queued' or v_tries > 30;
    v_wait := v_wait + (select next_attempt_at - now() from public.payment_checks where order_id = v_order);
  end loop;
  perform pg_temp.expect('an unreachable bank: 10 tries over 4 to 5 hours, then an administrator',
    v_tries || ' ' || v || ' ' || extract(hour from v_wait) || ' ' || (select status from public.purchase_orders where id = v_order), '^10 needs_review [45] submitted$');
end $$;
select pg_temp.reported('cbe', 'FT26123ABCDE') as o_ft \gset
select pg_temp.expect('a CBE number without its link goes to an administrator at once',
  (select outcome || ':' || reason from public.payment_checks where order_id = :'o_ft'), '^needs_review:no_receipt_id$');

-- ── Matching ───────────────────────────────────────────────────────────────
select pg_temp.expect('account matching', (select string_agg(public.payment_account_matches(m, s, a)::text, ',' order by i) from (values
  (1, 'telebirr', '2519****0002', '0911110002'), (2, 'telebirr', '0911110002', '+251 911 11 0002'), (3, 'cbe', '1****6171', '1000000006171'),
  (4, 'telebirr', '2517****0002', '0911110002'), (5, 'cbe', '****6171', '1000000006171'), (6, 'cbe', '1****171', '1000000006171'),
  (7, 'cbe', '2****6171', '1000000006171'), (8, 'cbe', '1****6171', '6171'), (9, 'cbe', '6171', '1000000006171'), (10, 'cbe', '1****6171', null)) t(i, m, s, a)),
  '^true,true,true,false,false,false,false,false,false,false$');

-- ── Who may do what ────────────────────────────────────────────────────────
select pg_temp.expect(r || ' cannot ' || f, pg_temp.as_role(r, '00000000-0000-0000-0000-00000000000c', q), '^denied') from
  (values ('anon'), ('authenticated')) roles(r),
  (values ('claim', 'select count(*)::text from public.claim_payment_check()'),
          ('defer', 'select public.defer_payment_check(gen_random_uuid(), gen_random_uuid(), ''bank_unreachable'')'),
          ('settle', 'select public.settle_payment_check(gen_random_uuid(), gen_random_uuid(), ''A'', ''A'', 1, ''ETB'', now(), null, null, null, null)')) calls(f, q);
select pg_temp.expect('a reviewer reads no ' || t, pg_temp.as_role('authenticated', '00000000-0000-0000-0000-00000000000c', format('select count(*)::text from public.%I', t)), '^0$')
  from unnest(array['payment_checks', 'settled_transfers', 'payment_checker_settings', 'payment_checker_state']) t;
select pg_temp.expect('a reviewer cannot switch the checker on', pg_temp.as_role('authenticated', '00000000-0000-0000-0000-00000000000c',
  $q$with u as (update public.payment_checker_settings set mode = 'on' returning 1) select count(*)::text from u$q$), '^0$');
select pg_temp.expect('the server key cannot ' || f, pg_temp.as_role('service_role', null, q), '^denied') from
  (values ('switch the checker on', $q$with u as (update public.payment_checker_settings set mode = 'on' returning 1) select count(*)::text from u$q$),
          ('raise the daily limit', $q$with u as (update public.payment_checker_settings set daily_limit = 1000 returning 1) select count(*)::text from u$q$),
          ('free a used transfer', $q$with u as (delete from public.settled_transfers returning 1) select count(*)::text from u$q$),
          ('rewrite a check', $q$with u as (update public.payment_checks set outcome = 'approved' returning 1) select count(*)::text from u$q$)) c(f, q);
select pg_temp.expect('an admin switches it off, and that is audited', pg_temp.as_role('authenticated', '00000000-0000-0000-0000-00000000000a',
  $q$with u as (update public.payment_checker_settings set mode = 'off' returning 1) select count(*)::text from u$q$), '^1$');
select pg_temp.expect('with the admin''s name on it',
  (select (count(*) > 0)::text from public.content_audit_log where action = 'payment_checker_settings.update' and actor_id = '00000000-0000-0000-0000-00000000000a' and after->>'mode' = 'off'), '^true$');

\echo all payment checker checks passed
