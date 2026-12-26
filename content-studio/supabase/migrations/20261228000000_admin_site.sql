-- The admin site (admin/, docs/admin-site.md, Decision 056).
--
-- The site holds no database key. It signs the administrator in, and every
-- screen and button calls one of the functions below as that person. So the
-- rules live here:
--
--   * Anything about money, students or access needs a second sign-in step
--     (Supabase MFA, "aal2"). A stolen password alone reads and changes
--     nothing, on the site or straight against the API.
--   * content_hidden: papers and notes taken off sale without deleting them.
--   * user_entitlements.grant_reason: access given for free, and why.
--   * app_errors: crashes the student app reports. No text from the app, no
--     student, no device id; only where in our code it broke.

-- ── The second step ────────────────────────────────────────────────────────
create function public.is_verified_admin()
returns boolean language sql stable security definer set search_path = public as $$
  select public.is_admin_or_owner() and coalesce(auth.jwt() ->> 'aal', '') = 'aal2';
$$;
revoke execute on function public.is_verified_admin() from public, anon;
grant execute on function public.is_verified_admin() to authenticated;

-- Used by every payment function (20261223000000) and every one below.
create or replace function public.require_payment_admin()
returns uuid language plpgsql stable security definer set search_path = public as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null or not public.is_admin_or_owner() then
    raise exception 'only an administrator can do this' using errcode = '42501';
  end if;
  if not public.is_verified_admin() then
    raise exception 'second sign-in step required' using errcode = '42501';
  end if;
  return v_uid;
end;
$$;

-- Restrictive: added on top of the existing policies, never instead of them.
create policy "second step" on public.products as restrictive for all to authenticated
  using (public.is_verified_admin()) with check (public.is_verified_admin());
create policy "second step" on public.payment_methods as restrictive for all to authenticated
  using (public.is_verified_admin()) with check (public.is_verified_admin());
create policy "second step" on public.payment_checker_settings as restrictive for all to authenticated
  using (public.is_verified_admin()) with check (public.is_verified_admin());
create policy "second step" on public.payment_checker_state as restrictive for all to authenticated
  using (public.is_verified_admin());
create policy "second step" on public.payment_checks as restrictive for all to authenticated
  using (public.is_verified_admin());
create policy "second step" on public.settled_transfers as restrictive for all to authenticated
  using (public.is_verified_admin());
create policy "second step" on public.paper_access_tiers as restrictive for all to authenticated
  using (public.is_verified_admin()) with check (public.is_verified_admin());
create policy "second step" on public.note_packs as restrictive for all to authenticated
  using (public.is_verified_admin()) with check (public.is_verified_admin());
create policy "second step" on public.content_audit_log as restrictive for all to authenticated
  using (public.is_verified_admin());
create policy "own rows, or second step" on public.purchase_orders as restrictive for all to authenticated
  using (user_id = (select auth.uid()) or public.is_verified_admin());
create policy "own rows, or second step" on public.student_accounts as restrictive for all to authenticated
  using (user_id = (select auth.uid()) or public.is_verified_admin());
create policy "own rows, or second step" on public.user_entitlements as restrictive for all to authenticated
  using (user_id = (select auth.uid()) or public.is_verified_admin());

-- A signed-in person changing staff roles needs it too. (The SQL editor has no
-- signed-in person and still works; the service key is refused elsewhere.)
create function public.guard_profile_role_second_step()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is not null and new.role is distinct from old.role and not public.is_verified_admin() then
    raise exception 'second sign-in step required' using errcode = '42501';
  end if;
  return new;
end;
$$;
revoke execute on function public.guard_profile_role_second_step() from public, anon, authenticated, service_role;
create trigger guard_profile_role_second_step before update on public.profiles
  for each row execute function public.guard_profile_role_second_step();

-- ── Hidden papers and notes ────────────────────────────────────────────────
-- content_id is a pack_id, or "notes-<subject>". The student server leaves it
-- out of the list and refuses the download. Phones that have it keep it.
create table public.content_hidden (
  content_id text primary key check (content_id ~ '^[a-z0-9][a-z0-9_-]{0,119}$'),
  reason text not null check (char_length(btrim(reason)) between 3 and 300),
  hidden_at timestamptz not null default now()
);
alter table public.content_hidden enable row level security;
revoke all on public.content_hidden from public, anon, authenticated, service_role;
grant select on public.content_hidden to service_role;

