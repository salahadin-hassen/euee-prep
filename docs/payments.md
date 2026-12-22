# Payments: provider-agnostic design

Decision 046. No provider is chosen and no real checkout is active. Only a development mock adapter exists. It is disabled in the database and refused on production deployments.

## Principles

1. **Only the server grants access.** It grants an entitlement only when it receives a provider event that is signature-verified, confirmed with the provider where the provider offers that, and matches an order in amount, currency, provider and reference.
2. **The client is never trusted** for amount, product, currency or status. The app sends only an idempotency key. The server fixes the amount from `products` when it creates the order.
3. **No secrets in the app or in the studio frontend.** Provider keys live only in Vercel server environment variables.
4. **Every step is recorded.** `purchase_orders` holds the state. `payment_events` holds every event received, with its result and a SHA-256 hash of the payload. Changes are written to the audit log.

## Order states

```
pending ──completed──▶ completed ──refunded──▶ refunded
   │                        └──────revoked───▶ revoked
   └──failed──▶ failed
```

- `completed` grants `all_papers_lifetime`.
- `refunded` and `revoked` revoke it, unless the user has another completed order.
- `failed` grants nothing. The app's next attempt uses a new idempotency key.
- Any other transition is recorded as `ignored_<status>` and changes nothing.

## Webhook handling (`POST /api/payments/webhook/{provider}`)

1. Look up the adapter by path. An unknown or disabled provider gets 404.
2. `verifyWebhook(rawBody, headers)` checks the provider's signature and timestamp tolerance and parses the payload. On failure it returns 400 and writes nothing.
3. `confirm(event)` asks the provider's API whether the transaction really happened, where the provider supports that. Otherwise it returns 400.
4. `apply_payment_event(...)` runs in one transaction:
   - a duplicate `(provider, provider_event_id)` returns `duplicate`;
   - an unknown order returns `unknown_order`, and the event is still recorded;
   - a provider or reference mismatch returns `provider_mismatch` or `reference_mismatch`;
   - an amount or currency mismatch returns `amount_mismatch`;
   - otherwise it moves the order and grants or revokes.
5. Return 200 with the result, so the provider stops retrying.

## What an adapter must provide (`lib/payments/provider.ts`)

```ts
interface PaymentProvider {
  id: string;            // matches payment_providers.id
  isTest: boolean;
  startCheckout(order): Promise<{ kind: "redirect"; url } | { kind: "mock"; message }>;
  verifyWebhook(rawBody, headers): Promise<VerifiedPaymentEvent | null>;
  confirm(event): Promise<boolean>;
}
```

## Requirements for choosing a provider

- It must support the chosen currency, and the payment methods students actually use (for example mobile money).
- It must sign its webhooks (HMAC or asymmetric) and include a timestamp or nonce.
- It must offer a server-side way to look up a transaction (for `confirm`).
- Each transaction must have a stable unique reference and event id.
- It must send refund and chargeback notifications, or offer an API for them.
- It needs a sandbox for testing.
- Its hosted checkout or redirect must work in the phone's browser, so the app holds no payment details. The app then needs `url_launcher` or a WebView to open `checkout.url`; this is not built yet, and the current build says it cannot open the payment page.
- Its fees, and its settlement to the business account, must be acceptable.

## The mock adapter (development only)

- `PAYMENTS_PROVIDER=mock` plus `MOCK_PAYMENTS_SECRET`, on a local studio only.
- `resolvePaymentProvider` refuses it when `VERCEL_ENV=production`.
- The `payment_providers` row for `mock` is seeded with `enabled=false`, so `create_purchase_order` refuses it unless someone enables it in a local or throwaway database.
- `tools/payments/mock-webhook.sh ORDER_ID completed AMOUNT CURRENCY` sends a signed event, and only to `http://localhost` or `127.0.0.1`.

## Refunds and manual revocation

- A provider refund event revokes automatically.
- A support case (chargeback, fraud) is handled with `select revoke_entitlement(user, 'all_papers_lifetime', 'reason')` from the SQL editor, by the service role. The reason is required and audited.
- The app picks up a revocation the next time it syncs: at launch when online, on "Check access again", or when a paid download is refused. Papers already on the phone then lock.

## Open decisions

Provider, price, currency, refund policy and record-keeping period.
