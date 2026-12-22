/**
 * Lifetime unlock on the server: tiered paper access, the catalog, purchases,
 * webhooks and student sign-in. The database functions these call are tested
 * separately in supabase/tests/access.sql; here they are recording fakes.
 */
import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { authorizePaper, bearerToken, paperAccessMode, type AccessDeps, type PaperTier } from "../lib/access-control.ts";
import { catalogEntries, catalogLinkKind } from "../lib/catalog.ts";
import { handlePaperDownload, type DownloadDeps } from "../lib/paper-download.ts";
import { createMockProvider, mockSignature } from "../lib/payments/mock.ts";
import { resolvePaymentProvider } from "../lib/payments/registry.ts";
import {
  handleCreatePurchase, handleEntitlements, handleOrderStatus, handleProduct, handleWebhook,
  type EntitlementRow, type OrderRow, type PurchaseDeps,
} from "../lib/purchases.ts";
import { handleRefresh, handleRequestCode, handleVerifyCode, type AccountDeps } from "../lib/student-account.ts";
import type { PublishedPaperRow } from "../lib/published-papers.ts";

const TOKEN_A = "token-of-student-a-xxxxxxxxxxxxxxxx";
const TOKEN_B = "token-of-student-b-xxxxxxxxxxxxxxxx";
const SECRET = "mock-secret-for-tests-only";
const TIERED = { VERCEL_ENV: "production", PAPER_ACCESS_MODE: "tiered", DOWNLOAD_LOG_SECRET: "s" };
const OPEN = { VERCEL_ENV: "production", DOWNLOAD_LOG_SECRET: "s" };
const PAY = { STUDIO_ALLOW_LOCAL_WRITES: "true", PAYMENTS_PROVIDER: "mock", MOCK_PAYMENTS_SECRET: SECRET };

const auth = (token?: string, extra: Record<string, string> = {}) =>
  new Headers({ "x-forwarded-for": "196.188.1.1", ...(token ? { authorization: `Bearer ${token}` } : {}), ...extra });

/** A tiny in-memory model of users, tiers, orders and entitlements. */
class World {
  tiers = new Map<string, PaperTier>([["biology-2016-natural_science", "trial"]]);
  users = new Map([[TOKEN_A, { id: "user-a", email: "a@x.et", isStudent: true }], [TOKEN_B, { id: "user-b", email: "b@x.et", isStudent: true }]]);
  entitled = new Set<string>();
  revoked = new Set<string>();
  price: number | null = 50000;
  orders: (OrderRow & { user: string; key: string; reference?: string })[] = [];
  events = new Map<string, string>();
  calls: string[] = [];

  access(): AccessDeps {
    return {
      paperTier: async (id) => this.tiers.get(id) ?? "paid",
      resolveUser: async (t) => this.users.get(t) ?? null,
      hasEntitlement: async (u) => this.entitled.has(u),
    };
  }

  purchase(): PurchaseDeps {
    return {
      resolveUser: async (t) => this.users.get(t) ?? null,
      product: async () => ({ id: "all_papers_lifetime", title: "All papers", active: true, price_minor: this.price, currency: this.price ? "ETB" : null }),
      createOrder: async (user, _provider, key) => {
        this.calls.push(`order:${user}`);
        const existing = this.orders.find((o) => o.user === user && o.key === key);
        if (existing) return { result: "existing", order: existing };
        if (!this.price) return { result: "not_for_sale" };
        if (this.entitled.has(user)) return { result: "already_owned" };
        const order = { id: `0000000${this.orders.length}-0000-4000-8000-000000000000`, status: "pending", amount_minor: this.price, currency: "ETB", product_id: "all_papers_lifetime", user, key };
        this.orders.push(order);
        return { result: "created", order };
      },
      orderForUser: async (id, user) => this.orders.find((o) => o.id === id && o.user === user) ?? null,
      entitlementsForUser: async (user): Promise<EntitlementRow[]> =>
        this.entitled.has(user) || this.revoked.has(user)
          ? [{ product_id: "all_papers_lifetime", status: this.entitled.has(user) ? "active" : "revoked", granted_at: "2027-01-01T00:00:00Z", revoked_at: null }]
          : [],
      applyEvent: async (_p, e) => {
        this.calls.push(`apply:${e.eventId}`);
        if (this.events.has(e.eventId)) return "duplicate";
        const order = this.orders.find((o) => o.id === e.orderId);
        let result = "unknown_order";
        if (order && e.outcome === "completed") {
          if (e.amountMinor !== order.amount_minor || e.currency !== order.currency) result = "amount_mismatch";
          else { order.status = "completed"; this.entitled.add(order.user); result = "granted"; }
        } else if (order && e.outcome === "refunded") {
          order.status = "refunded"; this.entitled.delete(order.user); this.revoked.add(order.user); result = "refunded";
        }
        this.events.set(e.eventId, result);
        return result;
      },
    };
  }

