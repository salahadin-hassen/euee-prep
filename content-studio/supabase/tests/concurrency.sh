#!/usr/bin/env bash
# Payment races with two real database sessions (finding PAY-1 evidence).
# Run by run.sh after access.sql, which leaves a price and an enabled
# Telebirr method in place. Usage: concurrency.sh <psql args...>
set -euo pipefail
PSQL=("$@")
TMPDIR_CONC="${TMPDIR_CONC:?}"
q() { "${PSQL[@]}" -d studio -At -c "$1"; }

ADMIN_A=00000000-0000-0000-0000-0000000c0aa1
ADMIN_B=00000000-0000-0000-0000-0000000c0aa2
S3=00000000-0000-0000-0000-0000000c0d03
S4=00000000-0000-0000-0000-0000000c0d04
S5=00000000-0000-0000-0000-0000000c0d05
q "insert into auth.users (id, email) values ('$ADMIN_A', 'conc-admin-a@test'), ('$ADMIN_B', 'conc-admin-b@test');
   update public.profiles set role = 'admin' where id in ('$ADMIN_A', '$ADMIN_B');
   insert into auth.users (id, email, raw_app_meta_data) values
     ('$S3', 'conc-s3@test', '{\"account_type\":\"student\"}'),
     ('$S4', 'conc-s4@test', '{\"account_type\":\"student\"}'),
     ('$S5', 'conc-s5@test', '{\"account_type\":\"student\"}');" >/dev/null

as_service="set role service_role; set request.jwt.claim.role = 'service_role';"
as_admin() { echo "set role authenticated; set request.jwt.claim.role = 'authenticated'; set request.jwt.claim.sub = '$1';"; }
order_for() { q "$as_service select order_id from public.create_purchase_order('$1', 'all_papers_lifetime', 'conc-$1');" | tail -1; }
fail() { echo "FAILED $1"; exit 1; }

# Race 1: two admins approve the same order at the same moment.
O3=$(order_for $S3)
q "$as_service select public.submit_payment('$S3', '$O3', 'telebirr', 'CONC001', 50000, now(), null);" >/dev/null
"${PSQL[@]}" -d studio -At -c "$(as_admin $ADMIN_A) begin; select public.approve_payment('$O3', 50000); select pg_sleep(2); commit;" > "$TMPDIR_CONC/a" &
sleep 0.5
B=$("${PSQL[@]}" -d studio -At -c "$(as_admin $ADMIN_B) select public.approve_payment('$O3', 50000);" | tail -1)
wait
A=$(grep -E '^[a-z_]+$' "$TMPDIR_CONC/a" | head -1)
[ "$A" = approved ] || fail "first admin's approval: got '$A'"
[ "$B" = already_approved ] || fail "the concurrent approval must wait and see the first: got '$B'"
n=$(q "select count(*) from public.user_entitlements where user_id = '$S3'")
[ "$n" = 1 ] || fail "one entitlement after two concurrent approvals: got $n"
by=$(q "select decided_by from public.purchase_orders where id = '$O3'")
[ "$by" = "$ADMIN_A" ] || fail "decided by the first admin"
echo "ok  two concurrent approvals: one entitlement, the second sees already_approved"

# Race 2: two students claim the same transaction reference at the same moment.
O4=$(order_for $S4); O5=$(order_for $S5)
"${PSQL[@]}" -d studio -At -c "$as_service begin; select public.submit_payment('$S4', '$O4', 'telebirr', 'CONC002', 50000, now(), null); select pg_sleep(2); commit;" > "$TMPDIR_CONC/c" &
sleep 0.5
D=$("${PSQL[@]}" -d studio -At -c "$as_service select public.submit_payment('$S5', '$O5', 'telebirr', 'CONC002', 50000, now(), null);" 2>&1 | grep -m1 -E "^[a-z_]+$|ERROR" || true)
wait
C=$(grep -E '^[a-z_]+$' "$TMPDIR_CONC/c" | head -1)
[ "$C" = submitted ] || fail "first submission: got '$C'"
case "$D" in
  reference_in_use|*purchase_orders_txn_once*) ;;
  *) fail "the second claim of one reference must be refused: got '$D'" ;;
