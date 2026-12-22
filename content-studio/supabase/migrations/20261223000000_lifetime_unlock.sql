-- Freemium access with a one-time lifetime unlock (docs/access-control.md).
--
--   * paper_access_tiers: which papers are free ("trial"); every other paper is
--     "paid". A paper with no row is paid, so a mistake locks rather than leaks.
--   * products: the one product, all_papers_lifetime. Price and currency are
--     NULL until the founder decides them; no order can be created until then.
--   * payment_methods: Telebirr and CBE, disabled and without account details
--     until the founder enters them.
--   * purchase_orders: manual-transfer orders. The student reports a transfer;
--     only an administrator approves it, after checking the real account.
--   * user_entitlements: one row per (user, product). Granted and revoked only
--     by approve_payment / revoke_payment, never by a client.
--   * Student accounts: created by the studio server with
--     app_metadata.account_type = 'student'. They get no studio profile, so they
--     can never become reviewers.
--   * rate_limit_events: a small generic limiter for the account endpoints.
--
-- Nothing reads these tables until PAPER_ACCESS_MODE=tiered is set on Vercel,
-- so applying this migration alone does not change what students see.
-- Depends on 20261222000002 (content_audit_write) and 20261222000003.

-- ── Paper access tiers ─────────────────────────────────────────────────────
create table public.paper_access_tiers (
  pack_id text primary key,
  tier text not null check (tier in ('trial', 'paid')),
  note text,
  updated_at timestamptz not null default now()
);

alter table public.paper_access_tiers enable row level security;
revoke all on public.paper_access_tiers from public, anon, authenticated, service_role;
grant select on public.paper_access_tiers to authenticated, service_role;
create policy "admins read paper tiers" on public.paper_access_tiers
  for select to authenticated using (public.is_admin_or_owner());
create policy "admins change paper tiers" on public.paper_access_tiers
  for all to authenticated using (public.is_admin_or_owner()) with check (public.is_admin_or_owner());
grant insert, update, delete on public.paper_access_tiers to authenticated;

-- 'trial' only when explicitly listed; anything else is 'paid'.
create or replace function public.paper_tier(p_pack_id text)
returns text language sql stable security definer set search_path = public as $$
  select coalesce((select tier from paper_access_tiers where pack_id = p_pack_id), 'paid');
$$;
revoke execute on function public.paper_tier(text) from public, anon, authenticated;
grant execute on function public.paper_tier(text) to service_role;

-- ── Product and payment methods (manual transfer) ──────────────────────────
-- Payment is a manual Telebirr or CBE transfer that an administrator checks
-- against the real account records. There is no gateway and no webhook.
create table public.products (
  id text primary key check (id ~ '^[a-z0-9_]+$'),
  title text not null,
  active boolean not null default true,
  -- Smallest currency unit (e.g. santim). NULL = not for sale yet.
  price_minor bigint check (price_minor is null or price_minor > 0),
  currency text check (currency is null or currency ~ '^[A-Z]{3}$'),
  constraint products_price_pair check ((price_minor is null) = (currency is null))
);
insert into public.products (id, title) values ('all_papers_lifetime', 'All papers, lifetime access')
  on conflict (id) do nothing;

-- Where students send money. Seeded disabled with no account details: the
-- founder fills them in. A method cannot be enabled without them.
create table public.payment_methods (
  id text primary key check (id ~ '^[a-z0-9_]+$'),
  display_name text not null,
  account_name text check (account_name is null or char_length(btrim(account_name)) between 2 and 120),
  account_number text check (account_number is null or char_length(btrim(account_number)) between 4 and 40),
  instructions text check (instructions is null or char_length(instructions) <= 600),
  enabled boolean not null default false,
  sort_order integer not null default 0,
  updated_at timestamptz not null default now(),
  constraint payment_methods_complete check (not enabled or (account_name is not null and account_number is not null))
);
insert into public.payment_methods (id, display_name, sort_order) values
  ('telebirr', 'Telebirr', 1),
  ('cbe', 'Commercial Bank of Ethiopia (CBE)', 2)
  on conflict (id) do nothing;

