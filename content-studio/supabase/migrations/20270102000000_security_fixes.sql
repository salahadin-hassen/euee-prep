-- Three rules from the security review of January 2027 (Decision 067).
--
--   1. One transfer is one transfer, with or without dashes in its number.
--   2. A CBE transfer reported by its receipt link is approved by hand only
--      under the bank's own FT number, so the link and the number of one
--      transfer cannot unlock two accounts.
--   3. An administrator who has not entered the authenticator code is not an
--      administrator for any rule in the database, drafts included.
--
-- Deploy order: the studio that asks for the code must be live (it is the one
-- 20270101000000 needs). The admin site can follow: until then it cannot
-- approve a CBE receipt link by hand, and nothing else changes.

-- ── 1. Dashes ──────────────────────────────────────────────────────────────
-- Two spellings of one transfer already recorded: the earliest keeps it.
delete from public.settled_transfers t using public.settled_transfers e
  where e.method = t.method and e.order_id <> t.order_id
    and replace(e.provider_reference, '-', '') = replace(t.provider_reference, '-', '')
    and (e.settled_at, e.order_id) < (t.settled_at, t.order_id);
update public.settled_transfers set provider_reference = replace(provider_reference, '-', '')
  where provider_reference like '%-%';
alter table public.settled_transfers add constraint settled_transfers_no_dashes check (provider_reference !~ '-');

-- ── 2. The bank's own number ───────────────────────────────────────────────
-- Typed by the administrator from the account statement. Not granted to students.
alter table public.purchase_orders
  add column bank_reference text check (bank_reference is null or bank_reference ~ '^FT[A-Z0-9]{10}$');

-- Unchanged from 20261227000000 except v_ref.
create or replace function public.claim_settled_transfer()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_ref text := replace(coalesce((select c.provider_reference from payment_checks c where c.order_id = new.id),
    new.bank_reference, new.transaction_reference), '-', '');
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

-- Unchanged from 20261223000000 except p_bank_reference. Dropped first: two
-- versions side by side would make a call with three arguments ambiguous.
drop function public.approve_payment(uuid, bigint, text);
create function public.approve_payment(p_order_id uuid, p_verified_amount_minor bigint, p_note text default null, p_bank_reference text default null)
returns text language plpgsql security definer set search_path = public as $$
declare
  v_admin uuid := public.require_payment_admin();
  v_order purchase_orders%rowtype;
  v_bank text := upper(regexp_replace(coalesce(p_bank_reference, ''), '[\s-]', '', 'g'));
begin
  select * into v_order from purchase_orders where id = p_order_id for update;
  if not found then return 'not_found'; end if;
  if v_order.status = 'approved' then return 'already_approved'; end if;
  if v_order.status not in ('submitted', 'under_review') then return 'invalid_state'; end if;
  if v_order.user_id = v_admin then return 'own_order'; end if;
  if p_verified_amount_minor is distinct from v_order.amount_minor then return 'amount_mismatch'; end if;
  -- A receipt link names no transfer. Either the checker read the number on the
  -- receipt, or the administrator copies it from the statement.
  if v_order.payment_method = 'cbe' and replace(v_order.transaction_reference, '-', '') !~ '^FT[A-Z0-9]{10}$'
     and not exists (select 1 from payment_checks where order_id = v_order.id and provider_reference is not null) then
    if v_bank !~ '^FT[A-Z0-9]{10}$' then return 'bank_number_needed'; end if;
  else
    v_bank := null;
  end if;
  update purchase_orders set status = 'approved', decided_by = v_admin, decided_at = now(),
         reviewer_id = coalesce(reviewer_id, v_admin), verified_amount_minor = p_verified_amount_minor,
         admin_note = nullif(btrim(coalesce(p_note, '')), ''), bank_reference = v_bank, updated_at = now()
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
revoke execute on function public.approve_payment(uuid, bigint, text, text) from public, anon, service_role;
grant execute on function public.approve_payment(uuid, bigint, text, text) to authenticated;

-- ── 3. The second sign-in step, everywhere ─────────────────────────────────
-- Every administrator rule calls this one function, so asking here covers the
-- drafts, their pictures and functions, and any rule written later. Reading
-- one's own profile does not use it, so signing in still works.
create or replace function public.is_admin_or_owner()
returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(auth.jwt() ->> 'aal', '') = 'aal2' and exists (
    select 1 from public.profiles
    where id = (select auth.uid()) and role in ('owner', 'admin')
  );
$$;
