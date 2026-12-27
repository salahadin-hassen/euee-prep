-- Students sign in with a phone number and a password (Decision 064). Nothing
-- is sent to the number. An account that has access works on one phone, and
-- only an administrator can release it to another.
--
-- Hosted Auth needs no new setting: each account gets a random address nobody
-- can write to, and the number is looked up here. So a number can be freed or
-- corrected without touching the account.
--
-- Additive: accounts made with an emailed code keep their rows, but do not
-- hold their number, so its owner can sign up with it.

alter table public.student_accounts
  add column name text check (char_length(name) between 2 and 60),
  add column login_phone text unique check (login_phone ~ '^\+251[79][0-9]{8}$'),
  -- Hash of the phone's own id; the id itself is never stored.
  add column device_hash text check (char_length(device_hash) between 16 and 128),
  add column device_bound_at timestamptz;

-- The address to show an administrator: null for the made-up ones.
create function public.student_email(p_user_id uuid)
returns text language sql stable security definer set search_path = public, auth as $$
  select u.email::text from users u where u.id = p_user_id and u.email not like '%@students.invalid';
$$;
revoke execute on function public.student_email(uuid) from public, anon, authenticated, service_role;

-- ── Called by the studio server only ───────────────────────────────────────
-- The sign-in address behind a number; null when nobody holds it.
create function public.student_login(p_phone text)
returns text language sql stable security definer set search_path = public, auth as $$
  select u.email::text from student_accounts s join users u on u.id = s.user_id
   where s.login_phone = p_phone and u.raw_app_meta_data ->> 'account_type' = 'student';
$$;

-- 'registered' | 'taken' | 'invalid'
create function public.register_student(p_user_id uuid, p_phone text, p_name text, p_device_hash text)
returns text language plpgsql security definer set search_path = public as $$
begin
  if p_phone !~ '^\+251[79][0-9]{8}$' or char_length(btrim(coalesce(p_name, ''))) not between 2 and 60 or p_device_hash is null then
    return 'invalid';
  end if;
  insert into student_accounts (user_id, phone, login_phone, name, device_hash, device_bound_at)
    values (p_user_id, p_phone, p_phone, btrim(p_name), p_device_hash, now())
    on conflict do nothing;
  return case when found then 'registered' else 'taken' end;
end;
$$;

-- After the right password: may this phone hold the account? An account with
-- access stays on its phone. Without access there is nothing to share, so the
-- account follows the student. 'ok' | 'other_phone' | 'not_found'
create function public.claim_student_phone(p_user_id uuid, p_device_hash text)
returns text language plpgsql security definer set search_path = public as $$
declare v_held text;
begin
  if p_device_hash is null then return 'other_phone'; end if;
  select device_hash into v_held from student_accounts where user_id = p_user_id for update;
  if not found then return 'not_found'; end if;
  if v_held = p_device_hash then return 'ok'; end if;
  if v_held is not null and public.has_entitlement(p_user_id, 'all_papers_lifetime') then return 'other_phone'; end if;
  update student_accounts set device_hash = p_device_hash, device_bound_at = now(), updated_at = now() where user_id = p_user_id;
  return 'ok';
end;
$$;

-- Asked on every request that needs a sign-in, so a phone that no longer
-- holds the account stops at once, whatever its session says.
create function public.is_student_phone(p_user_id uuid, p_device_hash text)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from student_accounts where user_id = p_user_id and device_hash = p_device_hash);
$$;

do $$
declare f text;
begin
  foreach f in array array['student_login(text)', 'register_student(uuid, text, text, text)', 'claim_student_phone(uuid, text)', 'is_student_phone(uuid, text)'] loop
    execute format('revoke execute on function public.%s from public, anon, authenticated', f);
    execute format('grant execute on function public.%s to service_role', f);
  end loop;
end $$;

-- ── Support, from the admin site ───────────────────────────────────────────
-- The next phone to sign in becomes the account's phone.
create function public.admin_release_phone(p_user_id uuid, p_reason text)
returns text language plpgsql security definer set search_path = public, auth as $$
declare v_reason text := left(btrim(coalesce(p_reason, '')), 300); v_held text;
begin
  perform public.require_payment_admin();
  if char_length(v_reason) < 3 then return 'reason_required'; end if;
  select device_hash into v_held from student_accounts where user_id = p_user_id for update;
  if not found then return 'not_found'; end if;
  if v_held is null then return 'no_phone'; end if;
  update student_accounts set device_hash = null, device_bound_at = null, updated_at = now() where user_id = p_user_id;
  delete from sessions where user_id = p_user_id;
  perform public.content_audit_write('student.phone_released', 'student_accounts', p_user_id::text, null, jsonb_build_object('reason', v_reason));
  return 'released';
end;
$$;

