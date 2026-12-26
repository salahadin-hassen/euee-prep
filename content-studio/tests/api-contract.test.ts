/**
 * The app ↔ studio API contract (docs/production-hardening.md, API-1).
 *
 * Runs the real route handlers with in-memory dependencies and records what
 * they answer into test/fixtures/api_contract.json. The Flutter test
 * test/contract/api_contract_test.dart feeds those exact responses to the
 * app's real parsers, and checks that the app sends the request bodies
 * recorded here, which this test proves the server accepts.
 *
 * A change to either side that breaks the other fails a test. After an
 * intended change to a response, regenerate the file and run both suites:
 *   UPDATE_API_CONTRACT=1 node --experimental-strip-types --test tests/api-contract.test.ts
 */
import assert from "node:assert/strict";
import { readFileSync, writeFileSync } from "node:fs";
import { describe, it } from "node:test";
import { catalogEntries } from "../lib/catalog.ts";
import type { PublishedPaperRow } from "../lib/published-papers.ts";
import {
  handleCancelOrder, handleCreatePurchase, handleEntitlements, handleOrderStatus, handleProduct, handleSubmitPayment,
  type OrderRow, type PurchaseDeps,
} from "../lib/purchases.ts";
import { handleRefresh, handleRequestCode, handleVerifyCode, type AccountDeps } from "../lib/student-account.ts";

const FIXTURE = new URL("../../test/fixtures/api_contract.json", import.meta.url);
const ENV = { VERCEL_ENV: "production", DOWNLOAD_LOG_SECRET: "contract", STUDIO_ALLOW_LOCAL_WRITES: "true" };
const TOKEN = "contract-access-token-xxxxxxxxxxxxxxxx";
const ORDER_ID = "00000000-0000-4000-8000-00000000c0de";
const headers = (token?: string) => new Headers({ "x-forwarded-for": "196.188.1.1", ...(token ? { authorization: `Bearer ${token}` } : {}) });

/** Request bodies exactly as the app sends them (checked from the Dart side). */
const REQUESTS = {
  code: { email: "student@example.invalid", phone: "0911223344" },
  verify: { email: "student@example.invalid", phone: "0911223344", code: "123456" },
  refresh: { refresh_token: "contract-refresh-token" },
  create_purchase: { idempotency_key: "0b6c8f0e-6a55-4a7e-9d0f-2d5a2c3e4f51" },
  submit: { payment_method: "telebirr", transaction_reference: "CONTRACT123", amount_minor: 50000, paid_at: "2027-01-02T09:30:00.000Z", payer_name: "Test Payer" },
};

function world() {
  let order: OrderRow | null = null;
  let entitled = false;
  const purchase: PurchaseDeps = {
    resolveUser: async (t) => (t === TOKEN ? { id: "student-1", email: "student@example.invalid", isStudent: true } : null),
    product: async () => ({ id: "all_papers_lifetime", title: "All papers, lifetime access", active: true, price_minor: 50000, currency: "ETB" }),
    paymentMethods: async () => [
      { id: "telebirr", display_name: "Telebirr", account_name: "TEST ACCOUNT", account_number: "0000000000", instructions: "Send the exact amount.", enabled: true, sort_order: 1 },
      { id: "cbe", display_name: "CBE", account_name: null, account_number: null, instructions: null, enabled: false, sort_order: 2 },
    ],
    createOrder: async () => {
      if (entitled) return { result: "already_owned", orderId: null };
      if (order) return { result: "existing", orderId: order.id };
      order = { id: ORDER_ID, reference: "EUEE-TEST2345", status: "awaiting_payment", amount_minor: 50000, currency: "ETB", payment_method: null,
        transaction_reference: null, declared_amount_minor: null, paid_at: null, submitted_at: null, rejection_reason: null, created_at: "2027-01-02T09:00:00Z" };
      return { result: "created", orderId: ORDER_ID };
    },
    orderForUser: async (id) => (order && id === order.id ? { ...order } : null),
    submitPayment: async (_u, id, s) => {
      if (!order || id !== order.id) return "not_found";
      if (order.status !== "awaiting_payment") return "invalid_state";
      if (s.transactionReference === "USEDALREADY") return "reference_in_use";
      Object.assign(order, { status: "submitted", payment_method: s.method, transaction_reference: s.transactionReference,
        declared_amount_minor: s.declaredAmountMinor, paid_at: s.paidAt, submitted_at: "2027-01-02T09:31:00Z" });
      return "submitted";
    },
    cancelOrder: async () => "cancelled",
    entitlementsForUser: async () => (entitled ? [{ product_id: "all_papers_lifetime", status: "active", granted_at: "2027-01-03T08:00:00Z", revoked_at: null }] : []),
    rateLimit: async () => true,
  };
  const account: AccountDeps = {
    accountKind: async () => "student",
    createStudent: async () => true,
    sendCode: async () => "sent" as const,
    verifyCode: async (e, c) => (c === "123456" ? { access_token: TOKEN, refresh_token: "contract-refresh-token", expires_in: 3600, user: { id: "student-1", email: e, isStudent: true } } : null),
    refresh: async (t) => (t === "contract-refresh-token" ? { access_token: TOKEN, refresh_token: "contract-refresh-token-2", expires_in: 3600, user: { id: "student-1", email: null, isStudent: true } } : null),
    setPhone: async () => true,
    rateLimit: async () => true,
  };
  return { purchase, account, grant: () => { entitled = true; }, resetOrder: () => { order = null; } };
}