create function public.admin_set_hidden(p_content_id text, p_hidden boolean, p_reason text default null)
returns text language plpgsql security definer set search_path = public as $$
begin
  perform public.require_payment_admin();
  if not exists (select 1 from published_papers where pack_id = p_content_id)
     and not exists (select 1 from note_packs where 'notes-' || subject_slug = p_content_id) then
    return 'not_found';
  end if;
  if p_hidden then
    if char_length(btrim(coalesce(p_reason, ''))) < 3 then return 'reason_required'; end if;
    insert into content_hidden (content_id, reason) values (p_content_id, left(btrim(p_reason), 300)) on conflict do nothing;
    if not found then return 'unchanged'; end if;
  else
    delete from content_hidden where content_id = p_content_id;
    if not found then return 'unchanged'; end if;
  end if;
  perform public.content_audit_write(case when p_hidden then 'content.hidden' else 'content.shown' end, 'content_hidden', p_content_id,
    null, case when p_hidden then jsonb_build_object('reason', left(btrim(p_reason), 300)) end);
  return case when p_hidden then 'hidden' else 'shown' end;
end;
$$;

-- ── Access without a payment ───────────────────────────────────────────────
alter table public.user_entitlements add column grant_reason text;

-- Gives access for free, or takes back access that was given for free. Access
-- that was paid for ends only through revoke_payment, which records the refund.
create function public.admin_set_access(p_user_id uuid, p_give boolean, p_reason text)
returns text language plpgsql security definer set search_path = public as $$
declare
  v_admin uuid := public.require_payment_admin();
  v_product constant text := 'all_papers_lifetime';
  v_reason text := left(btrim(coalesce(p_reason, '')), 300);
  v_changed integer;
begin
  if char_length(v_reason) < 3 then return 'reason_required'; end if;
  if p_user_id = v_admin then return 'own_account'; end if;
  perform 1 from student_accounts where user_id = p_user_id for update;
  if not found then return 'not_found'; end if;
  if p_give then
    insert into user_entitlements (user_id, product_id, status, source_order_id, granted_at, granted_by, grant_reason)
      values (p_user_id, v_product, 'active', null, now(), v_admin, v_reason)
      on conflict (user_id, product_id) do update
        set status = 'active', source_order_id = null, granted_at = now(), granted_by = v_admin, grant_reason = v_reason,
            revoked_at = null, revoke_reason = null
        where user_entitlements.status <> 'active';
    get diagnostics v_changed = row_count;
    if v_changed = 0 then return 'already_has_access'; end if;
    perform public.content_audit_write('access.given_free', 'student_accounts', p_user_id::text, null, jsonb_build_object('reason', v_reason));
    return 'given';
  end if;
  if exists (select 1 from purchase_orders where user_id = p_user_id and product_id = v_product and status = 'approved') then
    return 'paid_order';
  end if;
  update user_entitlements set status = 'revoked', revoked_at = now(), revoke_reason = v_reason
    where user_id = p_user_id and product_id = v_product and status = 'active';
  get diagnostics v_changed = row_count;
  return case when v_changed = 0 then 'no_access' else 'removed' end;
end;
$$;

-- ── App errors ─────────────────────────────────────────────────────────────
create table public.app_errors (
  fingerprint text primary key check (fingerprint ~ '^[0-9a-f]{32}$'),
  kind text not null check (char_length(kind) <= 80),
  place text not null check (char_length(place) <= 600),
  fatal boolean not null default false,
  app_version text not null,
  os text not null,
  first_seen timestamptz not null default now(),
  last_seen timestamptz not null default now(),
  times bigint not null default 1,
  -- Marked fixed in this version. Seen again in another version, it reopens.
  fixed_in text,
  fixed_at timestamptz
);
create table public.app_error_days (
  fingerprint text not null references public.app_errors(fingerprint) on delete cascade,
  day date not null,
  times bigint not null default 1,
  primary key (fingerprint, day)
);
alter table public.app_errors enable row level security;
alter table public.app_error_days enable row level security;
revoke all on public.app_errors, public.app_error_days from public, anon, authenticated, service_role;

