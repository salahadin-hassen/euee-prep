-- Made-up people, papers and payments for a local run. Nothing here is real.
\set ON_ERROR_STOP 1
select setseed(0.42);
insert into auth.users (id, email, last_sign_in_at) values
  ('00000000-0000-4000-8000-0000000000a1', 'owner@example.test', now()), ('00000000-0000-4000-8000-0000000000a2', 'reviewer@example.test', now());
update public.profiles set role = 'owner' where id = '00000000-0000-4000-8000-0000000000a1';
update public.profiles set role = 'reviewer' where id = '00000000-0000-4000-8000-0000000000a2';
update public.products set price_minor = 10000, currency = 'ETB' where id = 'all_papers_lifetime';
update public.payment_methods set account_name = 'Practice Account', account_number = case id when 'cbe' then '1000000006171' else '0911000000' end, enabled = true;
update public.payment_checker_settings set mode = 'shadow';
update public.payment_checker_state set last_seen_at = now() - interval '2 minutes';

insert into auth.users (id, email, raw_app_meta_data, created_at, last_sign_in_at)
  select ('10000000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid, 'student' || n || '@example.test', '{"account_type":"student"}',
         now() - (60 - n) * interval '21 hours', now() - (60 - n) * interval '9 hours' from generate_series(1, 60) n;
insert into public.student_accounts (user_id, phone) select id, '+2519' || lpad((11000000 + row_number() over (order by created_at))::text, 8, '0') from auth.users where id::text like '10000000%';
-- Every second one signs in with a phone number (Decision 064).
update public.student_accounts set login_phone = phone, name = 'Student ' || right(phone, 3), device_hash = 'practice-device-' || user_id, device_bound_at = now()
  where right(phone, 1) in ('0', '2', '4', '6', '8');
update auth.users u set email = u.id || '@students.invalid' from public.student_accounts s where s.user_id = u.id and s.login_phone is not null;

insert into public.published_papers (pack_id, subject_slug, subject_title, stream, year, title, question_count, pack_version, size_bytes, storage_path, minimum_app_version, published_at)
  select s.slug || '-' || y || '-' || st, s.slug, s.name, st, y, s.name || ' ' || y, 60, '1.0.0', 90000, s.slug || y || st, '1.0.0', now() - interval '40 days'
  from (values ('physics', 'Physics', 'natural_science'), ('chemistry', 'Chemistry', 'natural_science'), ('biology', 'Biology', 'natural_science'), ('mathematics', 'Mathematics', 'natural_science'),
               ('geography', 'Geography', 'social_science'), ('history', 'History', 'social_science'), ('economics', 'Economics', 'social_science')) s(slug, name, st), generate_series(2014, 2016) y;
insert into public.paper_access_tiers (pack_id, tier) values ('mathematics-2016-natural_science', 'trial'), ('physics-2016-natural_science', 'trial'), ('geography-2016-social_science', 'trial');
insert into public.note_packs (subject_slug, version, size_bytes, unit_count) values ('chemistry', '1.0.0', 210000, 22), ('biology', '1.0.0', 240000, 24);
insert into public.download_events (at, pack_id, pack_version, client_hash, allowed, reason)
  select now() - random() * random() * interval '30 days', p.pack_id, '1.0.0', 'x', n % 40 <> 0, case when n % 40 = 0 then 'install_hour' end
  from generate_series(1, 900) n cross join lateral (select pack_id from public.published_papers offset (n * 7) % 21 limit 1) p;

-- Orders through the real functions, then moved back in time.
do $$
declare v_user uuid; v_order uuid; n integer; v_ref text; v_lease uuid; v_note text;
begin
  for n in 1..38 loop
    v_user := ('10000000-0000-4000-8000-' || lpad(n::text, 12, '0'))::uuid;
    select order_id into v_order from public.create_purchase_order(v_user, 'all_papers_lifetime', 'local-order-' || n);
    select reference into v_note from public.purchase_orders where id = v_order;
    if n = 38 then continue; end if;
    v_ref := 'CLQ' || lpad(n::text, 7, '0');
    if n % 3 = 0 then perform public.submit_payment(v_user, v_order, 'cbe', 'v2-PracticeReceipt' || lpad(n::text, 4, '0'), 10000, now(), 'Student ' || n);
    else perform public.submit_payment(v_user, v_order, 'telebirr', v_ref, case when n = 34 then 5000 else 10000 end, now(), 'Student ' || n); end if;
    update public.payment_checks set next_attempt_at = now() + interval '1 day' where state = 'queued';
    if n in (34, 35, 36) then
      update public.payment_checks set next_attempt_at = now() where order_id = v_order;
      select lease_token into v_lease from public.claim_payment_check() where order_id = v_order;
      perform public.settle_payment_check(v_order, v_lease, case when n = 36 then 'FT26360TEST1' else v_ref end, 'COMPLETED', case when n = 34 then 5000 else 10000 end, 'ETB', now(),
        'ABEBE PRACTICE', case when n = 35 then 'SOMEONE ELSE' else 'PRACTICE ACCOUNT' end, case when n = 36 then '1****6171' else '2519****0000' end, v_note);
    end if;
    if n <= 32 then
      perform set_config('request.jwt.claim.sub', '00000000-0000-4000-8000-0000000000a1', true);
      if n = 12 then perform public.reject_payment(v_order, 'No transfer with that number arrived.');
      else perform public.approve_payment(v_order, 10000); end if;
      if n = 20 then perform public.revoke_payment(v_order, 'Paid twice by mistake'); end if;
      perform set_config('request.jwt.claim.sub', '', true);
      update public.purchase_orders set created_at = now() - (34 - n) * interval '23 hours', submitted_at = now() - (34 - n) * interval '23 hours' + interval '9 minutes',
        paid_at = now() - (34 - n) * interval '23 hours' + interval '6 minutes', decided_at = now() - (34 - n) * interval '23 hours' + interval '3 hours' where id = v_order;
    end if;
  end loop;
end $$;
update public.purchase_orders set submitted_at = now() - interval '27 hours', created_at = now() - interval '27 hours 10 minutes', paid_at = now() - interval '27 hours 5 minutes' where transaction_reference = 'CLQ0000034';
select public.report_app_error('StateError', E'features/exams/presentation/exam_screen.dart:214\nfeatures/exams/domain/exam_session.dart:88', false, '1.0.0', 'android', 'c' || n) from generate_series(1, 14) n;
