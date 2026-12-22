/**
 * Lifetime unlock: product info, orders, entitlement sync and payment webhooks
 * (docs/payments.md). Pure handlers; the routes under app/api adapt them.
 *
 * Trust rules:
 *   - The product, amount and currency are always the server's. The app sends
 *     only an idempotency key.
 *   - An entitlement is granted only by a provider event the adapter verified
 *     (and, for completions, confirmed), applied by apply_payment_event in the
 *     database. There is no endpoint where the app reports "payment succeeded".
 *   - Every POST refuses on read-only (preview) deployments.
 */

import { createHash } from "node:crypto";
import { bearerToken, LIFETIME_PRODUCT_ID, type VerifiedUser } from "./access-control.ts";
import { writeBlockedMessage } from "./deployment-mode.ts";
import { providerForWebhook, resolvePaymentProvider } from "./payments/registry.ts";
import type { VerifiedPaymentEvent } from "./payments/provider.ts";

type Env = Record<string, string | undefined>;

export interface ProductRow {
  id: string;
  title: string;
  active: boolean;
  price_minor: number | null;
  currency: string | null;
}

export interface OrderRow {
  id: string;
  status: string;
  amount_minor: number;
  currency: string;
  product_id: string;
  created_at?: string;
}

export interface EntitlementRow {
  product_id: string;
  status: string;
  granted_at: string;
  revoked_at: string | null;
}

export interface PurchaseDeps {
  resolveUser(token: string): Promise<VerifiedUser | null>;
  product(): Promise<ProductRow | null | { error: true }>;
  createOrder(userId: string, provider: string, idempotencyKey: string): Promise<
    { result: string; order?: OrderRow } | { error: true }
  >;
  orderForUser(orderId: string, userId: string): Promise<OrderRow | null | { error: true }>;
  entitlementsForUser(userId: string): Promise<EntitlementRow[] | { error: true }>;
  applyEvent(provider: string, event: VerifiedPaymentEvent, payloadSha256: string): Promise<string | { error: true }>;
}

export interface ApiResponse {
  status: number;
  body: Record<string, unknown>;
}

const isError = (v: unknown): v is { error: true } =>
  typeof v === "object" && v !== null && (v as { error?: unknown }).error === true;

async function signedInUser(headers: Headers, deps: PurchaseDeps): Promise<VerifiedUser | ApiResponse> {
  const token = bearerToken(headers);
  if (!token) return { status: 401, body: { error: "Sign in first." } };
  const user = await deps.resolveUser(token);
  if (!user) return { status: 401, body: { error: "Your sign-in has expired. Sign in again." } };
  return user;
}

/** GET /api/purchases/product: what the unlock costs, and whether it can be bought now. */
export async function handleProduct(deps: PurchaseDeps, env: Env = process.env): Promise<ApiResponse> {
  const product = await deps.product();
  if (isError(product)) return { status: 502, body: { error: "Could not load the product." } };
  const provider = resolvePaymentProvider(env);
  const priced = Boolean(product?.active && product.price_minor && product.currency);
  return {
    status: 200,
    body: {
      product_id: LIFETIME_PRODUCT_ID,
      title: product?.title ?? "All papers, lifetime access",
      one_time: true,
      lifetime: true,
      price_minor: priced ? product!.price_minor : null,
      currency: priced ? product!.currency : null,
      available: priced && provider.provider !== null,
      test_mode: provider.provider?.isTest ?? false,
    },
  };
}

const IDEMPOTENCY_KEY = /^[A-Za-z0-9-]{8,100}$/;

/** POST /api/purchases {idempotency_key}: creates (or returns) the order and starts checkout. */
export async function handleCreatePurchase(
  headers: Headers,
  body: unknown,
  deps: PurchaseDeps,
  env: Env = process.env,
): Promise<ApiResponse> {
  const blocked = writeBlockedMessage(env);
  if (blocked) return { status: 403, body: { error: blocked } };

  const user = await signedInUser(headers, deps);
  if ("status" in user) return user;

  const key = (body as { idempotency_key?: unknown } | null)?.idempotency_key;
  if (typeof key !== "string" || !IDEMPOTENCY_KEY.test(key)) {
    return { status: 400, body: { error: "A valid idempotency_key is required." } };
  }

  const resolved = resolvePaymentProvider(env);
  if (!resolved.provider) {
    return { status: 503, body: { error: "Purchases are not available yet.", reason: "no_provider" } };
  }

  const created = await deps.createOrder(user.id, resolved.provider.id, key);
  if (isError(created)) return { status: 502, body: { error: "Could not create the order." } };
  switch (created.result) {
    case "created":
    case "existing": {
      const order = created.order!;
      const checkout = await resolved.provider.startCheckout({
        orderId: order.id,
        amountMinor: order.amount_minor,
        currency: order.currency,
        productId: LIFETIME_PRODUCT_ID,
      });
      return {
        status: created.result === "created" ? 201 : 200,
        body: {
          order_id: order.id,
          status: order.status,
          amount_minor: order.amount_minor,
          currency: order.currency,
          product_id: LIFETIME_PRODUCT_ID,
          test_mode: resolved.provider.isTest,
          checkout,
        },
      };
    }
    case "already_owned":
      return { status: 409, body: { error: "You already have lifetime access.", reason: "already_owned" } };
    case "not_for_sale":
    case "provider_disabled":
      return { status: 503, body: { error: "Purchases are not available yet.", reason: created.result } };
    case "idempotency_conflict":
      return { status: 409, body: { error: "This request was already used for a different order.", reason: created.result } };
    default:
      return { status: 500, body: { error: "Could not create the order." } };
  }
}

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;

