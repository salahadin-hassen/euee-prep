-- Automatic payment checking (Decision 055, docs/payment-checker.md).
--
-- A small program (scripts/payment-checker.ts) opens the bank's own receipt for
-- a transfer a student reported. The studio server reads it, and
-- settle_payment_check below decides. The rules live here, in one transaction,
-- and nowhere else.
--
-- What it may do: approve an order whose receipt passes every rule. Anything
-- else is left for an administrator, with the reason. It never rejects.
-- It ships switched off ('off'), and 'shadow' records what it would have done
-- without approving anything.
--
-- Additive: no existing function changes except submit_payment, which also
-- keeps a CBE receipt id as typed (it is case-sensitive).

-- ── Settings and state ─────────────────────────────────────────────────────
create table public.payment_checker_settings (
  id boolean primary key default true check (id),
  mode text not null default 'off' check (mode in ('off', 'shadow', 'on')),
  -- The student must write the order reference in the transfer's note. It ties
  -- the money to this order, so a copied transaction number is worth nothing.
  require_order_note boolean not null default true,
  -- Approvals without a person, in any 24 hours. Limits the damage of a leaked
  -- key or a fault.
  daily_limit integer not null default 20 check (daily_limit between 1 and 1000),
  updated_at timestamptz not null default now()
);
insert into public.payment_checker_settings (id) values (true);

create table public.payment_checker_state (
  id boolean primary key default true check (id),
  last_seen_at timestamptz
);
insert into public.payment_checker_state (id) values (true);

-- One check per order: an order is reported once.
create table public.payment_checks (
  order_id uuid primary key references public.purchase_orders(id),
  method text not null,
  -- What to look up at the bank: a Telebirr transaction number or a CBE receipt id.
  lookup text,
  state text not null default 'queued' check (state in ('queued', 'checking', 'done')),
  attempts integer not null default 0,
  next_attempt_at timestamptz not null default now(),
  lease_token uuid,
  lease_until timestamptz,
  outcome text check (outcome in ('approved', 'would_approve', 'needs_review')),
  reason text check (reason is null or reason ~ '^[a-z_]{3,40}$'),
  -- What the bank's receipt said, for the administrator.
  provider_reference text,
  provider_status text,
  amount_minor bigint,
  paid_at timestamptz,
  payer_name text,
  receiver_name text,
  receiver_account text,
  note_matches boolean,
  created_at timestamptz not null default now(),
  checked_at timestamptz,
  constraint payment_checks_done check ((state = 'done') = (outcome is not null)),
  constraint payment_checks_lease check (state <> 'checking' or (lease_token is not null and lease_until is not null))
);
create index payment_checks_due on public.payment_checks (next_attempt_at) where state <> 'done';

-- Every transfer that has unlocked an order, by the bank's own number. The
-- primary key is what stops one transfer from paying twice, however it was
-- quoted and whoever approved it. A revoked order keeps its transfer.
create table public.settled_transfers (
  method text not null,
  provider_reference text not null check (provider_reference = upper(provider_reference)),
  order_id uuid not null unique references public.purchase_orders(id),
  settled_at timestamptz not null default now(),
  primary key (method, provider_reference)
);
insert into public.settled_transfers (method, provider_reference, order_id, settled_at)
  select distinct on (payment_method, transaction_reference) payment_method, transaction_reference, id, decided_at
    from public.purchase_orders where status in ('approved', 'revoked')
    order by payment_method, transaction_reference, (status = 'approved') desc, decided_at desc
  on conflict do nothing;

alter table public.payment_checker_settings enable row level security;
alter table public.payment_checker_state enable row level security;
alter table public.payment_checks enable row level security;
alter table public.settled_transfers enable row level security;
revoke all on public.payment_checker_settings, public.payment_checker_state, public.payment_checks, public.settled_transfers
  from public, anon, authenticated, service_role;
grant select on public.payment_checker_settings, public.payment_checker_state, public.payment_checks, public.settled_transfers
  to authenticated;
grant update (mode, require_order_note, daily_limit, updated_at) on public.payment_checker_settings to authenticated;
create policy "admins read the checker settings" on public.payment_checker_settings
  for select to authenticated using (public.is_admin_or_owner());