-- Called by the student server. Bounded twice, because anyone can send
-- reports: per network, and in how many different errors are kept.
create function public.report_app_error(p_kind text, p_place text, p_fatal boolean, p_app_version text, p_os text, p_client_hash text)
returns text language plpgsql security definer set search_path = public as $$
declare
  v_print text := md5(coalesce(p_kind, '') || E'\n' || coalesce(p_place, ''));
begin
  if coalesce(p_client_hash, '') = '' or coalesce(p_kind, '') = '' or p_place is null
     or coalesce(p_app_version, '') !~ '^[0-9]{1,4}\.[0-9]{1,4}\.[0-9]{1,4}$' or coalesce(p_os, '') !~ '^[a-zA-Z0-9 ._-]{1,40}$' then
    return 'invalid';
  end if;
  if not public.rate_limit_take('app_error', p_client_hash, 30, 3600) then return 'limited'; end if;
  perform pg_advisory_xact_lock(hashtext('app_errors'));
  if not exists (select 1 from app_errors where fingerprint = v_print)
     and (select count(*) from app_errors) >= 500 then
    return 'full';
  end if;
  insert into app_errors as e (fingerprint, kind, place, fatal, app_version, os)
    values (v_print, left(p_kind, 80), left(p_place, 600), coalesce(p_fatal, false), p_app_version, p_os)
    on conflict (fingerprint) do update set
      times = e.times + 1, last_seen = now(), app_version = excluded.app_version, os = excluded.os, fatal = e.fatal or excluded.fatal,
      fixed_at = case when e.fixed_in is distinct from excluded.app_version then null else e.fixed_at end,
      fixed_in = case when e.fixed_in is distinct from excluded.app_version then null else e.fixed_in end;
  insert into app_error_days as d (fingerprint, day) values (v_print, (now() at time zone 'Africa/Addis_Ababa')::date)
    on conflict (fingerprint, day) do update set times = d.times + 1;
  return 'recorded';
end;
$$;

create function public.admin_mark_error_fixed(p_fingerprint text)
returns text language plpgsql security definer set search_path = public as $$
begin
  perform public.require_payment_admin();
  update app_errors set fixed_at = now(), fixed_in = app_version where fingerprint = p_fingerprint and fixed_at is null;
  return case when found then 'fixed' else 'unchanged' end;
end;
$$;

-- ── Reading ────────────────────────────────────────────────────────────────
-- Days are Ethiopian days.
create function public.admin_home()
returns jsonb language plpgsql stable security definer set search_path = public, auth as $$
declare
  v_today date := (now() at time zone 'Africa/Addis_Ababa')::date;
