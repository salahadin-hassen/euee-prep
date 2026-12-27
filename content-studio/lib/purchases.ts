/**
 * Lifetime unlock by manual Telebirr / CBE transfer (docs/payments.md). Pure
 * handlers; the routes under app/api adapt them.
 *
 * Trust rules:
 *   - Product, price, currency and payment accounts are the server's. The app
 *     sends only an idempotency key to create an order.
 *   - The student reports a transfer (method, reference, amount, date, payer
 *     name). That moves the order to "submitted" and grants nothing.
 *   - An order is approved by a signed-in administrator who found the money in
 *     the real account, or by the payment checker from the bank's own receipt
 *     (docs/payment-checker.md). Both are decided in the database. No endpoint
 *     here can approve.
 *   - Every POST refuses on read-only (preview) deployments.
 */

import { AUTH_UNAVAILABLE, bearerToken, deviceHash, LIFETIME_PRODUCT_ID, OTHER_PHONE, supabaseHoldsPhone, type HoldsPhone, type VerifiedUser } from "./access-control.ts";
import { writeBlockedMessage } from "./deployment-mode.ts";
import { referenceFromInput } from "./payment-checker/receipts.ts";

type Env = Record<string, string | undefined>;

export interface ProductRow {
  id: string;
  title: string;
  active: boolean;
  price_minor: number | null;
  currency: string | null;
}

export interface PaymentMethodRow {
  id: string;
  display_name: string;
  account_name: string | null;
  account_number: string | null;
  instructions: string | null;
  enabled: boolean;
  sort_order: number;
}

/** The student's view of an order: never the admin's note or identity. */
export interface OrderRow {
  id: string;
  reference: string;
  status: string;
  amount_minor: number;
  currency: string;
  payment_method: string | null;
  transaction_reference: string | null;
  declared_amount_minor: number | null;
  paid_at: string | null;
  submitted_at: string | null;
  rejection_reason: string | null;
  created_at: string;
}

export interface EntitlementRow {
  product_id: string;
  status: string;
  granted_at: string;
  revoked_at: string | null;
}

export interface Submission {
  method: string;
  transactionReference: string;
  declaredAmountMinor: number;
  paidAt: string;
  payerName: string | null;
}

type Failure = { error: true };

export interface PurchaseDeps {
  resolveUser(token: string): Promise<VerifiedUser | null | { error: true }>;
  holdsPhone: HoldsPhone;
  product(): Promise<ProductRow | null | Failure>;
  paymentMethods(): Promise<PaymentMethodRow[] | Failure>;
  createOrder(userId: string, idempotencyKey: string): Promise<{ result: string; orderId: string | null } | Failure>;
  orderForUser(orderId: string, userId: string): Promise<OrderRow | null | Failure>;
  submitPayment(userId: string, orderId: string, submission: Submission): Promise<string | Failure>;
  cancelOrder(userId: string, orderId: string): Promise<string | Failure>;
  entitlementsForUser(userId: string): Promise<EntitlementRow[] | Failure>;
  /** true = allowed. Must fail closed. */
  rateLimit(bucket: string, key: string, limit: number, windowSeconds: number): Promise<boolean>;
}

export interface ApiResponse {
  status: number;
  body: Record<string, unknown>;
}

export const PURCHASE_LIMITS = {
  ordersPerUserPerHour: 10,
  submissionsPerUserPerHour: 10,
} as const;

const isError = (v: unknown): v is Failure =>
  typeof v === "object" && v !== null && (v as { error?: unknown }).error === true;

const TOO_MANY = { status: 429, body: { error: "Too many attempts. Try again later." } };
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const IDEMPOTENCY_KEY = /^[A-Za-z0-9-]{8,100}$/;
const METHOD = /^[a-z0-9_]{1,40}$/;