create policy "admins change the checker settings" on public.payment_checker_settings
  for update to authenticated using (public.is_admin_or_owner()) with check (public.is_admin_or_owner());
create policy "admins read the checker state" on public.payment_checker_state
  for select to authenticated using (public.is_admin_or_owner());
create policy "admins read payment checks" on public.payment_checks
  for select to authenticated using (public.is_admin_or_owner());
create policy "admins read settled transfers" on public.settled_transfers
  for select to authenticated using (public.is_admin_or_owner());

create or replace function public.audit_payment_checker_settings()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  perform public.content_audit_write('payment_checker_settings.update', 'payment_checker_settings', 'settings',
    to_jsonb(old), to_jsonb(new));
  return new;
end;
$$;
create trigger audit_payment_checker_settings after update on public.payment_checker_settings
  for each row execute function public.audit_payment_checker_settings();

-- ── Orders ─────────────────────────────────────────────────────────────────
alter table public.purchase_orders
  -- CBE's receipt id exactly as shown: upper case would be another id.
  add column receipt_id text check (receipt_id is null or receipt_id ~ '^[A-Za-z0-9-]{15,40}$'),
  add column decision_source text not null default 'admin' check (decision_source in ('admin', 'checker'));
-- A decision still names a person, unless the checker approved.
alter table public.purchase_orders drop constraint purchase_orders_decision;
alter table public.purchase_orders add constraint purchase_orders_decision check (
  status not in ('approved', 'rejected', 'revoked')
  or (decided_at is not null
      and (decided_by is not null or (decision_source = 'checker' and status in ('approved', 'revoked')))));

-- Unchanged from 20261223000000 except v_raw and receipt_id.
create or replace function public.submit_payment(
  p_user_id uuid, p_order_id uuid, p_method text, p_transaction_reference text,
  p_declared_amount_minor bigint, p_paid_at timestamptz, p_payer_name text
) returns text
language plpgsql security definer set search_path = public as $$
declare
  v_order purchase_orders%rowtype;
  v_raw text := regexp_replace(coalesce(p_transaction_reference, ''), '\s', '', 'g');
  v_ref text := upper(v_raw);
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
         receipt_id = case when p_method = 'cbe' and v_raw ~ '^[A-Za-z0-9-]{15,40}$' then v_raw end,
         declared_amount_minor = p_declared_amount_minor, paid_at = p_paid_at, payer_name = v_payer,
         submitted_at = now(), updated_at = now()
    where id = v_order.id;
  return 'submitted';
end;
$$;

-- Every reported transfer gets a check. A CBE "FT" number alone cannot be
-- looked up safely, so it goes straight to the administrator.
create or replace function public.queue_payment_check()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_lookup text;
begin
  v_lookup := case new.payment_method
    when 'telebirr' then case when new.transaction_reference ~ '^[A-Z0-9]{8,20}$' then new.transaction_reference end
    when 'cbe' then new.receipt_id end;
  insert into payment_checks (order_id, method, lookup, state, outcome, reason, checked_at)
    values (new.id, new.payment_method, v_lookup,
            case when v_lookup is null then 'done' else 'queued' end,
            case when v_lookup is null then 'needs_review' end,
            case when v_lookup is null then 'no_receipt_id' end,
            case when v_lookup is null then now() end)
    on conflict (order_id) do nothing;
  return new;
end;
$$;
create trigger queue_payment_check after update of status on public.purchase_orders
  for each row when (new.status = 'submitted' and old.status is distinct from 'submitted')
  execute function public.queue_payment_check();

-- Whoever approves, the transfer is used up. An administrator may use it again
-- only for the same student, after revoking the order it paid for (a mistaken
-- revocation). Raising here undoes the approval.
create or replace function public.claim_settled_transfer()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_ref text := coalesce((select c.provider_reference from payment_checks c where c.order_id = new.id), new.transaction_reference);
  v_used purchase_orders%rowtype;