begin
  perform public.require_payment_admin();
  return jsonb_build_object(
    'generated_at', now(),
    'payments', (select jsonb_build_object(
        'waiting', count(*) filter (where status in ('submitted', 'under_review')),
        'oldest_waiting_at', min(submitted_at) filter (where status in ('submitted', 'under_review')),
        'checking', (select count(*) from payment_checks c join purchase_orders x on x.id = c.order_id where c.state <> 'done' and x.status = 'submitted'),
        'sold_total', count(*) filter (where status = 'approved'),
        'earned_total', coalesce(sum(verified_amount_minor) filter (where status = 'approved'), 0),
        'sold_30d', count(*) filter (where decided_at >= now() - interval '30 days' and status in ('approved', 'revoked')),
        'earned_30d', coalesce(sum(verified_amount_minor) filter (where decided_at >= now() - interval '30 days' and status in ('approved', 'revoked')), 0),
        'refunded_30d', coalesce(sum(verified_amount_minor) filter (where status = 'revoked' and revoked_at >= now() - interval '30 days'), 0),
        'automatic_30d', count(*) filter (where decision_source = 'checker' and decided_at >= now() - interval '30 days'))
      from purchase_orders),
    'students', jsonb_build_object(
        'total', (select count(*) from student_accounts),
        'new_7d', (select count(*) from student_accounts s join users u on u.id = s.user_id where u.created_at >= now() - interval '7 days'),
        'with_access', (select count(*) from user_entitlements where status = 'active'),
        'free_access', (select count(*) from user_entitlements where status = 'active' and source_order_id is null)),
    'content', jsonb_build_object(
        'papers', (select count(distinct pack_id) from published_papers),
        'free_papers', (select count(distinct p.pack_id) from published_papers p join paper_access_tiers t on t.pack_id = p.pack_id and t.tier = 'trial'),
        'notes', (select count(distinct subject_slug) from note_packs),
        'hidden', (select count(*) from content_hidden)),
    'downloads', (select jsonb_build_object('allowed_24h', count(*) filter (where allowed), 'refused_24h', count(*) filter (where not allowed))
        from download_events where at >= now() - interval '24 hours'),
    'errors', jsonb_build_object(
        'open', (select count(*) from app_errors where fixed_at is null),
        'open_fatal', (select count(*) from app_errors where fixed_at is null and fatal),
        'times_today', (select coalesce(sum(times), 0) from app_error_days where day = v_today)),
    'checker', (select jsonb_build_object('mode', s.mode, 'last_seen_at', st.last_seen_at, 'daily_limit', s.daily_limit,
        'automatic_24h', (select count(*) from purchase_orders where decision_source = 'checker' and decided_at > now() - interval '24 hours'))
        from payment_checker_settings s, payment_checker_state st),
    'selling', jsonb_build_object(
        'price_minor', (select price_minor from products where id = 'all_papers_lifetime' and active),
        'currency', (select currency from products where id = 'all_papers_lifetime'),
        'methods', (select count(*) from payment_methods where enabled)),
    'security_7d', (select jsonb_build_object(
        'price', count(*) filter (where action = 'products.update'),
        'accounts', count(*) filter (where action = 'payment_methods.update'),
        'roles', count(*) filter (where action = 'profile.role_changed'))
        from content_audit_log where at >= now() - interval '7 days'),
    'days', (select jsonb_agg(jsonb_build_object('day', d.day,
          'earned', coalesce((select sum(o.verified_amount_minor) from purchase_orders o
             where o.status in ('approved', 'revoked') and (o.decided_at at time zone 'Africa/Addis_Ababa')::date = d.day), 0),
          'students', (select count(*) from student_accounts s join users u on u.id = s.user_id
             where (u.created_at at time zone 'Africa/Addis_Ababa')::date = d.day),
          'downloads', (select count(*) from download_events e where e.allowed and e.at >= now() - interval '31 days'
             and (e.at at time zone 'Africa/Addis_Ababa')::date = d.day)) order by d.day)
        from (select (v_today - n)::date as day from generate_series(0, 29) n) d));
end;
$$;

-- What the list and the detail page both show about one order.
create function public.admin_order_json(o public.purchase_orders)
returns jsonb language sql stable security definer set search_path = public, auth as $$
  select jsonb_build_object(
    'id', o.id, 'reference', o.reference, 'status', o.status, 'user_id', o.user_id,
    'email', (select email from users where id = o.user_id), 'phone', (select phone from student_accounts where user_id = o.user_id),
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

create function public.admin_payments(p_view text, p_search text default null, p_offset integer default 0)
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
        left join users u on u.id = o.user_id
        left join student_accounts s on s.user_id = o.user_id
        left join payment_checks c on c.order_id = o.id
      where o.status = any (v_statuses)
        and (v_q = '' or position(v_q in lower(concat_ws(' ', o.reference, o.transaction_reference, c.provider_reference, u.email, s.phone, o.payer_name, c.payer_name))) > 0)
    ), page as (
      select o, at from found
        order by case when p_view = 'waiting' then at end asc, case when p_view <> 'waiting' then at end desc, (o).id
        limit 25 offset greatest(0, coalesce(p_offset, 0)))
    select jsonb_build_object('total', (select count(*) from found),
      'rows', coalesce((select jsonb_agg(public.admin_order_json(o) order by case when p_view = 'waiting' then at end asc, case when p_view <> 'waiting' then at end desc, (o).id) from page), '[]'::jsonb)));
end;
$$;