async function signedInUser(headers: Headers, deps: PurchaseDeps): Promise<VerifiedUser | ApiResponse> {
  const token = bearerToken(headers);
  if (!token) return { status: 401, body: { error: "Sign in first." } };
  const user = await deps.resolveUser(token);
  if (!user) return { status: 401, body: { error: "Your sign-in has expired. Sign in again." } };
  if ("error" in user) return { status: 503, body: { error: AUTH_UNAVAILABLE } };
  if (!user.isStudent) return { status: 403, body: { error: "Use a student account to buy." } };
  const phone = deviceHash(headers);
  const holds = phone ? await deps.holdsPhone(user.id, phone) : false;
  if (isError(holds)) return { status: 503, body: { error: AUTH_UNAVAILABLE } };
  if (!holds) return { status: 403, body: { error: OTHER_PHONE, reason: "other_phone" } };
  return user;
}

/** Methods a student can pay with: enabled and complete. */
export function usableMethods(rows: PaymentMethodRow[]) {
  return rows
    .filter((m) => m.enabled && m.account_name && m.account_number)
    .sort((a, b) => a.sort_order - b.sort_order)
    .map((m) => ({
      id: m.id,
      display_name: m.display_name,
      account_name: m.account_name,
      account_number: m.account_number,
      instructions: m.instructions,
    }));
}

/**
 * GET /api/purchases/product: price and where to pay. `available` is false,
 * and no payment details are shown, until both a price and at least one
 * complete payment method are set.
 */
export async function handleProduct(deps: PurchaseDeps): Promise<ApiResponse> {
  const [product, methods] = await Promise.all([deps.product(), deps.paymentMethods()]);
  if (isError(product) || isError(methods)) return { status: 502, body: { error: "Could not load the product." } };
  const priced = Boolean(product?.active && product.price_minor && product.currency);
  const usable = usableMethods(methods);
  const available = priced && usable.length > 0;
  return {
    status: 200,
    body: {
      product_id: LIFETIME_PRODUCT_ID,
      title: product?.title ?? "All papers, lifetime access",
      one_time: true,
      lifetime: true,
      price_minor: priced ? product!.price_minor : null,
      currency: priced ? product!.currency : null,
      available,
      payment_methods: available ? usable : [],
    },
  };
}

function orderView(order: OrderRow) {
  return {
    order_id: order.id,
    reference: order.reference,
    status: order.status,
    amount_minor: Number(order.amount_minor),
    currency: order.currency,
    payment_method: order.payment_method,
    transaction_reference: order.transaction_reference,
    declared_amount_minor: order.declared_amount_minor === null ? null : Number(order.declared_amount_minor),
    paid_at: order.paid_at,
    submitted_at: order.submitted_at,
    rejection_reason: order.rejection_reason,
    created_at: order.created_at,
  };
}

/** POST /api/purchases {idempotency_key}: creates the order, or returns the open one. */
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
  if (!(await deps.rateLimit("purchase_order_user", user.id, PURCHASE_LIMITS.ordersPerUserPerHour, 3600))) return TOO_MANY;

  const created = await deps.createOrder(user.id, key);
  if (isError(created)) return { status: 502, body: { error: "Could not create the order." } };
  switch (created.result) {
    case "created":
    case "existing": {
      const order = await deps.orderForUser(created.orderId!, user.id);
      if (isError(order) || !order) return { status: 502, body: { error: "Could not load the order." } };
      return { status: created.result === "created" ? 201 : 200, body: orderView(order) };
    }
    case "already_owned":
      return { status: 409, body: { error: "You already have lifetime access.", reason: "already_owned" } };
    case "not_for_sale":
    case "no_payment_method":
    case "unknown_product":
      return { status: 503, body: { error: "The order could not be started. Try again later.", reason: created.result } };
    case "idempotency_conflict":
      return { status: 409, body: { error: "This request was already used.", reason: created.result } };
    default:
      return { status: 500, body: { error: "Could not create the order." } };
  }
}

/** GET /api/purchases/{id}: the caller's own order only. */
export async function handleOrderStatus(headers: Headers, orderId: string, deps: PurchaseDeps): Promise<ApiResponse> {
  const user = await signedInUser(headers, deps);
  if ("status" in user) return user;
  if (!UUID.test(orderId)) return { status: 404, body: { error: "No such order." } };
  const order = await deps.orderForUser(orderId, user.id);
  if (isError(order)) return { status: 502, body: { error: "Could not load the order." } };
  if (!order) return { status: 404, body: { error: "No such order." } };
  return { status: 200, body: orderView(order) };
}

