#!/usr/bin/env bash
# Development only: sends a signed mock-provider webhook to a LOCAL studio, the
# way a real provider would, to finish a test purchase. The studio refuses the
# mock provider on production deployments, and the database seeds it disabled.
#
#   MOCK_PAYMENTS_SECRET=... bash tools/payments/mock-webhook.sh ORDER_ID completed 50000 ETB [STUDIO_URL]
#   MOCK_PAYMENTS_SECRET=... bash tools/payments/mock-webhook.sh ORDER_ID refunded
set -euo pipefail
order="${1:?order id}"; outcome="${2:?completed|failed|refunded|revoked}"
amount="${3:-null}"; currency="${4:-}"; url="${5:-http://localhost:3000}"
case "$url" in http://localhost*|http://127.0.0.1*) ;; *) echo "refusing: mock webhooks go to a local studio only" >&2; exit 2 ;; esac
secret="${MOCK_PAYMENTS_SECRET:?set MOCK_PAYMENTS_SECRET}"
cur=$([ -n "$currency" ] && printf '"%s"' "$currency" || echo null)
body=$(printf '{"event_id":"mock_%s","order_id":"%s","reference":"mock-ref-%s","outcome":"%s","amount_minor":%s,"currency":%s}' \
  "$(date +%s%N)" "$order" "$order" "$outcome" "$amount" "$cur")
t=$(date +%s)
sig=$(printf '%s.%s' "$t" "$body" | openssl dgst -sha256 -hmac "$secret" -r | cut -d' ' -f1)
curl -s -X POST "$url/api/payments/webhook/mock" -H 'content-type: application/json' \
  -H "x-mock-signature: t=$t,v1=$sig" --data "$body"; echo