create function public.admin_payment(p_order_id uuid)
returns jsonb language plpgsql stable security definer set search_path = public, auth as $$
declare v_order purchase_orders%rowtype;
begin
  perform public.require_payment_admin();
  select * into v_order from purchase_orders where id = p_order_id;
  if not found then return null; end if;
  return public.admin_order_json(v_order) || jsonb_build_object(
    'other_orders', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'reference', x.reference, 'status', x.status, 'created_at', x.created_at) order by x.created_at desc), '[]'::jsonb)
      from purchase_orders x where x.user_id = v_order.user_id and x.id <> v_order.id),
    -- The same transfer on any other order, whoever made it.
    'same_transfer', (select coalesce(jsonb_agg(jsonb_build_object('id', x.id, 'reference', x.reference, 'status', x.status, 'same_student', x.user_id = v_order.user_id)), '[]'::jsonb)
      from purchase_orders x left join payment_checks xc on xc.order_id = x.id
      where x.id <> v_order.id and x.payment_method = v_order.payment_method
        and (x.transaction_reference = v_order.transaction_reference
          or xc.provider_reference = (select c.provider_reference from payment_checks c where c.order_id = v_order.id)
          or x.id = (select t.order_id from settled_transfers t join payment_checks c on c.order_id = v_order.id
                       where t.method = v_order.payment_method and t.provider_reference = c.provider_reference))),
    'history', (select coalesce(jsonb_agg(jsonb_build_object('at', l.at, 'action', l.action, 'actor', (select email from users where id = l.actor_id), 'after', l.after) order by l.at, l.id), '[]'::jsonb)
      from content_audit_log l where l.entity_key = v_order.reference and l.entity in ('purchase_orders', 'payment_checks')));
end;
$$;

create function public.admin_students(p_view text default 'all', p_search text default null, p_offset integer default 0)
returns jsonb language plpgsql stable security definer set search_path = public, auth as $$
declare v_q text := lower(btrim(coalesce(p_search, '')));
begin
  perform public.require_payment_admin();
  if p_view is null or p_view not in ('all', 'paid', 'given', 'none') then raise exception 'unknown view' using errcode = '22023'; end if;
  return (
    with found as (
      select s.user_id, u.email::text, s.phone, u.created_at, u.last_sign_in_at,
             case when e.status = 'active' then case when e.source_order_id is null then 'given' else 'paid' end else 'none' end as access
        from student_accounts s join users u on u.id = s.user_id
        left join user_entitlements e on e.user_id = s.user_id and e.product_id = 'all_papers_lifetime'
       where v_q = '' or position(v_q in lower(concat_ws(' ', u.email, s.phone))) > 0
    ), chosen as (select * from found where p_view = 'all' or access = p_view),
    page as (select * from chosen order by created_at desc, user_id limit 25 offset greatest(0, coalesce(p_offset, 0)))
    select jsonb_build_object('total', (select count(*) from chosen),
      'rows', coalesce((select jsonb_agg(to_jsonb(page) order by created_at desc, user_id) from page), '[]'::jsonb)));
end;
$$;

create function public.admin_student(p_user_id uuid)
returns jsonb language plpgsql stable security definer set search_path = public, auth as $$
begin
  perform public.require_payment_admin();
  return (select jsonb_build_object('user_id', s.user_id, 'email', u.email, 'phone', s.phone, 'created_at', u.created_at, 'last_sign_in_at', u.last_sign_in_at,
      'access', (select jsonb_build_object('status', e.status, 'granted_at', e.granted_at, 'source_order_id', e.source_order_id, 'grant_reason', e.grant_reason,
          'granted_by', (select email from users where id = e.granted_by), 'revoked_at', e.revoked_at, 'revoke_reason', e.revoke_reason)
        from user_entitlements e where e.user_id = s.user_id and e.product_id = 'all_papers_lifetime'),
      'orders', (select coalesce(jsonb_agg(public.admin_order_json(o) order by o.created_at desc), '[]'::jsonb) from purchase_orders o where o.user_id = s.user_id))
    from student_accounts s join users u on u.id = s.user_id where s.user_id = p_user_id);
end;
$$;