begin
  insert into settled_transfers (method, provider_reference, order_id)
    values (new.payment_method, v_ref, new.id)
    on conflict (method, provider_reference) do nothing;
  if found then return new; end if;
  select o.* into v_used from settled_transfers t join purchase_orders o on o.id = t.order_id
    where t.method = new.payment_method and t.provider_reference = v_ref;
  if v_used.id = new.id then return new; end if;
  if new.decision_source = 'admin' and v_used.user_id = new.user_id and v_used.status = 'revoked' then
    update settled_transfers set order_id = new.id, settled_at = now()
      where method = new.payment_method and provider_reference = v_ref;
    return new;
  end if;
  raise exception 'This transfer already paid for order %.', v_used.reference using errcode = 'P0001';
end;
$$;
create trigger claim_settled_transfer after update of status on public.purchase_orders
  for each row when (new.status = 'approved' and old.status is distinct from 'approved')
  execute function public.claim_settled_transfer();

-- ── Matching the receiver ──────────────────────────────────────────────────
-- Receipts mask accounts: 2519****0002, 1****6171. Every digit shown must
-- agree, with at least one before the stars and four after them.
create or replace function public.payment_account_matches(p_method text, p_shown text, p_account text)
returns boolean language plpgsql immutable set search_path = public as $$
declare
  v_shown text := regexp_replace(coalesce(p_shown, ''), '[\s+-]', '', 'g');
  v_account text := regexp_replace(coalesce(p_account, ''), '\D', '', 'g');
  v_head text;
  v_tail text;
begin
  if p_method = 'telebirr' then
    v_shown := regexp_replace(v_shown, '^0(?=[79])', '251');
    v_account := regexp_replace(v_account, '^0(?=[79])', '251');
  end if;
  if char_length(v_account) < 10 then return false; end if;
  if v_shown ~ '^\d+$' then return v_shown = v_account; end if;
  if v_shown !~ '^\d+\*+\d{4,}$' then return false; end if;
  v_head := split_part(v_shown, '*', 1);
  v_tail := substring(v_shown from '\d+$');
  return char_length(v_head) + char_length(v_tail) < char_length(v_account)
     and left(v_account, char_length(v_head)) = v_head
     and right(v_account, char_length(v_tail)) = v_tail;
end;
$$;

-- Same name, ignoring case, spacing, punctuation and a title in front.
create or replace function public.payment_name_key(p_name text)
returns text language sql immutable set search_path = public as $$
  select btrim(regexp_replace(
    regexp_replace(btrim(lower(coalesce(p_name, ''))), '^(mr|mrs|ms|miss|ato|dr|w/ro|w/rt|w/rit)[.\s]+', ''),
    '[^[:alpha:]]+', ' ', 'g'))
$$;

-- ── The checker's three calls (service role only) ──────────────────────────
-- Hands out one due check. Off: hands out nothing. A crashed checker's lease
-- runs out and the check is handed out again.
create or replace function public.claim_payment_check(p_lease_seconds integer default 120)
returns table (order_id uuid, lease_token uuid, method text, lookup text)
language plpgsql security definer set search_path = public as $$
#variable_conflict use_column
declare v_id uuid;
begin
  update payment_checker_state set last_seen_at = now() where id;
  if (select mode from payment_checker_settings) = 'off' then return; end if;
  -- An administrator already took these.
  update payment_checks c set state = 'done', outcome = 'needs_review', reason = 'taken_by_admin',
         lease_token = null, lease_until = null, checked_at = now()
    from purchase_orders o
    where o.id = c.order_id and c.state <> 'done' and o.status <> 'submitted';
  -- Handed out again and again without an answer: a fault, not the bank.
  update payment_checks set state = 'done', outcome = 'needs_review', reason = 'checker_failed',
         lease_token = null, lease_until = null, checked_at = now()
    where state = 'checking' and lease_until < now() and attempts >= 12;
  select c.order_id into v_id from payment_checks c
    where (c.state = 'queued' and c.next_attempt_at <= now()) or (c.state = 'checking' and c.lease_until < now())
    order by c.next_attempt_at limit 1 for update skip locked;
  if v_id is null then return; end if;
  return query update payment_checks c
    set state = 'checking', attempts = c.attempts + 1, lease_token = gen_random_uuid(),
        lease_until = now() + make_interval(secs => greatest(30, least(p_lease_seconds, 600)))
    where c.order_id = v_id
    returning c.order_id, c.lease_token, c.method, c.lookup;
