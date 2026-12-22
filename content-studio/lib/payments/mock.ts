/**
 * Development-only payment adapter. Moves no money.
 *
 * Webhooks carry `X-Mock-Signature: t=<unix seconds>,v1=<hex HMAC-SHA256>`
 * over `${t}.${body}` with MOCK_PAYMENTS_SECRET, the same shape many real
 * providers use, so the verification path is exercised end to end.
 *
 * It can never run in production: registry.ts refuses it when VERCEL_ENV is
 * "production", and the database seeds the 'mock' provider disabled.
 */

import { createHmac, timingSafeEqual } from "node:crypto";
import type { PaymentProvider, VerifiedPaymentEvent } from "./provider.ts";

export const MOCK_SIGNATURE_TOLERANCE_SECONDS = 300;

export function mockSignature(secret: string, body: string, timestamp: number): string {
  const mac = createHmac("sha256", secret).update(`${timestamp}.${body}`).digest("hex");
  return `t=${timestamp},v1=${mac}`;
}

const OUTCOMES = new Set(["completed", "failed", "refunded", "revoked"]);

export function createMockProvider(secret: string): PaymentProvider {
  if (secret.length < 16) throw new Error("MOCK_PAYMENTS_SECRET must be at least 16 characters");
  return {
    id: "mock",
    isTest: true,
    async startCheckout() {
      return {
        kind: "mock",
        message: "Development payment. No money moves. Complete it with tools/payments/mock-webhook.sh.",
      };
    },
    verifyWebhook(rawBody, headers, nowMs = Date.now()) {
      const header = headers.get("x-mock-signature") ?? "";
      const match = /^t=(\d{9,12}),v1=([0-9a-f]{64})$/.exec(header);
      if (!match) return null;
      const timestamp = Number(match[1]);
      if (Math.abs(nowMs / 1000 - timestamp) > MOCK_SIGNATURE_TOLERANCE_SECONDS) return null;
      const expected = Buffer.from(mockSignature(secret, rawBody, timestamp).split("v1=")[1], "hex");
      const given = Buffer.from(match[2], "hex");
      if (expected.length !== given.length || !timingSafeEqual(expected, given)) return null;

      let body: Record<string, unknown>;
      try {
        body = JSON.parse(rawBody);
      } catch {
        return null;
      }
      const event: VerifiedPaymentEvent = {
        eventId: String(body.event_id ?? ""),
        orderId: String(body.order_id ?? ""),
        providerReference: typeof body.reference === "string" ? body.reference : null,
        outcome: body.outcome as VerifiedPaymentEvent["outcome"],
        amountMinor: typeof body.amount_minor === "number" ? body.amount_minor : null,
        currency: typeof body.currency === "string" ? body.currency : null,
      };
      if (!/^[A-Za-z0-9_-]{4,100}$/.test(event.eventId)) return null;
      if (!/^[0-9a-f-]{36}$/.test(event.orderId)) return null;
      if (!OUTCOMES.has(event.outcome)) return null;
      return event;
    },
    async confirm() {
      return true;
    },
  };
}