-- A new password for a student who forgot theirs, shown once to the
-- administrator and never stored readable. The phone rule still applies.
create function public.admin_reset_password(p_user_id uuid, p_reason text)
returns jsonb language plpgsql security definer set search_path = public, extensions, auth as $$
declare
  v_reason text := left(btrim(coalesce(p_reason, '')), 300);
  v_letters constant text := 'abcdefghjkmnpqrstuvwxyz23456789';
  v_bytes bytea; v_password text := '';
begin
  perform public.require_payment_admin();
  if char_length(v_reason) < 3 then return jsonb_build_object('result', 'reason_required'); end if;
  perform 1 from student_accounts where user_id = p_user_id and login_phone is not null for update;
  if not found then return jsonb_build_object('result', 'not_found'); end if;
  v_bytes := gen_random_bytes(20);
  for i in 0..9 loop
    v_password := v_password || substr(v_letters, 1 + (get_byte(v_bytes, i * 2) * 256 + get_byte(v_bytes, i * 2 + 1)) % 31, 1);
  end loop;
  update users set encrypted_password = crypt(v_password, gen_salt('bf', 10)), updated_at = now()
    where id = p_user_id and raw_app_meta_data ->> 'account_type' = 'student';
  if not found then return jsonb_build_object('result', 'not_found'); end if;
  delete from sessions where user_id = p_user_id;
  perform public.content_audit_write('student.password_reset', 'student_accounts', p_user_id::text, null, jsonb_build_object('reason', v_reason));
  return jsonb_build_object('result', 'reset', 'password', v_password);
end;
$$;

-- Corrects the number an account signs in with, or frees it (null) for its
-- real owner. An account with access must keep a number, or its buyer could
-- never sign in again.
create function public.admin_change_number(p_user_id uuid, p_phone text, p_reason text)
returns text language plpgsql security definer set search_path = public, auth as $$
declare v_reason text := left(btrim(coalesce(p_reason, '')), 300); v_old text;
begin
  perform public.require_payment_admin();
  if char_length(v_reason) < 3 then return 'reason_required'; end if;
  if p_phone is not null and p_phone !~ '^\+251[79][0-9]{8}$' then return 'invalid_number'; end if;
  select login_phone into v_old from student_accounts where user_id = p_user_id for update;
  if not found then return 'not_found'; end if;
  if v_old is null then return 'no_number'; end if;
  if v_old = p_phone then return 'unchanged'; end if;
  if p_phone is null and (public.has_entitlement(p_user_id, 'all_papers_lifetime')
      or exists (select 1 from purchase_orders where user_id = p_user_id and status in ('submitted', 'under_review'))) then
    return 'has_access';
  end if;
  begin
    update student_accounts set login_phone = p_phone, phone = coalesce(p_phone, phone), updated_at = now() where user_id = p_user_id;
  exception when unique_violation then return 'taken';
  end;
  if p_phone is null then delete from sessions where user_id = p_user_id; end if;
  perform public.content_audit_write(case when p_phone is null then 'student.number_freed' else 'student.number_changed' end,
    'student_accounts', p_user_id::text, null, jsonb_build_object('reason', v_reason));
  return case when p_phone is null then 'freed' else 'changed' end;
end;
$$;