-- Newest version of each paper and of each subject's notes.
create function public.admin_content()
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  perform public.require_payment_admin();
  return (
    with d as (select pack_id, count(*) filter (where at >= now() - interval '30 days') as last_30d, count(*) as total
                 from download_events where allowed group by pack_id)
    select jsonb_build_object(
      'papers', coalesce((select jsonb_agg(jsonb_build_object('id', p.pack_id, 'title', p.title, 'subject', p.subject_title, 'stream', p.stream, 'year', p.year,
            'questions', p.question_count, 'version', p.pack_version, 'size_bytes', p.size_bytes, 'published_at', p.published_at,
            'free', exists (select 1 from paper_access_tiers t where t.pack_id = p.pack_id and t.tier = 'trial'),
            'hidden', (select h.reason from content_hidden h where h.content_id = p.pack_id),
            'downloads_30d', coalesce(d.last_30d, 0), 'downloads', coalesce(d.total, 0)) order by p.year desc, p.subject_title, p.stream)
          from (select distinct on (pack_id) * from published_papers order by pack_id, string_to_array(pack_version, '.')::int[] desc) p
          left join d on d.pack_id = p.pack_id), '[]'::jsonb),
      'notes', coalesce((select jsonb_agg(jsonb_build_object('id', 'notes-' || n.subject_slug, 'subject', n.subject_slug, 'version', n.version,
            'units', n.unit_count, 'size_bytes', n.size_bytes, 'published_at', n.published_at,
            'hidden', (select h.reason from content_hidden h where h.content_id = 'notes-' || n.subject_slug),
            'downloads_30d', coalesce(d.last_30d, 0), 'downloads', coalesce(d.total, 0)) order by n.subject_slug)
          from (select distinct on (subject_slug) * from note_packs order by subject_slug, string_to_array(version, '.')::int[] desc) n
          left join d on d.pack_id = 'notes-' || n.subject_slug), '[]'::jsonb)));
end;
$$;

create function public.admin_health()
returns jsonb language plpgsql stable security definer set search_path = public as $$
begin
  perform public.require_payment_admin();
  return jsonb_build_object(
    'errors', (select coalesce(jsonb_agg(to_jsonb(e) order by e.fixed_at is not null, e.last_seen desc), '[]'::jsonb)
      from (select * from app_errors order by fixed_at is not null, last_seen desc limit 50) e),
    'refused_7d', (select coalesce(jsonb_object_agg(reason, n), '{}'::jsonb)
      from (select coalesce(reason, 'unknown') as reason, count(*) n from download_events where not allowed and at >= now() - interval '7 days' group by 1) r),
    'check_reasons_30d', (select coalesce(jsonb_object_agg(reason, n), '{}'::jsonb)
      from (select reason, count(*) n from payment_checks where outcome = 'needs_review' and reason <> 'taken_by_admin' and checked_at >= now() - interval '30 days' group by 1) r),
    'database_bytes', pg_database_size(current_database()));
end;
$$;

create function public.admin_history(p_search text default null, p_offset integer default 0)
returns jsonb language plpgsql stable security definer set search_path = public, auth as $$
declare v_q text := lower(btrim(coalesce(p_search, '')));
begin
  perform public.require_payment_admin();
  return (
    with found as (
      select l.id, l.at, l.action, l.entity_key, l.before, l.after, l.db_role, u.email::text as actor
        from content_audit_log l left join users u on u.id = l.actor_id
       where v_q = '' or position(v_q in lower(concat_ws(' ', l.action, l.entity_key, u.email))) > 0
    ), page as (select * from found order by id desc limit 50 offset greatest(0, coalesce(p_offset, 0)))
    select jsonb_build_object('total', (select count(*) from found),
      'rows', coalesce((select jsonb_agg(to_jsonb(page) order by id desc) from page), '[]'::jsonb)));
end;
$$;

create function public.admin_settings()
returns jsonb language plpgsql stable security definer set search_path = public, auth as $$
begin
  perform public.require_payment_admin();
  return jsonb_build_object(
    'product', (select to_jsonb(p) from products p where id = 'all_papers_lifetime'),
    'methods', (select jsonb_agg(to_jsonb(m) order by m.sort_order) from payment_methods m),
    'checker', (select to_jsonb(s) || jsonb_build_object('last_seen_at', (select last_seen_at from payment_checker_state)) from payment_checker_settings s),
    'admins', (select jsonb_agg(jsonb_build_object('email', u.email, 'role', p.role, 'last_sign_in_at', u.last_sign_in_at) order by p.role desc, u.email)
      from profiles p join users u on u.id = p.id where p.role in ('owner', 'admin')));
end;
$$;

-- ── Settings and prices ────────────────────────────────────────────────────
-- Each change is logged by the tables' own audit triggers.
create function public.admin_save_price(p_price_minor bigint)
returns text language plpgsql security definer set search_path = public as $$
begin
  perform public.require_payment_admin();
  if p_price_minor is null or p_price_minor not between 100 and 10000000 then return 'invalid_price'; end if;
  update products set price_minor = p_price_minor, currency = 'ETB' where id = 'all_papers_lifetime'
    and (price_minor, currency) is distinct from (p_price_minor, 'ETB');
  return case when found then 'saved' else 'unchanged' end;