const row = (pack_id: string, year: number): PublishedPaperRow => ({
  pack_id, subject_slug: "biology", subject_title: "Biology", stream: "natural_science", year, title: `Biology ${year}`,
  question_count: 100, pack_version: "1.0.0", size_bytes: 123456, storage_path: `${pack_id}/1.0.0.zip`,
  published_at: "2026-12-01T00:00:00Z", minimum_app_version: "1.0.0", updated_at: "2026-12-01T00:00:00Z",
});

async function record() {
  const w = world();
  const H = headers(TOKEN);
  const rows = [row("biology-2016-natural_science", 2016), row("biology-2017-natural_science", 2017)];
  const out: Record<string, unknown> = { requests: REQUESTS };
  out.catalog_open = { status: 200, body: { papers: catalogEntries({ rows, origin: "https://studio.example", env: ENV,
    signedUrls: new Map(rows.map((r) => [r.storage_path, `https://storage.example/${r.storage_path}?token=placeholder`])) }) } };
  out.catalog_tiered = { status: 200, body: { papers: catalogEntries({ rows, origin: "https://studio.example", env: { ...ENV, PAPER_ACCESS_MODE: "tiered" },
    tiers: new Map([["biology-2016-natural_science", "trial"]]) }) } };
  out.code = await handleRequestCode(headers(), REQUESTS.code, w.account, ENV);
  out.verify = await handleVerifyCode(headers(), REQUESTS.verify, w.account, ENV);
  out.verify_wrong_code = await handleVerifyCode(headers(), { ...REQUESTS.verify, code: "000000" }, w.account, ENV);
  out.refresh = await handleRefresh(headers(), REQUESTS.refresh, w.account, ENV);
  out.product = await handleProduct(w.purchase);
  out.entitlements_none = await handleEntitlements(H, w.purchase);
  out.create_purchase = await handleCreatePurchase(H, REQUESTS.create_purchase, w.purchase, ENV);
  out.order = await handleOrderStatus(H, ORDER_ID, w.purchase);
  out.submit = await handleSubmitPayment(H, ORDER_ID, REQUESTS.submit, w.purchase, ENV);
  out.submit_again = await handleSubmitPayment(H, ORDER_ID, REQUESTS.submit, w.purchase, ENV);
  w.resetOrder();
  await handleCreatePurchase(H, REQUESTS.create_purchase, w.purchase, ENV);
  out.submit_reference_in_use = await handleSubmitPayment(H, ORDER_ID, { ...REQUESTS.submit, transaction_reference: "USEDALREADY" }, w.purchase, ENV);
  out.cancel = await handleCancelOrder(H, ORDER_ID, w.purchase, ENV);
  out.order_signed_out = await handleOrderStatus(headers(), ORDER_ID, w.purchase);
  w.grant();
  out.entitlements_active = await handleEntitlements(H, w.purchase);
  out.create_purchase_already_owned = await handleCreatePurchase(H, REQUESTS.create_purchase, w.purchase, ENV);
  return out;
}

describe("app ↔ studio API contract", () => {
  it("the recorded responses are what the handlers answer today", async () => {
    const current = JSON.stringify(await record(), null, 2) + "\n";
    if (process.env.UPDATE_API_CONTRACT === "1") writeFileSync(FIXTURE, current);
    assert.equal(readFileSync(FIXTURE, "utf8"), current,
      "test/fixtures/api_contract.json is out of date: regenerate it (see this file's header), then run the Flutter contract test");
  });

  it("the app's request bodies are accepted", async () => {
    const r = await record();
    for (const key of ["code", "verify", "refresh", "create_purchase", "submit"]) {
      const status = (r[key] as { status: number }).status;
      assert.ok(status >= 200 && status < 300, `${key}: ${status}`);
    }
  });

  it("records the error cases the app branches on", async () => {
    const r = await record() as Record<string, { status: number; body: Record<string, unknown> }>;
    assert.equal(r.verify_wrong_code.status, 401);
    assert.equal(r.submit_reference_in_use.status, 409);
    assert.equal(r.create_purchase_already_owned.status, 409);
    assert.equal(r.create_purchase_already_owned.body.reason, "already_owned");
    assert.equal(r.order_signed_out.status, 401);
  });
});