  download(): DownloadDeps & { log: string[] } {
    const log: string[] = [];
    return {
      log,
      findPaper: async () => ({ found: true }),
      recordDownload: async (a) => { log.push(`record:${a.packId}`); return { allowed: true, reason: null }; },
      signUrl: async (path) => { log.push(`sign:${path}`); return `https://storage.example/${path}?token=t`; },
      warn: () => {},
      access: this.access(),
    };
  }
}

function webhook(body: Record<string, unknown>, secret = SECRET, at = Math.floor(Date.now() / 1000)) {
  const raw = JSON.stringify(body);
  return { raw, headers: new Headers({ "x-mock-signature": mockSignature(secret, raw, at) }) };
}

describe("tiered paper downloads (server-enforced)", () => {
  it("anonymous student downloads a trial paper", async () => {
    const w = new World(); const d = w.download();
    const r = await handlePaperDownload("biology-2016-natural_science", "1.0.0", auth(), d, TIERED);
    assert.equal(r.status, 302);
  });

  it("anonymous student is refused a paid paper, and nothing is signed or logged", async () => {
    const w = new World(); const d = w.download();
    const r = await handlePaperDownload("biology-2017-natural_science", "1.0.0", auth(), d, TIERED);
    assert.equal(r.status, 401);
    assert.equal(r.body?.reason, "signin_required");
    assert.deepEqual(d.log, []);
  });

  it("signed-in student without the unlock is refused a paid paper", async () => {
    const w = new World(); const d = w.download();
    const r = await handlePaperDownload("biology-2017-natural_science", "1.0.0", auth(TOKEN_A), d, TIERED);
    assert.equal(r.status, 403);
    assert.equal(r.body?.reason, "not_entitled");
    assert.deepEqual(d.log, []);
  });

  it("a forged or expired token is refused", async () => {
    const w = new World(); const d = w.download();
    const r = await handlePaperDownload("biology-2017-natural_science", "1.0.0", auth("forged-token-xxxxxxxxxxxxxxxxxxxx"), d, TIERED);
    assert.equal(r.status, 401);
  });

  it("a student with the unlock downloads a paid paper, through the limiter", async () => {
    const w = new World(); w.entitled.add("user-a"); const d = w.download();
    const r = await handlePaperDownload("biology-2017-natural_science", "1.0.0", auth(TOKEN_A), d, TIERED);
    assert.equal(r.status, 302);
    assert.deepEqual(d.log, ["record:biology-2017-natural_science", "sign:biology-2017-natural_science/1.0.0.zip"]);
  });

  it("a refunded student is refused again", async () => {
    const w = new World(); w.revoked.add("user-a"); const d = w.download();
    const r = await handlePaperDownload("biology-2017-natural_science", "1.0.0", auth(TOKEN_A), d, TIERED);
    assert.equal(r.status, 403);
  });

  it("the client cannot make a paper free: only the server's tier counts", async () => {
    const w = new World(); const d = w.download();
    const r = await handlePaperDownload("biology-2017-natural_science", "1.0.0",
      auth(undefined, { "x-paper-access": "trial", "x-access": "trial" }), d, TIERED);
    assert.equal(r.status, 401);
  });

  it("a tier lookup failure denies (fails closed)", async () => {
    const deps: AccessDeps = { paperTier: async () => ({ error: true }), resolveUser: async () => null, hasEntitlement: async () => true };
    const decision = await authorizePaper("x", auth(TOKEN_A), deps);
    assert.equal(decision.allowed, false);
  });

  it("tiered mode without access deps fails closed", async () => {
    const w = new World(); const d = w.download(); delete d.access;
    const r = await handlePaperDownload("biology-2016-natural_science", "1.0.0", auth(), d, TIERED);
    assert.equal(r.status, 502);
  });

  it("open mode (today) is unchanged: no sign-in needed", async () => {
    const w = new World(); const d = w.download();
    const r = await handlePaperDownload("biology-2017-natural_science", "1.0.0", auth(), d, OPEN);
    assert.equal(r.status, 302);
  });

  it("reads only well-formed bearer tokens", () => {
    assert.equal(bearerToken(new Headers({ authorization: `Bearer ${TOKEN_A}` })), TOKEN_A);
    assert.equal(bearerToken(new Headers({ authorization: "Basic abc" })), null);
    assert.equal(bearerToken(new Headers({ authorization: "Bearer short" })), null);
    assert.equal(paperAccessMode({}), "open");
  });
});