end;
$$;

create function public.admin_save_method(p_id text, p_account_name text, p_account_number text, p_instructions text, p_enabled boolean)
returns text language plpgsql security definer set search_path = public as $$
declare
  v_name text := nullif(btrim(coalesce(p_account_name, '')), '');
  v_number text := nullif(regexp_replace(coalesce(p_account_number, ''), '[\s-]', '', 'g'), '');
begin
  perform public.require_payment_admin();
  if p_enabled is null then return 'invalid'; end if;
  if p_enabled and (v_name is null or v_number is null) then return 'incomplete'; end if;
  if v_number is not null and (case p_id when 'telebirr' then v_number !~ '^(\+?251|0)[79][0-9]{8}$' when 'cbe' then v_number !~ '^[0-9]{13}$' else true end) then
    return 'invalid_number';
  end if;
  update payment_methods set account_name = v_name, account_number = v_number,
         instructions = nullif(left(btrim(coalesce(p_instructions, '')), 600), ''), enabled = p_enabled, updated_at = now()
    where id = p_id;
  return case when found then 'saved' else 'not_found' end;
end;
$$;

create function public.admin_save_checker(p_mode text, p_daily_limit integer, p_require_note boolean)
returns text language plpgsql security definer set search_path = public as $$
begin
  perform public.require_payment_admin();
  if p_mode is null or p_mode not in ('off', 'shadow', 'on') or p_daily_limit is null or p_daily_limit not between 1 and 1000 or p_require_note is null then
    return 'invalid';
  end if;
  update payment_checker_settings set mode = p_mode, daily_limit = p_daily_limit, require_order_note = p_require_note, updated_at = now();
  return 'saved';
end;
$$;

create function public.admin_set_free(p_pack_id text, p_free boolean)
returns text language plpgsql security definer set search_path = public as $$
begin
  perform public.require_payment_admin();
  if p_free is null then return 'invalid'; end if;
  if not exists (select 1 from published_papers where pack_id = p_pack_id) then return 'not_found'; end if;
  if (public.paper_tier(p_pack_id) = 'trial') = p_free then return 'unchanged'; end if;
  insert into paper_access_tiers (pack_id, tier) values (p_pack_id, case when p_free then 'trial' else 'paid' end)
    on conflict (pack_id) do update set tier = excluded.tier, updated_at = now();
  return case when p_free then 'free' else 'paid' end;
end;
$$;

-- Every sale and refund decided between two Ethiopian days, for bookkeeping.
create function public.admin_payments_export(p_from date, p_to date)
returns jsonb language plpgsql stable security definer set search_path = public, auth as $$
begin
  perform public.require_payment_admin();
  if p_from is null or p_to is null or p_to < p_from or p_to - p_from > 366 then raise exception 'invalid dates' using errcode = '22023'; end if;
  return (select coalesce(jsonb_agg(public.admin_order_json(o) order by o.decided_at), '[]'::jsonb) from purchase_orders o
    where o.status in ('approved', 'revoked')
      and ((o.decided_at at time zone 'Africa/Addis_Ababa')::date between p_from and p_to
        or (o.revoked_at at time zone 'Africa/Addis_Ababa')::date between p_from and p_to));
end;
$$;

-- ── Who may call what ──────────────────────────────────────────────────────
do $$
declare f regprocedure;
begin
  for f in select p.oid::regprocedure from pg_proc p join pg_namespace n on n.oid = p.pronamespace
            where n.nspname = 'public' and p.proname in ('admin_set_hidden', 'admin_set_access', 'admin_mark_error_fixed', 'admin_home',
              'admin_payments', 'admin_payment', 'admin_students', 'admin_student', 'admin_content', 'admin_health', 'admin_history', 'admin_settings',
              'admin_save_price', 'admin_save_method', 'admin_save_checker', 'admin_set_free', 'admin_payments_export')
  loop
    execute format('revoke execute on function %s from public, anon, service_role', f);
    execute format('grant execute on function %s to authenticated', f);
  end loop;
end $$;
-- Internal: it checks nobody itself.
revoke execute on function public.admin_order_json(public.purchase_orders) from public, anon, authenticated, service_role;
revoke execute on function public.report_app_error(text, text, boolean, text, text, text) from public, anon, authenticated;
grant execute on function public.report_app_error(text, text, boolean, text, text, text) to service_role;