do $$
declare f text;
begin
  foreach f in array array['admin_release_phone(uuid, text)', 'admin_reset_password(uuid, text)', 'admin_change_number(uuid, text, text)'] loop
    execute format('revoke execute on function public.%s from public, anon, service_role', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end $$;

-- ── The admin site shows the name, and never a made-up address ─────────────
create or replace function public.admin_order_json(o public.purchase_orders)
returns jsonb language sql stable security definer set search_path = public, auth as $$
  select jsonb_build_object(
    'id', o.id, 'reference', o.reference, 'status', o.status, 'user_id', o.user_id,
    'email', public.student_email(o.user_id), 'name', (select name from student_accounts where user_id = o.user_id), 'phone', (select phone from student_accounts where user_id = o.user_id),
    'amount_minor', o.amount_minor, 'currency', o.currency, 'method', o.payment_method,
    'transaction_reference', coalesce(o.receipt_id, o.transaction_reference), 'declared_amount_minor', o.declared_amount_minor,
    'paid_at', o.paid_at, 'payer_name', o.payer_name, 'submitted_at', o.submitted_at, 'created_at', o.created_at,
    'decided_at', o.decided_at, 'decided_by', case when o.decision_source = 'checker' then 'Automatic check' else (select email from users where id = o.decided_by) end,
    'rejection_reason', o.rejection_reason, 'admin_note', o.admin_note, 'revoked_at', o.revoked_at, 'revoke_reason', o.revoke_reason,
    'has_access', public.has_entitlement(o.user_id, o.product_id),
    'check', (select jsonb_build_object('state', c.state, 'outcome', c.outcome, 'reason', c.reason, 'attempts', c.attempts,
        'provider_reference', c.provider_reference, 'provider_status', c.provider_status, 'amount_minor', c.amount_minor, 'paid_at', c.paid_at,
        'payer_name', c.payer_name, 'receiver_name', c.receiver_name, 'receiver_account', c.receiver_account,
        'note_matches', c.note_matches, 'checked_at', c.checked_at)
      from payment_checks c where c.order_id = o.id));
$$;

create or replace function public.admin_payments(p_view text, p_search text default null, p_offset integer default 0)
returns jsonb language plpgsql stable security definer set search_path = public, auth as $$
declare
  v_statuses text[] := case p_view
    when 'waiting' then array['submitted', 'under_review'] when 'approved' then array['approved']
    when 'refunded' then array['revoked'] when 'rejected' then array['rejected']
    when 'unpaid' then array['awaiting_payment', 'cancelled']
    when 'all' then array['awaiting_payment', 'submitted', 'under_review', 'approved', 'rejected', 'cancelled', 'revoked'] end;
  v_q text := lower(btrim(coalesce(p_search, '')));
begin
  perform public.require_payment_admin();
  if v_statuses is null then raise exception 'unknown view' using errcode = '22023'; end if;
  return (
    with found as (
      select o as o, coalesce(o.submitted_at, o.created_at) as at from purchase_orders o
        left join student_accounts s on s.user_id = o.user_id
        left join payment_checks c on c.order_id = o.id
      where o.status = any (v_statuses)
        and (v_q = '' or position(v_q in lower(concat_ws(' ', o.reference, o.transaction_reference, c.provider_reference, public.student_email(o.user_id), s.name, s.phone, o.payer_name, c.payer_name))) > 0)
    ), page as (
      select o, at from found
        order by case when p_view = 'waiting' then at end asc, case when p_view <> 'waiting' then at end desc, (o).id
        limit 25 offset greatest(0, coalesce(p_offset, 0)))
    select jsonb_build_object('total', (select count(*) from found),
      'rows', coalesce((select jsonb_agg(public.admin_order_json(o) order by case when p_view = 'waiting' then at end asc, case when p_view <> 'waiting' then at end desc, (o).id) from page), '[]'::jsonb)));
end;
$$;

create or replace function public.admin_students(p_view text default 'all', p_search text default null, p_offset integer default 0)
returns jsonb language plpgsql stable security definer set search_path = public, auth as $$
declare v_q text := lower(btrim(coalesce(p_search, '')));
begin
  perform public.require_payment_admin();
  if p_view is null or p_view not in ('all', 'paid', 'given', 'none') then raise exception 'unknown view' using errcode = '22023'; end if;
  return (
    with found as (
      select s.user_id, public.student_email(s.user_id) as email, s.name, s.phone, u.created_at, u.last_sign_in_at,
             case when e.status = 'active' then case when e.source_order_id is null then 'given' else 'paid' end else 'none' end as access
        from student_accounts s join users u on u.id = s.user_id
        left join user_entitlements e on e.user_id = s.user_id and e.product_id = 'all_papers_lifetime'
       where v_q = '' or position(v_q in lower(concat_ws(' ', public.student_email(s.user_id), s.name, s.phone))) > 0
    ), chosen as (select * from found where p_view = 'all' or access = p_view),
    page as (select * from chosen order by created_at desc, user_id limit 25 offset greatest(0, coalesce(p_offset, 0)))
    select jsonb_build_object('total', (select count(*) from chosen),
      'rows', coalesce((select jsonb_agg(to_jsonb(page) order by created_at desc, user_id) from page), '[]'::jsonb)));
end;
$$;

create or replace function public.admin_student(p_user_id uuid)
returns jsonb language plpgsql stable security definer set search_path = public, auth as $$
begin
  perform public.require_payment_admin();
  return (select jsonb_build_object('user_id', s.user_id, 'email', public.student_email(s.user_id), 'name', s.name, 'phone', s.phone,
      'signs_in_by_phone', s.login_phone is not null, 'phone_bound_at', case when s.device_hash is not null then s.device_bound_at end, 'created_at', u.created_at, 'last_sign_in_at', u.last_sign_in_at,
      'access', (select jsonb_build_object('status', e.status, 'granted_at', e.granted_at, 'source_order_id', e.source_order_id, 'grant_reason', e.grant_reason,
          'granted_by', (select email from users where id = e.granted_by), 'revoked_at', e.revoked_at, 'revoke_reason', e.revoke_reason)
        from user_entitlements e where e.user_id = s.user_id and e.product_id = 'all_papers_lifetime'),
      'orders', (select coalesce(jsonb_agg(public.admin_order_json(o) order by o.created_at desc), '[]'::jsonb) from purchase_orders o where o.user_id = s.user_id))
    from student_accounts s join users u on u.id = s.user_id where s.user_id = p_user_id);
end;
$$;
