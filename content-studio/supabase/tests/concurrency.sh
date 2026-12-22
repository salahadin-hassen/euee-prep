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
echo "all concurrency checks passed"