const SUBMIT_ERRORS: Record<string, [number, string]> = {
  not_found: [404, "No such order."],
  invalid_state: [409, "This order has already been reported or closed."],
  invalid_method: [400, "Choose one of the payment methods shown."],
  invalid_reference: [400, "Enter the transaction reference from your receipt (letters and numbers)."],
  invalid_amount: [400, "Enter the amount you sent."],
  invalid_date: [400, "Enter when you sent the money."],
  invalid_payer: [400, "Enter the name the payment was sent from, or leave it empty."],
  reference_in_use: [409, "That transaction reference has already been reported. Check it, or contact support."],
};

/**
 * POST /api/purchases/{id}/submit: the student reports their transfer. The
 * order becomes "submitted" and is checked. Never grants access.
 * Asks for no passwords, PINs or codes, and accepts none.
 */
export async function handleSubmitPayment(
  headers: Headers,
  orderId: string,
  body: unknown,
  deps: PurchaseDeps,
  env: Env = process.env,
): Promise<ApiResponse> {
  const blocked = writeBlockedMessage(env);
  if (blocked) return { status: 403, body: { error: blocked } };
  const user = await signedInUser(headers, deps);
  if ("status" in user) return user;
  if (!UUID.test(orderId)) return { status: 404, body: { error: "No such order." } };

  const b = (body ?? {}) as Record<string, unknown>;
  const method = b.payment_method;
  const reference = b.transaction_reference;
  const amount = b.amount_minor;
  const paidAt = b.paid_at;
  const payer = b.payer_name;
  if (typeof method !== "string" || !METHOD.test(method)) return { status: 400, body: { error: SUBMIT_ERRORS.invalid_method[1] } };
  if (typeof reference !== "string" || reference.length > 200) return { status: 400, body: { error: SUBMIT_ERRORS.invalid_reference[1] } };
  if (typeof amount !== "number" || !Number.isSafeInteger(amount) || amount <= 0) return { status: 400, body: { error: SUBMIT_ERRORS.invalid_amount[1] } };
  if (typeof paidAt !== "string" || Number.isNaN(Date.parse(paidAt))) return { status: 400, body: { error: SUBMIT_ERRORS.invalid_date[1] } };
  if (payer !== undefined && payer !== null && (typeof payer !== "string" || payer.length > 80)) {
    return { status: 400, body: { error: SUBMIT_ERRORS.invalid_payer[1] } };
  }
  if (!(await deps.rateLimit("purchase_submit_user", user.id, PURCHASE_LIMITS.submissionsPerUserPerHour, 3600))) return TOO_MANY;

  const result = await deps.submitPayment(user.id, orderId, {
    method,
    transactionReference: referenceFromInput(method, reference),
    declaredAmountMinor: amount,
    paidAt: new Date(paidAt).toISOString(),
    payerName: typeof payer === "string" && payer.trim() ? payer.trim() : null,
  });
  if (isError(result)) return { status: 502, body: { error: "Could not record the payment. Try again." } };
  if (result !== "submitted") {
    const [status, error] = SUBMIT_ERRORS[result] ?? [500, "Could not record the payment."];
    return { status, body: { error, reason: result } };
  }
  const order = await deps.orderForUser(orderId, user.id);
  if (isError(order) || !order) return { status: 502, body: { error: "Could not load the order." } };
  return { status: 200, body: orderView(order) };
}