describe("public catalog", () => {
  const row = (pack_id: string): PublishedPaperRow => ({
    pack_id, subject_slug: "biology", subject_title: "Biology", stream: "natural_science", year: 2017, title: "t",
    question_count: 1, pack_version: "1.0.0", size_bytes: 10, storage_path: `${pack_id}/1.0.0.zip`,
    published_at: "x", minimum_app_version: "1.0.0", updated_at: "x",
  });
  const rows = [row("biology-2016-natural_science"), row("biology-2017-natural_science")];

  it("in tiered mode marks trial and paid, and gives no paper a signed Storage URL", () => {
    const entries = catalogEntries({ rows, origin: "https://studio.test", env: TIERED,
      tiers: new Map([["biology-2016-natural_science", "trial"]]) });
    assert.deepEqual(entries.map((e) => e.access), ["trial", "paid"]);
    for (const e of entries) {
      assert.match(String(e.download_url), /^https:\/\/studio\.test\/api\/papers\/.+\/download$/);
      assert.doesNotMatch(String(e.download_url), /token=|storage/);
    }
    assert.equal(catalogLinkKind(TIERED), "controlled");
  });

  it("holds metadata only: no question text or answers", () => {
    const [entry] = catalogEntries({ rows, origin: "https://studio.test", env: TIERED });
    for (const key of Object.keys(entry)) assert.doesNotMatch(key, /question_text|choices|answer|explanation/);
    assert.equal(entry.access, "paid", "a paper missing from the tier list is paid");
  });

  it("open mode keeps today's signed links and adds no access field", () => {
    const signedUrls = new Map(rows.map((r) => [r.storage_path, `https://storage.test/${r.storage_path}?token=t`]));
    const entries = catalogEntries({ rows, origin: "https://studio.test", env: OPEN, signedUrls });
    assert.equal(entries[0].access, undefined);
    assert.match(String(entries[0].download_url), /^https:\/\/storage\.test/);
  });
});

describe("payment provider registry", () => {
  it("has no provider unless one is configured", () => {
    assert.equal(resolvePaymentProvider({}).provider, null);
    assert.equal(resolvePaymentProvider({ PAYMENTS_PROVIDER: "stripe" }).provider, null);
  });

  it("refuses the mock provider in production, whatever else is set", () => {
    const r = resolvePaymentProvider({ ...PAY, VERCEL_ENV: "production" });
    assert.equal(r.provider, null);
  });

  it("allows the mock only with a secret, outside production, and marks it as a test", () => {
    assert.equal(resolvePaymentProvider({ PAYMENTS_PROVIDER: "mock" }).provider, null);
    assert.equal(resolvePaymentProvider(PAY).provider?.isTest, true);
  });
});

