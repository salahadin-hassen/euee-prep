/**
 * Payment provider contract (docs/payments.md).
 *
 * No real provider is integrated. A provider adapter must:
 *   1. start a checkout for an order the server created (the amount and
 *      currency come from the order, never from the app);
 *   2. verify every webhook cryptographically (signature + timestamp) and
 *      return null for anything it cannot verify;
 *   3. where the provider offers it, confirm the transaction with the
 *      provider's own API before the server trusts a "completed" event.
 *
 * The server turns a verified event into an entitlement only through the
 * database function apply_payment_event, which is idempotent per
 * (provider, event id) and checks the amount and currency against the order.
 */

export type PaymentOutcome = "completed" | "failed" | "refunded" | "revoked";

/** An event the adapter has verified came from the provider. */
export interface VerifiedPaymentEvent {
  eventId: string;
  orderId: string;
  providerReference: string | null;
  outcome: PaymentOutcome;
  amountMinor: number | null;
  currency: string | null;
}

export interface OrderForCheckout {
  orderId: string;
  amountMinor: number;
  currency: string;
  productId: string;
}

/** What the app shows or opens to pay. Provider-specific, never secret. */
export type CheckoutInstructions =
  | { kind: "redirect"; url: string }
  | { kind: "mock"; message: string };

export interface PaymentProvider {
  readonly id: string;
  /** True for adapters that move no money. Never allowed in production. */
  readonly isTest: boolean;
  startCheckout(order: OrderForCheckout): Promise<CheckoutInstructions>;
  /** Verifies the raw webhook; null when the signature or timestamp fails. */
  verifyWebhook(rawBody: string, headers: Headers, nowMs?: number): VerifiedPaymentEvent | null;
  /**
   * Re-checks a verified "completed" event with the provider's API, where one
   * exists. Returns false if the provider does not confirm it.
   */
  confirm(event: VerifiedPaymentEvent): Promise<boolean>;
}