/** POST /api/purchases/{id}/cancel: only before a transfer is reported. */
export async function handleCancelOrder(
  headers: Headers,
  orderId: string,
  deps: PurchaseDeps,
  env: Env = process.env,
): Promise<ApiResponse> {
  const blocked = writeBlockedMessage(env);
  if (blocked) return { status: 403, body: { error: blocked } };
  const user = await signedInUser(headers, deps);
  if ("status" in user) return user;
  if (!UUID.test(orderId)) return { status: 404, body: { error: "No such order." } };
  const result = await deps.cancelOrder(user.id, orderId);
  if (isError(result)) return { status: 502, body: { error: "Could not cancel the order." } };
  if (result !== "cancelled") return { status: 409, body: { error: "This order can no longer be cancelled.", reason: result } };
  return { status: 200, body: { order_id: orderId, status: "cancelled" } };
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
      user_id: user.id,
      entitlements: rows.map((r) => ({
        product_id: r.product_id,
        status: r.status,
        granted_at: r.granted_at,
        revoked_at: r.revoked_at,
      })),
    },
  };
}

const ORDER_COLUMNS =
  "id, reference, status, amount_minor, currency, payment_method, transaction_reference, declared_amount_minor, paid_at, submitted_at, rejection_reason, created_at";

/** Real dependencies over a service-role Supabase client. */
// eslint-disable-next-line @typescript-eslint/no-explicit-any
export function supabasePurchaseDeps(supabase: any, resolveUser: PurchaseDeps["resolveUser"]): PurchaseDeps {
  return {
    resolveUser,
    holdsPhone: supabaseHoldsPhone(supabase),
    async product() {
      const { data, error } = await supabase.from("products").select("id, title, active, price_minor, currency")
        .eq("id", LIFETIME_PRODUCT_ID).maybeSingle();
      return error ? { error: true } : data;
    },
    async paymentMethods() {
      const { data, error } = await supabase.from("payment_methods")
        .select("id, display_name, account_name, account_number, instructions, enabled, sort_order");
      return error ? { error: true } : (data ?? []);
    },
    async createOrder(userId, key) {
      const { data, error } = await supabase.rpc("create_purchase_order", {
        p_user_id: userId, p_product_id: LIFETIME_PRODUCT_ID, p_idempotency_key: key,
      });
      const row = Array.isArray(data) ? data[0] : data;
      if (error || !row) return { error: true };
      return { result: row.result, orderId: row.order_id ?? null };
    },
    async orderForUser(orderId, userId) {
      const { data, error } = await supabase.from("purchase_orders").select(ORDER_COLUMNS)
        .eq("id", orderId).eq("user_id", userId).maybeSingle();
      return error ? { error: true } : data;
    },
    async submitPayment(userId, orderId, s) {
      const { data, error } = await supabase.rpc("submit_payment", {
        p_user_id: userId,
        p_order_id: orderId,
        p_method: s.method,
        p_transaction_reference: s.transactionReference,
        p_declared_amount_minor: s.declaredAmountMinor,
        p_paid_at: s.paidAt,
        p_payer_name: s.payerName,
      });
      return submitPaymentOutcome(data, error);
    },
    async cancelOrder(userId, orderId) {
      const { data, error } = await supabase.rpc("cancel_purchase_order", { p_user_id: userId, p_order_id: orderId });
      return error || typeof data !== "string" ? { error: true } : data;
    },
    async entitlementsForUser(userId) {
      const { data, error } = await supabase.from("user_entitlements")
        .select("product_id, status, granted_at, revoked_at").eq("user_id", userId);
      return error ? { error: true } : (data ?? []);
    },
    async rateLimit(bucket, key, limit, windowSeconds) {
      const { data, error } = await supabase.rpc("rate_limit_take", {
        p_bucket: bucket, p_key_hash: key, p_limit: limit, p_window_seconds: windowSeconds,
      });
      return !error && data === true;
    },
  };
}

/**
 * What a submit_payment call means. Two students sending the same transfer
 * reference at the same moment both pass the function's own check; the unique
 * index refuses the second (supabase/tests/concurrency.sh). That is the same
 * answer as the sequential case, so the student sees the same message instead
 * of a generic failure (docs/production-hardening.md, PAY-2).
 */
export function submitPaymentOutcome(
  data: unknown,
  error: { code?: string; message?: string } | null,
): string | { error: true } {
  if (error) {
    const sameTransfer = error.code === "23505" && (error.message ?? "").includes("purchase_orders_txn_once");
    return sameTransfer ? "reference_in_use" : { error: true };
  }
  return typeof data === "string" ? data : { error: true };
}
