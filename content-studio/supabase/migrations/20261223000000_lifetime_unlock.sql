-- Freemium access with a one-time lifetime unlock (docs/access-control.md).
--
--   * paper_access_tiers: which papers are free ("trial"); every other paper is
--     "paid". A paper with no row is paid, so a mistake locks rather than leaks.
--   * products: the one product, all_papers_lifetime. Price and currency are
--     NULL until the founder decides them; no order can be created until then.
--   * payment_providers: which payment adapters may create orders. Only the
--     development "mock" adapter exists, and it is disabled here.
--   * purchase_orders / payment_events: orders and the verified provider events
--     that move them. Events are unique per provider, so a replayed webhook
--     changes nothing.
--   * user_entitlements: one row per (user, product). Granted and revoked only
--     by apply_payment_event / revoke_entitlement, never by a client.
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

-- ── Products and providers ─────────────────────────────────────────────────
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

create table public.payment_providers (
  id text primary key check (id ~ '^[a-z0-9_]+$'),
  is_test boolean not null,
  enabled boolean not null default false
);
-- The development adapter. Disabled; production code also refuses it.
insert into public.payment_providers (id, is_test, enabled) values ('mock', true, false)
  on conflict (id) do nothing;

alter table public.products enable row level security;
alter table public.payment_providers enable row level security;
revoke all on public.products, public.payment_providers from public, anon, authenticated, service_role;
grant select on public.products, public.payment_providers to service_role;

-- ── Orders, provider events, entitlements ──────────────────────────────────
create table public.purchase_orders (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id),
  product_id text not null references public.products(id),
  provider text not null references public.payment_providers(id),
  amount_minor bigint not null check (amount_minor > 0),
  currency text not null,
  status text not null default 'pending'
    check (status in ('pending', 'completed', 'failed', 'refunded', 'revoked')),
  idempotency_key text not null check (char_length(idempotency_key) between 8 and 100),
  provider_reference text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  completed_at timestamptz,
  unique (user_id, idempotency_key),
  unique (provider, provider_reference)
);
create index purchase_orders_user_idx on public.purchase_orders (user_id, created_at desc);

create table public.payment_events (
  id bigint generated always as identity primary key,
  provider text not null references public.payment_providers(id),
  provider_event_id text not null,
  order_id uuid,  -- no FK: events for unknown orders are recorded too
  outcome text not null check (outcome in ('completed', 'failed', 'refunded', 'revoked')),
  amount_minor bigint,
  currency text,
  payload_sha256 text not null check (payload_sha256 ~ '^[0-9a-f]{64}$'),
  received_at timestamptz not null default now(),
  result text not null,
  unique (provider, provider_event_id)
);

create table public.user_entitlements (
  user_id uuid not null references auth.users(id),
  product_id text not null references public.products(id),
  status text not null check (status in ('active', 'revoked')),
  source_order_id uuid references public.purchase_orders(id),
  granted_at timestamptz not null,
  revoked_at timestamptz,
  revoke_reason text,
  primary key (user_id, product_id)
);

alter table public.purchase_orders enable row level security;
alter table public.payment_events enable row level security;
alter table public.user_entitlements enable row level security;

-- Clients (anon, authenticated) may read only their own orders and
-- entitlements, and write nothing. The service role reads; every write goes
-- through the security-definer functions below.
revoke all on public.purchase_orders, public.payment_events, public.user_entitlements
  from public, anon, authenticated, service_role;
grant select on public.purchase_orders, public.user_entitlements to authenticated;
grant select on public.purchase_orders, public.payment_events, public.user_entitlements to service_role;

create policy "users read their own orders" on public.purchase_orders
  for select to authenticated using (user_id = (select auth.uid()) or public.is_admin_or_owner());
create policy "users read their own entitlements" on public.user_entitlements
  for select to authenticated using (user_id = (select auth.uid()) or public.is_admin_or_owner());
create policy "admins read payment events" on public.payment_events
  for select to authenticated using (public.is_admin_or_owner());
grant select on public.payment_events to authenticated;

create or replace function public.has_entitlement(p_user_id uuid, p_product_id text)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from user_entitlements
                  where user_id = p_user_id and product_id = p_product_id and status = 'active');
$$;

-- Creates (or returns) an order. Amount and currency come from products, never
-- from the caller. Idempotent per (user, idempotency_key).
create or replace function public.create_purchase_order(
  p_user_id uuid, p_product_id text, p_provider text, p_idempotency_key text
) returns table (order_id uuid, status text, amount_minor bigint, currency text, result text)
language plpgsql security definer set search_path = public as $$
declare
  v_product products%rowtype;
  v_provider payment_providers%rowtype;
  v_order purchase_orders%rowtype;
begin
  select * into v_order from purchase_orders o
    where o.user_id = p_user_id and o.idempotency_key = p_idempotency_key;
  if found then
    if v_order.product_id <> p_product_id or v_order.provider <> p_provider then
      return query select null::uuid, null::text, null::bigint, null::text, 'idempotency_conflict'; return;
    end if;
    return query select v_order.id, v_order.status, v_order.amount_minor, v_order.currency, 'existing'; return;
  end if;

  select * into v_product from products where id = p_product_id;
  if not found or not v_product.active then
    return query select null::uuid, null::text, null::bigint, null::text, 'unknown_product'; return;
  end if;
  if v_product.price_minor is null then
    return query select null::uuid, null::text, null::bigint, null::text, 'not_for_sale'; return;
  end if;
  select * into v_provider from payment_providers where id = p_provider;
  if not found or not v_provider.enabled then
    return query select null::uuid, null::text, null::bigint, null::text, 'provider_disabled'; return;
  end if;
  if has_entitlement(p_user_id, p_product_id) then
    return query select null::uuid, null::text, null::bigint, null::text, 'already_owned'; return;
  end if;

  insert into purchase_orders (user_id, product_id, provider, amount_minor, currency, idempotency_key)
    values (p_user_id, p_product_id, p_provider, v_product.price_minor, v_product.currency, p_idempotency_key)
    returning * into v_order;
  return query select v_order.id, v_order.status, v_order.amount_minor, v_order.currency, 'created';