alter table public.products enable row level security;
alter table public.payment_methods enable row level security;
revoke all on public.products, public.payment_methods from public, anon, authenticated, service_role;
grant select on public.products, public.payment_methods to service_role;
-- Admins set the price and payment details from the studio (audited below).
grant select, update on public.products, public.payment_methods to authenticated;
create policy "admins read products" on public.products for select to authenticated using (public.is_admin_or_owner());
create policy "admins change products" on public.products for update to authenticated
  using (public.is_admin_or_owner()) with check (public.is_admin_or_owner());
create policy "admins read payment methods" on public.payment_methods for select to authenticated using (public.is_admin_or_owner());
create policy "admins change payment methods" on public.payment_methods for update to authenticated
  using (public.is_admin_or_owner()) with check (public.is_admin_or_owner());

-- ── Orders and entitlements ────────────────────────────────────────────────
--   awaiting_payment → submitted → under_review → approved → revoked
--          │               └──────────┴─────────→ rejected
--          └→ cancelled
-- Only an administrator moves an order past `submitted`. Submitting never
-- grants anything.
create table public.purchase_orders (
  id uuid primary key default gen_random_uuid(),
  -- What the student quotes in the transfer note: EUEE-XXXXXXXX.
  reference text not null unique check (reference ~ '^EUEE-[23456789ABCDEFGHJKMNPQRSTUVWXYZ]{8}$'),
  user_id uuid not null references auth.users(id),
  product_id text not null references public.products(id),
  -- Expected payment, copied from products when the order is made.
  amount_minor bigint not null check (amount_minor > 0),
  currency text not null check (currency ~ '^[A-Z]{3}$'),
  status text not null default 'awaiting_payment'
    check (status in ('awaiting_payment', 'submitted', 'under_review', 'approved', 'rejected', 'cancelled', 'revoked')),
  idempotency_key text not null check (char_length(idempotency_key) between 8 and 100),
  -- What the student declares (never trusted; the admin checks the account).
  payment_method text references public.payment_methods(id),
  transaction_reference text check (transaction_reference is null or transaction_reference ~ '^[A-Z0-9-]{4,40}$'),
  declared_amount_minor bigint check (declared_amount_minor is null or declared_amount_minor > 0),
  paid_at timestamptz,
  payer_name text check (payer_name is null or char_length(payer_name) between 2 and 80),
  submitted_at timestamptz,
  -- The decision.
  reviewer_id uuid references auth.users(id),
  decided_by uuid references auth.users(id),
  decided_at timestamptz,
  verified_amount_minor bigint,
  rejection_reason text,
  admin_note text check (admin_note is null or char_length(admin_note) <= 1000),
  revoked_by uuid references auth.users(id),
  revoked_at timestamptz,
  revoke_reason text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (user_id, idempotency_key),
  constraint purchase_orders_submission check (
    status in ('awaiting_payment', 'cancelled') or
    (payment_method is not null and transaction_reference is not null and declared_amount_minor is not null
     and paid_at is not null and submitted_at is not null)),
  constraint purchase_orders_decision check (
    status not in ('approved', 'rejected', 'revoked') or (decided_by is not null and decided_at is not null)),
  constraint purchase_orders_rejection check (status <> 'rejected' or rejection_reason is not null),
  constraint purchase_orders_approval check (status not in ('approved', 'revoked') or verified_amount_minor = amount_minor)
);
create index purchase_orders_user_idx on public.purchase_orders (user_id, created_at desc);
create index purchase_orders_queue_idx on public.purchase_orders (status, submitted_at) where status in ('submitted', 'under_review');
-- One open order per student and product.
create unique index purchase_orders_one_open on public.purchase_orders (user_id, product_id)
  where status in ('awaiting_payment', 'submitted', 'under_review');
-- A transaction reference can back only one live claim, so one transfer cannot
-- be quoted for two orders.
create unique index purchase_orders_txn_once on public.purchase_orders (payment_method, transaction_reference)
  where transaction_reference is not null and status in ('submitted', 'under_review', 'approved');

create table public.user_entitlements (
  user_id uuid not null references auth.users(id),
  product_id text not null references public.products(id),
  status text not null check (status in ('active', 'revoked')),
  source_order_id uuid references public.purchase_orders(id),
  granted_at timestamptz not null,
  granted_by uuid references auth.users(id),
  revoked_at timestamptz,
  revoke_reason text,
  primary key (user_id, product_id)
);