end;
$$;

-- The bank gave no receipt. Tries again for about four hours, then asks an
-- administrator. An unreadable receipt goes to an administrator at once.
create or replace function public.defer_payment_check(p_order_id uuid, p_lease_token uuid, p_reason text)
returns text language plpgsql security definer set search_path = public as $$
declare v_check payment_checks%rowtype;
begin
  if p_reason is null or p_reason not in ('bank_unreachable', 'receipt_not_found', 'receipt_unreadable') then
    raise exception 'unknown reason' using errcode = '22023';
  end if;
  select * into v_check from payment_checks where order_id = p_order_id for update;
  if not found or v_check.state <> 'checking' or v_check.lease_token is distinct from p_lease_token then
    return 'lease_lost';
  end if;
  if p_reason = 'receipt_unreadable' or v_check.attempts >= 10 then
    update payment_checks set state = 'done', outcome = 'needs_review', reason = p_reason,
           lease_token = null, lease_until = null, checked_at = now() where order_id = p_order_id;
    return 'needs_review';
  end if;
  update payment_checks set state = 'queued', reason = p_reason, lease_token = null, lease_until = null,
         next_attempt_at = now() + make_interval(mins => least(60, (power(2, v_check.attempts - 1))::integer))
    where order_id = p_order_id;
  return 'queued';
end;
$$;

-- Decides on a receipt the bank returned.
create or replace function public.settle_payment_check(
  p_order_id uuid, p_lease_token uuid,
  p_provider_reference text, p_provider_status text, p_amount_minor bigint, p_currency text, p_paid_at timestamptz,
  p_payer_name text, p_receiver_name text, p_receiver_account text, p_note text
) returns text
language plpgsql security definer set search_path = public as $$
declare
  v_settings payment_checker_settings%rowtype;
  v_order purchase_orders%rowtype;
  v_check payment_checks%rowtype;
  v_account payment_methods%rowtype;
  v_ref text := upper(btrim(coalesce(p_provider_reference, '')));
  v_note text := regexp_replace(upper(coalesce(p_note, '')), '[^A-Z0-9]', '', 'g');
  v_note_matches boolean;
  v_reason text;
  v_outcome text;
