/**
 * Which payment adapter this deployment uses: PAYMENTS_PROVIDER.
 *
 * Today the only adapter is the development "mock". It is refused on any
 * production deployment, whatever the environment says, so a mistaken
 * setting can never create entitlements without payment. With no provider,
 * purchases answer "not available yet".
 */

import { createMockProvider } from "./mock.ts";
import type { PaymentProvider } from "./provider.ts";

type Env = Record<string, string | undefined>;

export type ProviderResolution =
  | { provider: PaymentProvider }
  | { provider: null; reason: string };

export function resolvePaymentProvider(env: Env = process.env): ProviderResolution {
  const id = env.PAYMENTS_PROVIDER?.trim();
  if (!id) return { provider: null, reason: "No payment provider is configured." };
  if (id === "mock") {
    if (env.VERCEL_ENV === "production") {
      return { provider: null, reason: "The mock payment provider is refused in production." };
    }
    if (!env.MOCK_PAYMENTS_SECRET) {
      return { provider: null, reason: "MOCK_PAYMENTS_SECRET is not set." };
    }
    return { provider: createMockProvider(env.MOCK_PAYMENTS_SECRET) };
  }
  return { provider: null, reason: `Unknown payment provider "${id}".` };
}

/** The provider for a webhook path, only if it is the configured one. */
export function providerForWebhook(pathProvider: string, env: Env = process.env): PaymentProvider | null {
  const resolved = resolvePaymentProvider(env);
  if (!resolved.provider || resolved.provider.id !== pathProvider) return null;
  return resolved.provider;
}