alter table public.purchase_orders enable row level security;
alter table public.user_entitlements enable row level security;

-- Students read only their own rows and write nothing directly; admins read
-- all. Every change goes through the functions below.
revoke all on public.purchase_orders, public.user_entitlements from public, anon, authenticated, service_role;
grant select on public.purchase_orders, public.user_entitlements to authenticated, service_role;
create policy "users read their own orders" on public.purchase_orders
  for select to authenticated using (user_id = (select auth.uid()) or public.is_admin_or_owner());
create policy "users read their own entitlements" on public.user_entitlements
  for select to authenticated using (user_id = (select auth.uid()) or public.is_admin_or_owner());

create or replace function public.has_entitlement(p_user_id uuid, p_product_id text)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from user_entitlements
                  where user_id = p_user_id and product_id = p_product_id and status = 'active');
$$;

-- Unambiguous characters only (no 0/O, 1/I/L).
create or replace function public.new_order_reference()
returns text language plpgsql volatile set search_path = public, extensions as $$
declare
  alphabet constant text := '23456789ABCDEFGHJKMNPQRSTUVWXYZ';
  b bytea := gen_random_bytes(8);
  r text := 'EUEE-';
begin
  for i in 0..7 loop
    r := r || substr(alphabet, 1 + (get_byte(b, i) % length(alphabet)), 1);
  end loop;
  return r;
end;
$$;