describe("purchases", () => {
  it("shows the product as not for sale until a price and provider exist", async () => {
    const w = new World(); w.price = null;
    const r = await handleProduct(w.purchase(), PAY);
    assert.equal(r.body.available, false);
    assert.equal(r.body.price_minor, null);
    assert.equal(r.body.one_time, true);
    assert.equal(r.body.lifetime, true);
    const none = await handleProduct(new World().purchase(), {});
    assert.equal(none.body.available, false, "no provider configured");
  });

  it("needs a signed-in account to buy", async () => {
    const r = await handleCreatePurchase(auth(), { idempotency_key: "key-12345678" }, new World().purchase(), PAY);
    assert.equal(r.status, 401);
  });

  it("uses the server's price even when the app sends its own amount and product", async () => {
    const w = new World();
    const r = await handleCreatePurchase(auth(TOKEN_A),
      { idempotency_key: "key-12345678", amount_minor: 1, currency: "USD", product_id: "cheap", status: "completed" }, w.purchase(), PAY);
    assert.equal(r.status, 201);
    assert.equal(r.body.amount_minor, 50000);
    assert.equal(r.body.currency, "ETB");
    assert.equal(r.body.product_id, "all_papers_lifetime");
    assert.equal(r.body.status, "pending", "creating an order never grants access");
    assert.equal(w.entitled.size, 0);
    assert.equal(r.body.test_mode, true);
  });

  it("returns the same order for a repeated request", async () => {
    const w = new World();
    const a = await handleCreatePurchase(auth(TOKEN_A), { idempotency_key: "key-12345678" }, w.purchase(), PAY);
    const b = await handleCreatePurchase(auth(TOKEN_A), { idempotency_key: "key-12345678" }, w.purchase(), PAY);
    assert.equal(a.body.order_id, b.body.order_id);
    assert.equal(b.status, 200);
    assert.equal(w.orders.length, 1);
  });

  it("is unavailable with no provider, and refused on previews", async () => {
    assert.equal((await handleCreatePurchase(auth(TOKEN_A), { idempotency_key: "key-12345678" }, new World().purchase(), OPEN)).status, 503);
    const w = new World();
    const r = await handleCreatePurchase(auth(TOKEN_A), { idempotency_key: "key-12345678" }, w.purchase(), { ...PAY, VERCEL_ENV: "preview" });
    assert.equal(r.status, 403);
    assert.deepEqual(w.calls, []);
  });

  it("lets a student see only their own order", async () => {
    const w = new World();
    const created = await handleCreatePurchase(auth(TOKEN_A), { idempotency_key: "key-12345678" }, w.purchase(), PAY);
    const mine = await handleOrderStatus(auth(TOKEN_A), String(created.body.order_id), w.purchase());
    const theirs = await handleOrderStatus(auth(TOKEN_B), String(created.body.order_id), w.purchase());
    assert.equal(mine.status, 200);
    assert.equal(theirs.status, 404);
  });
});