esac
n=$(q "select count(*) from public.purchase_orders where transaction_reference = 'CONC002'")
[ "$n" = 1 ] || fail "one order holds the reference: got $n"
echo "ok  two concurrent claims of one transfer: one order holds it, the other is refused ($D)"

# Races 3 and 4: the payment checker (Decision 055).
S6=00000000-0000-0000-0000-0000000c0d06
S7=00000000-0000-0000-0000-0000000c0d07
S8=00000000-0000-0000-0000-0000000c0d08
q "insert into auth.users (id, email, raw_app_meta_data) select u::uuid, 'conc-' || u || '@test', '{\"account_type\":\"student\"}'
     from unnest(array['$S6', '$S7', '$S8']) u;
   update public.payment_checker_settings set mode = 'on', daily_limit = 1000, require_order_note = false;" >/dev/null
# lease <order>: claims that order's check; settle <order> <lease> <bank number> <account>
lease() {
  q "update public.payment_checks set next_attempt_at = now() + interval '1 day' where state = 'queued' and order_id <> '$1';" >/dev/null
  q "$as_service select lease_token from public.claim_payment_check(600);" | tail -1
}
settle() { echo "select public.settle_payment_check('$1', '$2', '$3', 'COMPLETED', 50000, 'ETB', now(), null, 'Test Account', '$4', null);"; }

# Race 3: one CBE transfer, quoted by two students under two receipt ids, settled together.
O6=$(order_for $S6); O7=$(order_for $S7)
q "$as_service select public.submit_payment('$S6', '$O6', 'cbe', 'v2-concurrentOne0001', 50000, now(), null);" >/dev/null
L6=$(lease "$O6")
q "$as_service select public.submit_payment('$S7', '$O7', 'cbe', 'v2-concurrentTwo0002', 50000, now(), null);" >/dev/null
L7=$(lease "$O7")
"${PSQL[@]}" -d studio -At -c "$as_service begin; $(settle "$O6" "$L6" FTCONC000001 '1****6171') select pg_sleep(1); commit;" > "$TMPDIR_CONC/e" &
sleep 0.4
F=$("${PSQL[@]}" -d studio -At -c "$as_service $(settle "$O7" "$L7" FTCONC000001 '1****6171')" | tail -1)
wait
E=$(grep -E '^[a-z_]+$' "$TMPDIR_CONC/e" | head -1)
[ "$E $F" = "approved needs_review" ] || fail "one transfer settled twice at once: got '$E' and '$F'"
echo "ok  one transfer settled by two checks at once unlocks one order"

# Race 4: an admin approves while the checker settles the same order.
O8=$(order_for $S8)
q "$as_service select public.submit_payment('$S8', '$O8', 'telebirr', 'CONCADMIN1', 50000, now(), null);" >/dev/null
L8=$(lease "$O8")
"${PSQL[@]}" -d studio -At -c "$(as_admin $ADMIN_A) begin; select public.approve_payment('$O8', 50000); select pg_sleep(1); commit;" > "$TMPDIR_CONC/g" &
sleep 0.4
H=$("${PSQL[@]}" -d studio -At -c "$as_service $(settle "$O8" "$L8" CONCADMIN1 '2519****0000')" | tail -1)
wait
G=$(grep -E '^[a-z_]+$' "$TMPDIR_CONC/g" | head -1)
n=$(q "select count(*) || ':' || max(o.decision_source) from public.user_entitlements e join public.purchase_orders o on o.id = e.source_order_id where e.user_id = '$S8'")
[ "$G $H $n" = "approved needs_review 1:admin" ] || fail "admin and checker at once: got '$G', '$H', '$n'"
echo "ok  an admin and the checker at once: one approval, the admin's"
echo "all concurrency checks passed"