-- ── Student operations (called by the studio server after it verified the
--    student's sign-in; p_user_id is that verified user) ───────────────────

-- Creates the order, or returns the open one. Amount and currency come from
-- products, never from the caller.
create or replace function public.create_purchase_order(p_user_id uuid, p_product_id text, p_idempotency_key text)
returns table (order_id uuid, result text)
language plpgsql security definer set search_path = public as $$
declare
  v_product products%rowtype;
  v_order purchase_orders%rowtype;
  v_ref text;
begin
  if p_user_id is null then
    return query select null::uuid, 'no_user'; return;
  end if;
  perform pg_advisory_xact_lock(hashtext('purchase:' || p_user_id::text));
  select * into v_order from purchase_orders o
    where o.user_id = p_user_id and o.product_id = p_product_id
      and o.status in ('awaiting_payment', 'submitted', 'under_review');
  if found then
    return query select v_order.id, 'existing'; return;
  end if;
  if exists (select 1 from purchase_orders o where o.user_id = p_user_id and o.idempotency_key = p_idempotency_key) then
    return query select null::uuid, 'idempotency_conflict'; return;
  end if;
  select * into v_product from products where id = p_product_id;
  if not found or not v_product.active then
    return query select null::uuid, 'unknown_product'; return;
  end if;
  if v_product.price_minor is null then
    return query select null::uuid, 'not_for_sale'; return;
  end if;
  if not exists (select 1 from payment_methods where enabled) then
    return query select null::uuid, 'no_payment_method'; return;
  end if;
  if has_entitlement(p_user_id, p_product_id) then
    return query select null::uuid, 'already_owned'; return;
  end if;
  loop
    v_ref := new_order_reference();
    exit when not exists (select 1 from purchase_orders where reference = v_ref);
  end loop;
  insert into purchase_orders (reference, user_id, product_id, amount_minor, currency, idempotency_key)
    values (v_ref, p_user_id, p_product_id, v_product.price_minor, v_product.currency, p_idempotency_key)
    returning * into v_order;
  return query select v_order.id, 'created';
end;
$$;

-- The student reports a transfer. Only their own order, only once, only while
-- awaiting payment. Grants nothing.
create or replace function public.submit_payment(
  p_user_id uuid, p_order_id uuid, p_method text, p_transaction_reference text,
  p_declared_amount_minor bigint, p_paid_at timestamptz, p_payer_name text
) returns text
language plpgsql security definer set search_path = public as $$
declare
  v_order purchase_orders%rowtype;
  v_ref text := upper(regexp_replace(coalesce(p_transaction_reference, ''), '\s', '', 'g'));
  v_payer text := nullif(btrim(coalesce(p_payer_name, '')), '');
begin
  select * into v_order from purchase_orders where id = p_order_id for update;
  if not found or p_user_id is null or v_order.user_id <> p_user_id then
    return 'not_found';
  end if;
  if v_order.status <> 'awaiting_payment' then
    return 'invalid_state';
  end if;
  if not exists (select 1 from payment_methods where id = p_method and enabled) then
    return 'invalid_method';
  end if;
  if v_ref !~ '^[A-Z0-9-]{4,40}$' then
    return 'invalid_reference';
  end if;
  if p_declared_amount_minor is null or p_declared_amount_minor <= 0 or p_declared_amount_minor > 100000000 then
    return 'invalid_amount';
  end if;
  if p_paid_at is null or p_paid_at > now() + interval '10 minutes' or p_paid_at < v_order.created_at - interval '1 day' then
    return 'invalid_date';
  end if;
  if v_payer is not null and char_length(v_payer) not between 2 and 80 then
    return 'invalid_payer';
  end if;
  if exists (select 1 from purchase_orders o where o.payment_method = p_method and o.transaction_reference = v_ref
               and o.status in ('submitted', 'under_review', 'approved')) then
    return 'reference_in_use';
  end if;
  update purchase_orders set status = 'submitted', payment_method = p_method, transaction_reference = v_ref,
         declared_amount_minor = p_declared_amount_minor, paid_at = p_paid_at, payer_name = v_payer,
         submitted_at = now(), updated_at = now()
    where id = v_order.id;
  return 'submitted';
end;
$$;

-- The student withdraws an order before reporting a transfer.
create or replace function public.cancel_purchase_order(p_user_id uuid, p_order_id uuid)
returns text language plpgsql security definer set search_path = public as $$
begin
  update purchase_orders set status = 'cancelled', updated_at = now()
    where id = p_order_id and user_id = p_user_id and status = 'awaiting_payment';
  return case when found then 'cancelled' else 'invalid_state' end;
end;
$$;

-- ── Administrator operations (called with the admin's own sign-in; the role
--    is checked here, in the database, not only in the studio UI) ─────────

create or replace function public.require_payment_admin()
returns uuid language plpgsql stable security definer set search_path = public as $$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null or not public.is_admin_or_owner() then
    raise exception 'only an administrator can review payments' using errcode = '42501';
  end if;
  return v_uid;
end;
$$;

create or replace function public.start_payment_review(p_order_id uuid)
returns text language plpgsql security definer set search_path = public as $$
declare v_admin uuid := public.require_payment_admin();
begin
  update purchase_orders set status = 'under_review', reviewer_id = v_admin, updated_at = now()
    where id = p_order_id and status = 'submitted';
  if found then return 'under_review'; end if;
  return coalesce((select 'already_' || status from purchase_orders where id = p_order_id), 'not_found');
end;
$$;

-- Approves after the admin found the transfer in the real account records.
-- p_verified_amount_minor is what the admin saw arrive; it must equal the
-- order's expected amount. Idempotent: approving again changes nothing.
create or replace function public.approve_payment(p_order_id uuid, p_verified_amount_minor bigint, p_note text default null)
returns text language plpgsql security definer set search_path = public as $$
declare
  v_admin uuid := public.require_payment_admin();
  v_order purchase_orders%rowtype;
begin
  select * into v_order from purchase_orders where id = p_order_id for update;
  if not found then return 'not_found'; end if;
  if v_order.status = 'approved' then return 'already_approved'; end if;
  if v_order.status not in ('submitted', 'under_review') then return 'invalid_state'; end if;
  if v_order.user_id = v_admin then return 'own_order'; end if;
  if p_verified_amount_minor is distinct from v_order.amount_minor then return 'amount_mismatch'; end if;
  update purchase_orders set status = 'approved', decided_by = v_admin, decided_at = now(),
         reviewer_id = coalesce(reviewer_id, v_admin), verified_amount_minor = p_verified_amount_minor,
         admin_note = nullif(btrim(coalesce(p_note, '')), ''), updated_at = now()
    where id = v_order.id;
  insert into user_entitlements (user_id, product_id, status, source_order_id, granted_at, granted_by)
    values (v_order.user_id, v_order.product_id, 'active', v_order.id, now(), v_admin)
    on conflict (user_id, product_id) do update
      set status = 'active', source_order_id = excluded.source_order_id, granted_at = excluded.granted_at,
          granted_by = excluded.granted_by, revoked_at = null, revoke_reason = null
      where user_entitlements.status <> 'active';
  return 'approved';
end;
$$;

create or replace function public.reject_payment(p_order_id uuid, p_reason text, p_note text default null)
returns text language plpgsql security definer set search_path = public as $$
declare v_admin uuid := public.require_payment_admin();
begin
  if p_reason is null or char_length(btrim(p_reason)) < 3 then
    raise exception 'a reason is required' using errcode = '22023';
  end if;
  update purchase_orders set status = 'rejected', decided_by = v_admin, decided_at = now(),
         reviewer_id = coalesce(reviewer_id, v_admin), rejection_reason = btrim(p_reason),
         admin_note = nullif(btrim(coalesce(p_note, '')), ''), updated_at = now()
    where id = p_order_id and status in ('submitted', 'under_review');
  if found then return 'rejected'; end if;
  return coalesce((select case status when 'rejected' then 'already_rejected' else 'invalid_state' end
                     from purchase_orders where id = p_order_id), 'not_found');
end;
$$;

-- Confirmed refund, chargeback or a fraudulent approval. Access ends unless
-- another approved order for the same product remains.
create or replace function public.revoke_payment(p_order_id uuid, p_reason text)
returns text language plpgsql security definer set search_path = public as $$
declare
  v_admin uuid := public.require_payment_admin();
  v_order purchase_orders%rowtype;
begin
  if p_reason is null or char_length(btrim(p_reason)) < 3 then
    raise exception 'a reason is required' using errcode = '22023';
  end if;
  select * into v_order from purchase_orders where id = p_order_id for update;
  if not found then return 'not_found'; end if;
  if v_order.status = 'revoked' then return 'already_revoked'; end if;
  if v_order.status <> 'approved' then return 'invalid_state'; end if;
  update purchase_orders set status = 'revoked', revoked_by = v_admin, revoked_at = now(),
         revoke_reason = btrim(p_reason), updated_at = now()
    where id = v_order.id;
  if not exists (select 1 from purchase_orders o where o.user_id = v_order.user_id
                   and o.product_id = v_order.product_id and o.status = 'approved') then
    update user_entitlements set status = 'revoked', revoked_at = now(), revoke_reason = btrim(p_reason)
      where user_id = v_order.user_id and product_id = v_order.product_id and status = 'active';
  end if;
  return 'revoked';
end;
$$;

-- The review queue, with the student's email and phone, for administrators only.
create or replace function public.payment_review_list(p_statuses text[])
returns table (
  id uuid, reference text, status text, user_id uuid, email text, phone text,
  amount_minor bigint, currency text, payment_method text, transaction_reference text,
  declared_amount_minor bigint, paid_at timestamptz, payer_name text, submitted_at timestamptz,
  reviewer_id uuid, decided_by uuid, decided_at timestamptz, rejection_reason text, admin_note text,
  revoked_at timestamptz, revoke_reason text, created_at timestamptz,
  student_has_entitlement boolean, student_other_orders integer
)
language plpgsql stable security definer set search_path = public, auth as $$
begin
  perform public.require_payment_admin();
  return query
    select o.id, o.reference, o.status, o.user_id, u.email::text, sa.phone,
           o.amount_minor, o.currency, o.payment_method, o.transaction_reference,
           o.declared_amount_minor, o.paid_at, o.payer_name, o.submitted_at,
           o.reviewer_id, o.decided_by, o.decided_at, o.rejection_reason, o.admin_note,
           o.revoked_at, o.revoke_reason, o.created_at,
           public.has_entitlement(o.user_id, o.product_id),
           (select count(*)::integer from purchase_orders x where x.user_id = o.user_id and x.id <> o.id)
      from purchase_orders o
      left join auth.users u on u.id = o.user_id
      left join student_accounts sa on sa.user_id = o.user_id
     where o.status = any (p_statuses)
     order by coalesce(o.submitted_at, o.created_at) asc
     limit 200;
end;
$$;
revoke execute on function public.payment_review_list(text[]) from public, anon, service_role;
grant execute on function public.payment_review_list(text[]) to authenticated;

revoke execute on function public.has_entitlement(uuid, text) from public, anon, authenticated;
revoke execute on function public.new_order_reference() from public, anon, authenticated;
revoke execute on function public.create_purchase_order(uuid, text, text) from public, anon, authenticated;
revoke execute on function public.submit_payment(uuid, uuid, text, text, bigint, timestamptz, text) from public, anon, authenticated;
revoke execute on function public.cancel_purchase_order(uuid, uuid) from public, anon, authenticated;
revoke execute on function public.require_payment_admin() from public, anon;
revoke execute on function public.start_payment_review(uuid) from public, anon, service_role;
revoke execute on function public.approve_payment(uuid, bigint, text) from public, anon, service_role;
revoke execute on function public.reject_payment(uuid, text, text) from public, anon, service_role;
revoke execute on function public.revoke_payment(uuid, text) from public, anon, service_role;
grant execute on function public.has_entitlement(uuid, text) to service_role;
grant execute on function public.create_purchase_order(uuid, text, text) to service_role;
grant execute on function public.submit_payment(uuid, uuid, text, text, bigint, timestamptz, text) to service_role;
grant execute on function public.cancel_purchase_order(uuid, uuid) to service_role;
grant execute on function public.require_payment_admin() to authenticated;
grant execute on function public.start_payment_review(uuid) to authenticated;
grant execute on function public.approve_payment(uuid, bigint, text) to authenticated;
grant execute on function public.reject_payment(uuid, text, text) to authenticated;
grant execute on function public.revoke_payment(uuid, text) to authenticated;

-- ── Audit (reuses content_audit_log) ───────────────────────────────────────
create or replace function public.audit_entitlements()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  perform public.content_audit_write(
    'entitlement.' || case when tg_op = 'INSERT' then 'granted' else 'changed' end,
    'user_entitlements', new.user_id::text || ':' || new.product_id,
    case when tg_op = 'UPDATE' then jsonb_build_object('status', old.status, 'source_order_id', old.source_order_id) end,
    jsonb_build_object('status', new.status, 'source_order_id', new.source_order_id, 'revoke_reason', new.revoke_reason));
  return new;
end;
$$;
create trigger audit_entitlements after insert or update on public.user_entitlements
  for each row execute function public.audit_entitlements();

create or replace function public.audit_order_status()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  -- Payer names are left out of the log; the order row keeps them.
  if tg_op = 'INSERT' or new.status is distinct from old.status then
    perform public.content_audit_write('purchase_order.' || new.status, 'purchase_orders', new.reference,
      case when tg_op = 'UPDATE' then jsonb_build_object('status', old.status) end,
      jsonb_build_object('status', new.status, 'user_id', new.user_id, 'amount_minor', new.amount_minor,
        'currency', new.currency, 'payment_method', new.payment_method,
        'transaction_reference', new.transaction_reference, 'declared_amount_minor', new.declared_amount_minor,
        'decided_by', new.decided_by, 'rejection_reason', new.rejection_reason,
        'revoked_by', new.revoked_by, 'revoke_reason', new.revoke_reason));
  end if;
  return new;
end;
$$;
create trigger audit_order_status after insert or update on public.purchase_orders
  for each row execute function public.audit_order_status();

create or replace function public.audit_commerce_config()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  perform public.content_audit_write(tg_table_name || '.update', tg_table_name, new.id,
    to_jsonb(old), to_jsonb(new));
  return new;
end;
$$;
create trigger audit_products after update on public.products
  for each row execute function public.audit_commerce_config();
create trigger audit_payment_methods after update on public.payment_methods
  for each row execute function public.audit_commerce_config();

create or replace function public.audit_paper_tiers()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  perform public.content_audit_write('paper_tier.' || lower(tg_op), 'paper_access_tiers',
    coalesce(new.pack_id, old.pack_id),
    case when tg_op <> 'INSERT' then jsonb_build_object('tier', old.tier) end,
    case when tg_op <> 'DELETE' then jsonb_build_object('tier', new.tier) end);
  return coalesce(new, old);
end;
$$;
create trigger audit_paper_tiers after insert or update or delete on public.paper_access_tiers
  for each row execute function public.audit_paper_tiers();

revoke execute on function public.audit_entitlements() from public, anon, authenticated;
revoke execute on function public.audit_order_status() from public, anon, authenticated;
revoke execute on function public.audit_paper_tiers() from public, anon, authenticated;
revoke execute on function public.audit_commerce_config() from public, anon, authenticated;

-- ── Student accounts never become studio staff ─────────────────────────────
-- Every new auth user used to get a 'reviewer' profile. Students are created
-- by the studio server (service role) with app_metadata.account_type =
-- 'student'; app_metadata cannot be set by the user. They get no profile, so
-- every studio policy (all keyed on profiles / membership) denies them.
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if coalesce(new.raw_app_meta_data ->> 'account_type', '') = 'student' then
    return new;
  end if;
  insert into public.profiles (id, display_name, role)
  values (new.id, coalesce(new.raw_user_meta_data ->> 'display_name', new.email), 'reviewer');
  return new;
end;
$$;
revoke execute on function public.handle_new_user() from public, anon, authenticated;

-- The phone number every student gives at sign-in (no SMS is sent; it helps
-- match a transfer to an account). Written only by the studio server.
create table public.student_accounts (
  user_id uuid primary key references auth.users(id) on delete cascade,
  phone text not null check (phone ~ '^\+251[79][0-9]{8}$'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
alter table public.student_accounts enable row level security;
revoke all on public.student_accounts from public, anon, authenticated, service_role;
grant select on public.student_accounts to authenticated, service_role;
create policy "students read their own account; admins read all" on public.student_accounts
  for select to authenticated using (user_id = (select auth.uid()) or public.is_admin_or_owner());

create or replace function public.set_student_phone(p_user_id uuid, p_phone text)
returns boolean language plpgsql security definer set search_path = public as $$
begin
  if p_phone !~ '^\+251[79][0-9]{8}$' then return false; end if;
  insert into student_accounts (user_id, phone) values (p_user_id, p_phone)
    on conflict (user_id) do update set phone = excluded.phone, updated_at = now()
    where student_accounts.phone <> excluded.phone;
  return true;
end;
$$;
revoke execute on function public.set_student_phone(uuid, text) from public, anon, authenticated;
grant execute on function public.set_student_phone(uuid, text) to service_role;

-- 'none' | 'student' | 'staff' for an email, so the server never sends a sign-in
-- code that would open a staff account inside the student app.
create or replace function public.account_kind(p_email text)
returns text language sql stable security definer set search_path = public, auth as $$
  select coalesce((
    select case when u.raw_app_meta_data ->> 'account_type' = 'student' then 'student' else 'staff' end
    from auth.users u where lower(u.email) = lower(btrim(p_email)) limit 1), 'none');
$$;
revoke execute on function public.account_kind(text) from public, anon, authenticated;
grant execute on function public.account_kind(text) to service_role;

-- ── Generic rate limiter (account endpoints) ───────────────────────────────
create table public.rate_limit_events (
  id bigint generated always as identity primary key,
  bucket text not null,
  key_hash text not null,
  at timestamptz not null default now()
);
create index rate_limit_events_idx on public.rate_limit_events (bucket, key_hash, at);
alter table public.rate_limit_events enable row level security;
revoke all on public.rate_limit_events from public, anon, authenticated, service_role;

-- true = allowed (and counted); false = over the limit (not counted).
create or replace function public.rate_limit_take(p_bucket text, p_key_hash text, p_limit integer, p_window_seconds integer)
returns boolean language plpgsql security definer set search_path = public as $$
begin
  perform pg_advisory_xact_lock(hashtext(p_bucket || ':' || p_key_hash));
  if (select count(*) from rate_limit_events
       where bucket = p_bucket and key_hash = p_key_hash
         and at > now() - make_interval(secs => p_window_seconds)) >= p_limit then
    return false;
  end if;
  insert into rate_limit_events (bucket, key_hash) values (p_bucket, p_key_hash);
  return true;
end;
$$;
revoke execute on function public.rate_limit_take(text, text, integer, integer) from public, anon, authenticated;
grant execute on function public.rate_limit_take(text, text, integer, integer) to service_role;

-- Retention (run monthly until scheduled):
--   delete from public.rate_limit_events where at < now() - interval '7 days';