begin
  -- Order first, then check: the same order as an administrator's approval.
  select * into v_order from purchase_orders where id = p_order_id for update;
  select * into v_check from payment_checks where order_id = p_order_id for update;
  if v_order.id is null or v_check.order_id is null or v_check.state <> 'checking'
     or p_lease_token is null or v_check.lease_token is distinct from p_lease_token then
    return 'lease_lost';
  end if;
  -- Taken for the whole decision: the switch and the daily count cannot move
  -- under it, and two approvals never count at once.
  select * into v_settings from payment_checker_settings for update;
  if v_settings.mode = 'off' then
    update payment_checks set state = 'queued', lease_token = null, lease_until = null, next_attempt_at = now()
      where order_id = p_order_id;
    return 'off';
  end if;
  select * into v_account from payment_methods where id = v_order.payment_method;
  v_note_matches := position(replace(v_order.reference, '-', '') in v_note) > 0;

  v_reason := case
    when v_order.status <> 'submitted' then 'taken_by_admin'
    when v_ref !~ '^[A-Z0-9]{8,30}$' then 'receipt_unreadable'
    -- Telebirr's receipt carries the number the student gave us. CBE's id is a
    -- random link, and its receipt carries the bank's own number.
    when v_order.payment_method = 'telebirr' and v_ref <> v_order.transaction_reference then 'wrong_receipt'
    when p_provider_status is distinct from 'COMPLETED' then 'not_completed'
    when p_currency is distinct from 'ETB' or v_order.currency <> 'ETB' then 'wrong_currency'
    when p_amount_minor is distinct from v_order.amount_minor then 'wrong_amount'
    when not payment_account_matches(v_order.payment_method, p_receiver_account, v_account.account_number) then 'wrong_receiver'
    when payment_name_key(p_receiver_name) = '' or payment_name_key(p_receiver_name) <> payment_name_key(v_account.account_name)
      then 'wrong_receiver_name'
    when p_paid_at is null or p_paid_at > now() + interval '10 minutes' then 'wrong_time'
    -- Money sent before the order existed was not sent for it.
    when p_paid_at < v_order.created_at - interval '10 minutes' then 'paid_before_order'
    when exists (select 1 from settled_transfers t where t.method = v_order.payment_method and t.provider_reference = v_ref)
      -- Approved by hand from the same receipt link, before its number was known.
      or exists (select 1 from purchase_orders o where o.id <> v_order.id and o.payment_method = v_order.payment_method
                   and o.transaction_reference = v_order.transaction_reference and o.status in ('approved', 'revoked'))
      then 'transfer_already_used'
    -- Two open orders quoting one transfer: a person decides whose it is,
    -- unless its note names this order.
    when not v_note_matches and exists (select 1 from payment_checks c join purchase_orders o on o.id = c.order_id
                  where c.method = v_order.payment_method and c.provider_reference = v_ref and c.order_id <> v_order.id
                    and o.status in ('submitted', 'under_review', 'approved', 'revoked'))
      then 'transfer_claimed_twice'
    when not v_note_matches and v_note ~ 'EUEE[23456789ABCDEFGHJKMNPQRSTUVWXYZ]{8}' then 'note_names_another_order'
    when not v_note_matches and v_settings.require_order_note then 'note_missing'
    when (select count(*) from purchase_orders o where o.decision_source = 'checker' and o.decided_at > now() - interval '24 hours')
           >= v_settings.daily_limit then 'daily_limit'
  end;
  v_outcome := case when v_reason is not null then 'needs_review' when v_settings.mode = 'shadow' then 'would_approve' else 'approved' end;

  update payment_checks set state = 'done', outcome = v_outcome, reason = v_reason, lease_token = null, lease_until = null,
         provider_reference = nullif(v_ref, ''), provider_status = left(p_provider_status, 40), amount_minor = p_amount_minor,
         paid_at = p_paid_at, payer_name = left(p_payer_name, 120), receiver_name = left(p_receiver_name, 120),
         receiver_account = left(p_receiver_account, 40), note_matches = v_note_matches, checked_at = now()
    where order_id = p_order_id;
  -- No payer name in the log, as for orders.
  perform content_audit_write('payment_check.' || v_outcome, 'payment_checks', v_order.reference, null,
    jsonb_build_object('reason', v_reason, 'mode', v_settings.mode, 'method', v_order.payment_method,
      'provider_reference', v_ref, 'amount_minor', p_amount_minor, 'paid_at', p_paid_at));

  if v_outcome = 'approved' then
    update purchase_orders set status = 'approved', decision_source = 'checker', decided_at = now(),
           verified_amount_minor = p_amount_minor, updated_at = now()
      where id = v_order.id;
    insert into user_entitlements (user_id, product_id, status, source_order_id, granted_at, granted_by)
      values (v_order.user_id, v_order.product_id, 'active', v_order.id, now(), null)
      on conflict (user_id, product_id) do update
        set status = 'active', source_order_id = excluded.source_order_id, granted_at = excluded.granted_at,
            granted_by = null, revoked_at = null, revoke_reason = null
        where user_entitlements.status <> 'active';
  end if;
  return v_outcome;
end;
$$;

revoke execute on function public.audit_payment_checker_settings() from public, anon, authenticated;
revoke execute on function public.queue_payment_check() from public, anon, authenticated;
revoke execute on function public.claim_settled_transfer() from public, anon, authenticated;
revoke execute on function public.payment_account_matches(text, text, text) from public, anon, authenticated;
revoke execute on function public.payment_name_key(text) from public, anon, authenticated;
revoke execute on function public.claim_payment_check(integer) from public, anon, authenticated;
revoke execute on function public.defer_payment_check(uuid, uuid, text) from public, anon, authenticated;
revoke execute on function public.settle_payment_check(uuid, uuid, text, text, bigint, text, timestamptz, text, text, text, text)
  from public, anon, authenticated;
grant execute on function public.claim_payment_check(integer) to service_role;
grant execute on function public.defer_payment_check(uuid, uuid, text) to service_role;
grant execute on function public.settle_payment_check(uuid, uuid, text, text, bigint, text, timestamptz, text, text, text, text)
  to service_role;