describe("payment webhooks", () => {
  async function pendingOrder(w: World) {
    const r = await handleCreatePurchase(auth(TOKEN_A), { idempotency_key: "key-12345678" }, w.purchase(), PAY);
    return String(r.body.order_id);
  }
  const completed = (order: string, extra: Record<string, unknown> = {}) =>
    ({ event_id: "evt_0001", order_id: order, reference: "ref-1", outcome: "completed", amount_minor: 50000, currency: "ETB", ...extra });

  it("a verified completion grants the unlock", async () => {
    const w = new World(); const order = await pendingOrder(w);
    const { raw, headers } = webhook(completed(order));
    const r = await handleWebhook("mock", raw, headers, w.purchase(), PAY);
    assert.equal(r.status, 200);
    assert.equal(r.body.result, "granted");
    const ent = await handleEntitlements(auth(TOKEN_A), w.purchase());
    assert.equal((ent.body.entitlements as { status: string }[])[0].status, "active");
  });

  it("a duplicate webhook changes nothing and still answers 200", async () => {
    const w = new World(); const order = await pendingOrder(w);
    const first = webhook(completed(order));
    await handleWebhook("mock", first.raw, first.headers, w.purchase(), PAY);
    const again = await handleWebhook("mock", first.raw, first.headers, w.purchase(), PAY);
    assert.equal(again.status, 200);
    assert.equal(again.body.result, "duplicate");
    assert.equal(w.entitled.size, 1);
  });

  it("a fake success with a bad signature grants nothing and writes nothing", async () => {
    const w = new World(); const order = await pendingOrder(w);
    const forged = webhook(completed(order), "attacker-guessed-secret");
    const r = await handleWebhook("mock", forged.raw, forged.headers, w.purchase(), PAY);
    assert.equal(r.status, 400);
    assert.equal(w.entitled.size, 0);
    assert.ok(!w.calls.some((c) => c.startsWith("apply:")));
  });

  it("an unsigned client 'success callback' grants nothing", async () => {
    const w = new World(); const order = await pendingOrder(w);
    const r = await handleWebhook("mock", JSON.stringify(completed(order)), new Headers(), w.purchase(), PAY);
    assert.equal(r.status, 400);
    assert.equal(w.entitled.size, 0);
  });

  it("an old signed event cannot be replayed later (timestamp window)", async () => {
    const w = new World(); const order = await pendingOrder(w);
    const old = webhook(completed(order), SECRET, Math.floor(Date.now() / 1000) - 3600);
    const r = await handleWebhook("mock", old.raw, old.headers, w.purchase(), PAY);
    assert.equal(r.status, 400);
  });

  it("a tampered body fails verification", async () => {
    const w = new World(); const order = await pendingOrder(w);
    const signed = webhook(completed(order, { amount_minor: 1 }));
    const tampered = signed.raw.replace('"amount_minor":1', '"amount_minor":50000');
    const r = await handleWebhook("mock", tampered, signed.headers, w.purchase(), PAY);
    assert.equal(r.status, 400);
  });

  it("a verified event with the wrong amount grants nothing", async () => {
    const w = new World(); const order = await pendingOrder(w);
    const { raw, headers } = webhook(completed(order, { amount_minor: 100 }));
    const r = await handleWebhook("mock", raw, headers, w.purchase(), PAY);
    assert.equal(r.body.result, "amount_mismatch");
    assert.equal(w.entitled.size, 0);
  });

  it("a refund revokes access to paid papers", async () => {
    const w = new World(); const order = await pendingOrder(w);
    const paid = webhook(completed(order));
    await handleWebhook("mock", paid.raw, paid.headers, w.purchase(), PAY);
    const refund = webhook({ event_id: "evt_0002", order_id: order, reference: "ref-1", outcome: "refunded" });
    assert.equal((await handleWebhook("mock", refund.raw, refund.headers, w.purchase(), PAY)).body.result, "refunded");
    const d = w.download();
    assert.equal((await handlePaperDownload("biology-2017-natural_science", "1.0.0", auth(TOKEN_A), d, TIERED)).status, 403);
  });

  it("refuses webhooks for a provider that is not configured, and in production for the mock", async () => {
    const w = new World(); const order = await pendingOrder(w);
    const { raw, headers } = webhook(completed(order));
    assert.equal((await handleWebhook("stripe", raw, headers, w.purchase(), PAY)).status, 404);
    assert.equal((await handleWebhook("mock", raw, headers, w.purchase(), { ...PAY, VERCEL_ENV: "production" })).status, 404);
    assert.equal(w.entitled.size, 0);
  });

  it("the mock rejects malformed events even when signed", () => {
    const p = createMockProvider(SECRET);
    const { raw, headers } = webhook({ event_id: "e", order_id: "not-a-uuid", outcome: "completed" });
    assert.equal(p.verifyWebhook(raw, headers), null);
  });
});