end;
$$;

-- Applies one provider event that the server has already verified (signature
-- and, where the provider offers it, a status lookup). Idempotent: the same
-- (provider, event id) is recorded once; a replay returns 'duplicate'.
-- Checks the event against the order: same provider, same amount and currency.
create or replace function public.apply_payment_event(
  p_provider text, p_provider_event_id text, p_order_id uuid, p_provider_reference text,
  p_outcome text, p_amount_minor bigint, p_currency text, p_payload_sha256 text
) returns text
language plpgsql security definer set search_path = public as $$
declare
  v_order purchase_orders%rowtype;
  v_result text;
  v_event_id bigint;
begin
  insert into payment_events (provider, provider_event_id, order_id, outcome, amount_minor, currency, payload_sha256, result)
    values (p_provider, p_provider_event_id, p_order_id, p_outcome, p_amount_minor, p_currency, p_payload_sha256, 'received')
    on conflict (provider, provider_event_id) do nothing
    returning id into v_event_id;
  if v_event_id is null then
    return 'duplicate';
  end if;

  select * into v_order from purchase_orders where id = p_order_id for update;
  if not found then
    v_result := 'unknown_order';
  elsif v_order.provider <> p_provider then
    v_result := 'provider_mismatch';
  elsif v_order.provider_reference is not null and p_provider_reference is distinct from v_order.provider_reference then
    v_result := 'reference_mismatch';
  elsif p_outcome = 'completed' and (p_amount_minor is distinct from v_order.amount_minor
                                     or p_currency is distinct from v_order.currency) then
    v_result := 'amount_mismatch';
  elsif p_outcome = 'completed' then
    if v_order.status in ('pending', 'failed') then
      update purchase_orders set status = 'completed', completed_at = now(), updated_at = now(),
             provider_reference = coalesce(provider_reference, p_provider_reference)
        where id = v_order.id;
      insert into user_entitlements (user_id, product_id, status, source_order_id, granted_at)
        values (v_order.user_id, v_order.product_id, 'active', v_order.id, now())
        on conflict (user_id, product_id) do update
          set status = 'active', source_order_id = excluded.source_order_id,
              granted_at = excluded.granted_at, revoked_at = null, revoke_reason = null
          where user_entitlements.status <> 'active';
      v_result := 'granted';
    else
      v_result := 'ignored_' || v_order.status;
    end if;
  elsif p_outcome = 'failed' then
    if v_order.status = 'pending' then
      update purchase_orders set status = 'failed', updated_at = now(),
             provider_reference = coalesce(provider_reference, p_provider_reference)
        where id = v_order.id;
      v_result := 'failed';
    else
      v_result := 'ignored_' || v_order.status;
    end if;
  else -- refunded / revoked (chargeback)
    if v_order.status = 'completed' then
      update purchase_orders set status = p_outcome, updated_at = now() where id = v_order.id;
      -- Another completed order for the same product keeps access.
      if not exists (select 1 from purchase_orders o where o.user_id = v_order.user_id
                       and o.product_id = v_order.product_id and o.status = 'completed') then
        update user_entitlements set status = 'revoked', revoked_at = now(), revoke_reason = p_outcome
          where user_id = v_order.user_id and product_id = v_order.product_id and status = 'active';
      end if;
      v_result := p_outcome;
    else
      v_result := 'ignored_' || v_order.status;
    end if;
  end if;

  update payment_events set result = v_result where id = v_event_id;
  return v_result;
end;
$$;

-- Manual revocation (fraud, support decision). Records who and why in the audit log.
create or replace function public.revoke_entitlement(p_user_id uuid, p_product_id text, p_reason text)
returns boolean language plpgsql security definer set search_path = public as $$
begin
  if p_reason is null or length(btrim(p_reason)) < 3 then
    raise exception 'a reason is required' using errcode = '22023';
  end if;
  update user_entitlements set status = 'revoked', revoked_at = now(), revoke_reason = btrim(p_reason)
    where user_id = p_user_id and product_id = p_product_id and status = 'active';
  return found;
end;
$$;

revoke execute on function public.has_entitlement(uuid, text) from public, anon, authenticated;
revoke execute on function public.create_purchase_order(uuid, text, text, text) from public, anon, authenticated;
revoke execute on function public.apply_payment_event(text, text, uuid, text, text, bigint, text, text) from public, anon, authenticated;
revoke execute on function public.revoke_entitlement(uuid, text, text) from public, anon, authenticated;
grant execute on function public.has_entitlement(uuid, text) to service_role;
grant execute on function public.create_purchase_order(uuid, text, text, text) to service_role;
grant execute on function public.apply_payment_event(text, text, uuid, text, text, bigint, text, text) to service_role;
grant execute on function public.revoke_entitlement(uuid, text, text) to service_role;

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
  if tg_op = 'INSERT' or new.status is distinct from old.status then
    perform public.content_audit_write('purchase_order.' || new.status, 'purchase_orders', new.id::text,
      case when tg_op = 'UPDATE' then jsonb_build_object('status', old.status) end,
      jsonb_build_object('status', new.status, 'provider', new.provider, 'provider_reference', new.provider_reference,
                         'amount_minor', new.amount_minor, 'currency', new.currency));
  end if;
  return new;
end;
$$;
create trigger audit_order_status after insert or update on public.purchase_orders
  for each row execute function public.audit_order_status();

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