/** GET /api/purchases/{id}: the caller's own order only. */
export async function handleOrderStatus(headers: Headers, orderId: string, deps: PurchaseDeps): Promise<ApiResponse> {
  const user = await signedInUser(headers, deps);
  if ("status" in user) return user;
  if (!UUID.test(orderId)) return { status: 404, body: { error: "No such order." } };
  const order = await deps.orderForUser(orderId, user.id);
  if (isError(order)) return { status: 502, body: { error: "Could not load the order." } };
  if (!order) return { status: 404, body: { error: "No such order." } };
  return { status: 200, body: { order_id: order.id, status: order.status } };
}

/** GET /api/me/entitlements: server truth for the signed-in account. */
export async function handleEntitlements(headers: Headers, deps: PurchaseDeps): Promise<ApiResponse> {
  const user = await signedInUser(headers, deps);
  if ("status" in user) return user;
  const rows = await deps.entitlementsForUser(user.id);
  if (isError(rows)) return { status: 502, body: { error: "Could not load your access." } };
  return {
    status: 200,
    body: {
      user: { id: user.id, email: user.email },
      entitlements: rows.map((r) => ({
        product_id: r.product_id,
        status: r.status,
        granted_at: r.granted_at,
        revoked_at: r.revoked_at,
      })),
    },
  };
}

/**
 * POST /api/payments/webhook/{provider}. Unverifiable requests are refused
 * before any database write. Duplicates answer 200 so providers stop retrying.
 */
export async function handleWebhook(
  pathProvider: string,
  rawBody: string,
  headers: Headers,
  deps: PurchaseDeps,
  env: Env = process.env,
): Promise<ApiResponse> {
  const blocked = writeBlockedMessage(env);
  if (blocked) return { status: 403, body: { error: blocked } };

  const provider = providerForWebhook(pathProvider, env);
  if (!provider) return { status: 404, body: { error: "Unknown payment provider." } };

  const event = provider.verifyWebhook(rawBody, headers);
  if (!event) return { status: 400, body: { error: "Signature verification failed." } };
  if (event.outcome === "completed" && !(await provider.confirm(event))) {
    return { status: 400, body: { error: "The provider did not confirm this transaction." } };
  }

  const sha = createHash("sha256").update(rawBody).digest("hex");
  const result = await deps.applyEvent(provider.id, event, sha);
  if (isError(result)) return { status: 500, body: { error: "Could not record the event." } };
  return { status: 200, body: { result } };
}

/** Real dependencies over a service-role Supabase client. */
// eslint-disable-next-line @typescript-eslint/no-explicit-any
export function supabasePurchaseDeps(supabase: any, resolveUser: PurchaseDeps["resolveUser"]): PurchaseDeps {
  return {
    resolveUser,
    async product() {
      const { data, error } = await supabase.from("products").select("id, title, active, price_minor, currency")
        .eq("id", LIFETIME_PRODUCT_ID).maybeSingle();
      return error ? { error: true } : data;
    },
    async createOrder(userId, provider, key) {
      const { data, error } = await supabase.rpc("create_purchase_order", {
        p_user_id: userId, p_product_id: LIFETIME_PRODUCT_ID, p_provider: provider, p_idempotency_key: key,
      });
      const row = Array.isArray(data) ? data[0] : data;
      if (error || !row) return { error: true };
      return {
        result: row.result,
        order: row.order_id
          ? { id: row.order_id, status: row.status, amount_minor: Number(row.amount_minor), currency: row.currency, product_id: LIFETIME_PRODUCT_ID }
          : undefined,
      };
    },
    async orderForUser(orderId, userId) {
      const { data, error } = await supabase.from("purchase_orders")
        .select("id, status, amount_minor, currency, product_id")
        .eq("id", orderId).eq("user_id", userId).maybeSingle();
      return error ? { error: true } : data;
    },
    async entitlementsForUser(userId) {
      const { data, error } = await supabase.from("user_entitlements")
        .select("product_id, status, granted_at, revoked_at").eq("user_id", userId);
      return error ? { error: true } : (data ?? []);
    },
    async applyEvent(provider, event, sha) {
      const { data, error } = await supabase.rpc("apply_payment_event", {
        p_provider: provider,
        p_provider_event_id: event.eventId,
        p_order_id: event.orderId,
        p_provider_reference: event.providerReference,
        p_outcome: event.outcome,
        p_amount_minor: event.amountMinor,
        p_currency: event.currency,
        p_payload_sha256: sha,
      });
      return error || typeof data !== "string" ? { error: true } : data;
    },
  };
}