describe("restore on another device", () => {
  it("the same account reads the same entitlement from any device", async () => {
    const w = new World(); w.entitled.add("user-a");
    const phone1 = await handleEntitlements(auth(TOKEN_A), w.purchase());
    const phone2 = await handleEntitlements(auth(TOKEN_A, { "x-install-id": "another-install-0001" }), w.purchase());
    assert.deepEqual(phone1.body, phone2.body);
    const other = await handleEntitlements(auth(TOKEN_B), w.purchase());
    assert.deepEqual(other.body.entitlements, []);
    assert.equal((await handleEntitlements(auth(), w.purchase())).status, 401);
  });
});

describe("student sign-in", () => {
  function accounts(kinds: Record<string, "student" | "staff">, opts: { limited?: boolean } = {}) {
    const log: string[] = [];
    const deps: AccountDeps = {
      accountKind: async (e) => kinds[e] ?? "none",
      createStudent: async (e) => { log.push(`create:${e}`); kinds[e] = "student"; return true; },
      sendCode: async (e) => { log.push(`send:${e}`); return true; },
      verifyCode: async (e, c) => (c === "123456"
        ? { access_token: "acc", refresh_token: "ref", expires_in: 3600, user: { id: "u", email: e, isStudent: kinds[e] === "student" } }
        : null),
      refresh: async (t) => (t === "good-refresh-token"
        ? { access_token: "acc2", refresh_token: "ref2", expires_in: 3600, user: { id: "u", email: null, isStudent: true } }
        : null),
      rateLimit: async () => !opts.limited,
    };
    return { deps, log };
  }
  const ENV = { VERCEL_ENV: "production", DOWNLOAD_LOG_SECRET: "s" };

  it("creates a student account on first use and sends a code", async () => {
    const { deps, log } = accounts({});
    const r = await handleRequestCode(auth(), { email: " New@Student.ET " }, deps, ENV);
    assert.equal(r.status, 202);
    assert.deepEqual(log, ["create:new@student.et", "send:new@student.et"]);
  });

  it("never sends a code to a staff account, and answers the same way", async () => {
    const { deps, log } = accounts({ "admin@euee.et": "staff" });
    const staff = await handleRequestCode(auth(), { email: "admin@euee.et" }, deps, ENV);
    const student = await handleRequestCode(auth(), { email: "s@x.et" }, deps, ENV);
    assert.deepEqual(staff, student);
    assert.ok(!log.includes("send:admin@euee.et"));
  });

  it("returns a session for the right code only", async () => {
    const { deps } = accounts({ "s@x.et": "student" });
    assert.equal((await handleVerifyCode(auth(), { email: "s@x.et", code: "123456" }, deps, ENV)).status, 200);
    assert.equal((await handleVerifyCode(auth(), { email: "s@x.et", code: "000000" }, deps, ENV)).status, 401);
  });

  it("refuses to sign a staff account into the student app", async () => {
    const { deps } = accounts({ "admin@euee.et": "staff" });
    assert.equal((await handleVerifyCode(auth(), { email: "admin@euee.et", code: "123456" }, deps, ENV)).status, 401);
  });

  it("rate limits code requests and attempts", async () => {
    const { deps, log } = accounts({}, { limited: true });
    assert.equal((await handleRequestCode(auth(), { email: "s@x.et" }, deps, ENV)).status, 429);
    assert.equal((await handleVerifyCode(auth(), { email: "s@x.et", code: "123456" }, deps, ENV)).status, 429);
    assert.deepEqual(log, []);
  });

  it("refreshes a valid session and refuses a bad token", async () => {
    const { deps } = accounts({});
    assert.equal((await handleRefresh(auth(), { refresh_token: "good-refresh-token" }, deps, ENV)).status, 200);
    assert.equal((await handleRefresh(auth(), { refresh_token: "bad-refresh-token" }, deps, ENV)).status, 401);
  });

  it("is refused on previews", async () => {
    const { deps, log } = accounts({});
    assert.equal((await handleRequestCode(auth(), { email: "s@x.et" }, deps, { VERCEL_ENV: "preview" })).status, 403);
    assert.deepEqual(log, []);
  });
});
