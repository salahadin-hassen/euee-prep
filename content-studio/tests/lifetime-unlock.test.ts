/**
 * Lifetime unlock on the server: tiered paper access, the catalog, manual
 * transfer purchases and student sign-in. The database functions these call are tested
 * separately in supabase/tests/access.sql; here they are recording fakes.
 */
import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { authorizePaper, bearerToken, deviceHash, paperAccessMode, type AccessDeps, type PaperTier } from "../lib/access-control.ts";
import { catalogEntries, catalogLinkKind } from "../lib/catalog.ts";
import { handlePaperDownload, type DownloadDeps } from "../lib/paper-download.ts";
import {
  handleCancelOrder, handleCreatePurchase, handleEntitlements, handleOrderStatus, handleProduct, handleSubmitPayment, submitPaymentOutcome, usableMethods,
  type EntitlementRow, type OrderRow, type PaymentMethodRow, type PurchaseDeps,
} from "../lib/purchases.ts";
import { handleRefresh, handleReturn, handleSignIn, handleSignOut, handleSignUp, normalisePhone, type AccountDeps } from "../lib/student-account.ts";
import type { PublishedPaperRow } from "../lib/published-papers.ts";

const TOKEN_A = "token-of-student-a-xxxxxxxxxxxxxxxx";
const TOKEN_B = "token-of-student-b-xxxxxxxxxxxxxxxx";
const TOKEN_STAFF = "token-of-staff-member-xxxxxxxxxxxx";
const TIERED = { VERCEL_ENV: "production", PAPER_ACCESS_MODE: "tiered", DOWNLOAD_LOG_SECRET: "s" };
const OPEN = { VERCEL_ENV: "production", PAPER_ACCESS_MODE: "open", DOWNLOAD_LOG_SECRET: "s" };
const PAY = { STUDIO_ALLOW_LOCAL_WRITES: "true" };

const auth = (token?: string, extra: Record<string, string> = {}) =>
  new Headers({ "x-forwarded-for": "196.188.1.1", "x-device-id": "test-device-0001", ...(token ? { authorization: `Bearer ${token}` } : {}), ...extra });

/** A tiny in-memory model of users, tiers, orders and entitlements. */
class World {
  tiers = new Map<string, PaperTier>([["biology-2016-natural_science", "trial"]]);
  users = new Map([
    [TOKEN_A, { id: "user-a", email: "a@x.et", isStudent: true }],
    [TOKEN_B, { id: "user-b", email: "b@x.et", isStudent: true }],
    [TOKEN_STAFF, { id: "staff-1", email: "admin@x.et", isStudent: false }],
  ]);
  entitled = new Set<string>();
  revoked = new Set<string>();
  price: number | null = 50000;
  methods: PaymentMethodRow[] = [
    { id: "telebirr", display_name: "Telebirr", account_name: "Test Name", account_number: "0000000000", instructions: null, enabled: true, sort_order: 1 },
    { id: "cbe", display_name: "CBE", account_name: null, account_number: null, instructions: null, enabled: false, sort_order: 2 },
  ];
  orders: (OrderRow & { user: string; key: string })[] = [];
  calls: string[] = [];
  limited = false;
  phoneCheckDown = false;

  access(): AccessDeps {
    return {
      paperTier: async (id) => this.tiers.get(id) ?? "paid",
      resolveUser: async (t) => this.users.get(t) ?? null,
      hasEntitlement: async (u) => this.entitled.has(u),
      holdsPhone: async (_u, hash) => this.phoneCheckDown ? { error: true } : hash === deviceHash(auth()),
    };
  }

  /** Mirrors the database functions' rules (tested for real in access.sql). */
  purchase(): PurchaseDeps {
    return {
      resolveUser: async (t) => this.users.get(t) ?? null,
      holdsPhone: async (_u, hash) => this.phoneCheckDown ? { error: true } : hash === deviceHash(auth()),
      product: async () => ({ id: "all_papers_lifetime", title: "All papers", active: true, price_minor: this.price, currency: this.price ? "ETB" : null }),
      paymentMethods: async () => this.methods,
      createOrder: async (user, key) => {
        this.calls.push(`order:${user}`);
        const byKey = this.orders.find((o) => o.key === key);
        if (byKey) return byKey.user === user ? { result: "existing", orderId: byKey.id } : { result: "idempotency_conflict", orderId: null };
        if (!this.price) return { result: "not_for_sale", orderId: null };
        if (usableMethods(this.methods).length === 0) return { result: "no_payment_method", orderId: null };
        if (this.entitled.has(user)) return { result: "already_owned", orderId: null };
        const open = this.orders.find((o) => o.user === user && ["awaiting_payment", "submitted", "under_review"].includes(o.status));
        if (open) return { result: "existing", orderId: open.id };
        const order = {
          id: `0000000${this.orders.length}-0000-4000-8000-000000000000`, reference: `EUEE-TEST000${this.orders.length}`,
          status: "awaiting_payment", amount_minor: this.price, currency: "ETB", payment_method: null, transaction_reference: null,
          declared_amount_minor: null, paid_at: null, submitted_at: null, rejection_reason: null, created_at: "2027-01-01T00:00:00Z", user, key,
        };
        this.orders.push(order);
        return { result: "created", orderId: order.id };
      },
      orderForUser: async (id, user) => {
        const o = this.orders.find((x) => x.id === id && x.user === user);
        if (!o) return null;
        const view: OrderRow & { user?: string; key?: string } = { ...o };
        delete view.user; delete view.key;
        return view;
      },
      submitPayment: async (user, id, sub) => {
        this.calls.push(`submit:${id}`);
        const o = this.orders.find((x) => x.id === id && x.user === user);
        if (!o) return "not_found";
        if (o.status !== "awaiting_payment") return "invalid_state";
        const ref = sub.transactionReference.toUpperCase().replace(/\s/g, "");
        if (!/^[A-Z0-9-]{4,40}$/.test(ref)) return "invalid_reference";
        if (this.orders.some((x) => x.transaction_reference === ref && x.payment_method === sub.method && x.status !== "rejected")) return "reference_in_use";
        Object.assign(o, { status: "submitted", payment_method: sub.method, transaction_reference: ref, declared_amount_minor: sub.declaredAmountMinor, paid_at: sub.paidAt, submitted_at: "2027-01-01T01:00:00Z" });
        return "submitted";
      },
      cancelOrder: async (user, id) => {
        const o = this.orders.find((x) => x.id === id && x.user === user);
        if (!o) return "not_found";
        if (o.status !== "awaiting_payment") return "invalid_state";
        o.status = "cancelled";
        return "cancelled";
      },
      entitlementsForUser: async (user): Promise<EntitlementRow[]> =>
        this.entitled.has(user) || this.revoked.has(user)
          ? [{ product_id: "all_papers_lifetime", status: this.entitled.has(user) ? "active" : "revoked", granted_at: "2027-01-01T00:00:00Z", revoked_at: null }]
          : [],
      rateLimit: async () => !this.limited,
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
    const deps: AccessDeps = { paperTier: async () => ({ error: true }), resolveUser: async () => null, hasEntitlement: async () => true, holdsPhone: async () => true };
    const decision = await authorizePaper("x", auth(TOKEN_A), deps);
    assert.equal(decision.allowed, false);
  });

  it("tiered mode without access deps fails closed", async () => {
    const w = new World(); const d = w.download(); delete d.access;
    const r = await handlePaperDownload("biology-2016-natural_science", "1.0.0", auth(), d, TIERED);
    assert.equal(r.status, 502);
  });

  it("open mode has to be asked for by name: no sign-in needed", async () => {
    const w = new World(); const d = w.download();
    const r = await handlePaperDownload("biology-2017-natural_science", "1.0.0", auth(), d, OPEN);
    assert.equal(r.status, 302);
  });

  it("reads only well-formed bearer tokens", () => {
    assert.equal(bearerToken(new Headers({ authorization: `Bearer ${TOKEN_A}` })), TOKEN_A);
    assert.equal(bearerToken(new Headers({ authorization: "Basic abc" })), null);
    assert.equal(bearerToken(new Headers({ authorization: "Bearer short" })), null);
  });

  it("a missing or mistyped setting never opens the paid papers", async () => {
    assert.equal(paperAccessMode({ PAPER_ACCESS_MODE: "open" }), "open");
    for (const PAPER_ACCESS_MODE of [undefined, "", "tierd", "Tiered", "OPEN", " open", "false"]) {
      const env = { ...TIERED, PAPER_ACCESS_MODE };
      assert.equal(paperAccessMode(env), "tiered", String(PAPER_ACCESS_MODE));
      assert.equal(catalogLinkKind(env), "controlled");
      const w = new World(); const d = w.download();
      assert.equal((await handlePaperDownload("biology-2017-natural_science", "1.0.0", auth(), d, env)).status, 401);
    }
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

describe("buying by manual transfer", () => {
  const submission = (extra: Record<string, unknown> = {}) => ({
    payment_method: "telebirr", transaction_reference: "abc 12345", amount_minor: 50000, paid_at: "2027-01-01T00:30:00Z", payer_name: "Abebe", ...extra,
  });
  async function newOrder(w: World, token = TOKEN_A, key = "key-12345678") {
    return handleCreatePurchase(auth(token), { idempotency_key: key }, w.purchase(), PAY);
  }

  it("is not for sale, and shows no account details, until a price and a complete method exist", async () => {
    const w = new World(); w.price = null;
    const r = await handleProduct(w.purchase());
    assert.equal(r.body.available, false);
    assert.deepEqual(r.body.payment_methods, []);
    assert.equal(r.body.one_time, true);
    assert.equal(r.body.lifetime, true);
    const noMethod = new World(); noMethod.methods.forEach((m) => { m.enabled = false; });
    assert.equal((await handleProduct(noMethod.purchase())).body.available, false);
    assert.equal((await newOrder(noMethod)).status, 503);
  });

  it("lists only enabled, complete payment methods", async () => {
    const r = await handleProduct(new World().purchase());
    assert.equal(r.body.available, true);
    assert.deepEqual((r.body.payment_methods as { id: string }[]).map((m) => m.id), ["telebirr"]);
  });

  it("needs a signed-in student account to buy; a staff token is refused", async () => {
    assert.equal((await newOrder(new World(), "")).status, 401);
    assert.equal((await newOrder(new World(), TOKEN_STAFF)).status, 403);
    assert.equal((await newOrder(new World(), "forged-token-xxxxxxxxxxxxxxxxxxxx")).status, 401);
  });

  it("uses the server's price and product even when the app sends its own", async () => {
    const w = new World();
    const r = await handleCreatePurchase(auth(TOKEN_A),
      { idempotency_key: "key-12345678", amount_minor: 1, currency: "USD", product_id: "cheap", status: "approved" }, w.purchase(), PAY);
    assert.equal(r.status, 201);
    assert.equal(r.body.amount_minor, 50000);
    assert.equal(r.body.currency, "ETB");
    assert.equal(r.body.status, "awaiting_payment", "creating an order never grants access");
    assert.match(String(r.body.reference), /^EUEE-/);
    assert.equal(w.entitled.size, 0);
  });

  it("returns the same order for a repeated request, and one open order per student", async () => {
    const w = new World();
    const a = await newOrder(w);
    const b = await newOrder(w);
    const c = await newOrder(w, TOKEN_A, "another-key-0001");
    assert.equal(b.status, 200);
    assert.equal(a.body.order_id, b.body.order_id);
    assert.equal(a.body.order_id, c.body.order_id);
    assert.equal(w.orders.length, 1);
  });

  it("another student cannot reuse someone's idempotency key", async () => {
    const w = new World();
    await newOrder(w);
    assert.equal((await newOrder(w, TOKEN_B)).status, 409);
  });

  it("a student who already owns it cannot buy again", async () => {
    const w = new World(); w.entitled.add("user-a");
    assert.equal((await newOrder(w)).status, 409);
  });

  it("reporting a transfer marks it submitted and grants nothing", async () => {
    const w = new World(); const id = String((await newOrder(w)).body.order_id);
    const r = await handleSubmitPayment(auth(TOKEN_A), id, submission(), w.purchase(), PAY);
    assert.equal(r.status, 200);
    assert.equal(r.body.status, "submitted");
    assert.equal(r.body.transaction_reference, "ABC12345");
    assert.equal(w.entitled.size, 0);
    const ent = await handleEntitlements(auth(TOKEN_A), w.purchase());
    assert.deepEqual(ent.body.entitlements, []);
  });

  it("a client cannot approve itself: a status field in the body is ignored", async () => {
    const w = new World(); const id = String((await newOrder(w)).body.order_id);
    const r = await handleSubmitPayment(auth(TOKEN_A), id, submission({ status: "approved", entitlement: "active" }), w.purchase(), PAY);
    assert.equal(r.body.status, "submitted");
    assert.equal(w.entitled.size, 0);
  });

  it("refuses a second report, a reused reference, and another student's order", async () => {
    const w = new World();
    const a = String((await newOrder(w)).body.order_id);
    const b = String((await newOrder(w, TOKEN_B, "key-b-12345678")).body.order_id);
    await handleSubmitPayment(auth(TOKEN_A), a, submission(), w.purchase(), PAY);
    assert.equal((await handleSubmitPayment(auth(TOKEN_A), a, submission(), w.purchase(), PAY)).status, 409);
    const reused = await handleSubmitPayment(auth(TOKEN_B), b, submission(), w.purchase(), PAY);
    assert.equal(reused.status, 409);
    assert.equal(reused.body.reason, "reference_in_use");
    assert.equal((await handleSubmitPayment(auth(TOKEN_B), a, submission({ transaction_reference: "ZZZ99999" }), w.purchase(), PAY)).status, 404);
  });

  it("validates the report before touching the database", async () => {
    const w = new World(); const id = String((await newOrder(w)).body.order_id);
    for (const bad of [
      { payment_method: "Telebirr; drop" }, { transaction_reference: 12345 }, { amount_minor: -5 }, { amount_minor: 1.5 },
      { paid_at: "yesterday" }, { payer_name: "x".repeat(81) },
    ]) {
      assert.equal((await handleSubmitPayment(auth(TOKEN_A), id, submission(bad), w.purchase(), PAY)).status, 400, JSON.stringify(bad));
    }
    assert.ok(!w.calls.some((c) => c.startsWith("submit:")));
  });

  it("never accepts a PIN, password or OTP field into the record", async () => {
    const w = new World(); const id = String((await newOrder(w)).body.order_id);
    let seen: unknown;
    const deps = { ...w.purchase(), submitPayment: async (_u: string, _o: string, s: unknown) => { seen = s; return "submitted"; } };
    await handleSubmitPayment(auth(TOKEN_A), id, submission({ pin: "1234", password: "p", otp: "999999" }), deps, PAY);
    assert.deepEqual(Object.keys(seen as object).sort(), ["declaredAmountMinor", "method", "paidAt", "payerName", "transactionReference"]);
  });

  it("a student can cancel only an unpaid order", async () => {
    const w = new World(); const id = String((await newOrder(w)).body.order_id);
    assert.equal((await handleCancelOrder(auth(TOKEN_B), id, w.purchase(), PAY)).status, 409);
    assert.equal((await handleCancelOrder(auth(TOKEN_A), id, w.purchase(), PAY)).status, 200);
    const w2 = new World(); const id2 = String((await newOrder(w2)).body.order_id);
    await handleSubmitPayment(auth(TOKEN_A), id2, submission(), w2.purchase(), PAY);
    assert.equal((await handleCancelOrder(auth(TOKEN_A), id2, w2.purchase(), PAY)).status, 409);
  });

  it("lets a student see only their own order, without the admin's note", async () => {
    const w = new World(); const id = String((await newOrder(w)).body.order_id);
    const mine = await handleOrderStatus(auth(TOKEN_A), id, w.purchase());
    assert.equal(mine.status, 200);
    assert.ok(!("admin_note" in mine.body) && !("decided_by" in mine.body) && !("payer_name" in mine.body));
    assert.equal((await handleOrderStatus(auth(TOKEN_B), id, w.purchase())).status, 404);
    assert.equal((await handleOrderStatus(auth(TOKEN_A), "not-a-uuid", w.purchase())).status, 404);
  });

  it("every write is refused on previews, and rate limited", async () => {
    const w = new World();
    const preview = { VERCEL_ENV: "preview" };
    assert.equal((await handleCreatePurchase(auth(TOKEN_A), { idempotency_key: "key-12345678" }, w.purchase(), preview)).status, 403);
    assert.equal((await handleSubmitPayment(auth(TOKEN_A), "00000000-0000-4000-8000-000000000000", submission(), w.purchase(), preview)).status, 403);
    assert.equal((await handleCancelOrder(auth(TOKEN_A), "00000000-0000-4000-8000-000000000000", w.purchase(), preview)).status, 403);
    assert.deepEqual(w.calls, []);
    w.limited = true;
    assert.equal((await newOrder(w)).status, 429);
  });

  it("access follows the server's entitlement: approved opens paid papers, revoked closes them", async () => {
    const w = new World();
    const d = w.download();
    assert.equal((await handlePaperDownload("biology-2017-natural_science", "1.0.0", auth(TOKEN_A), d, TIERED)).status, 403);
    w.entitled.add("user-a"); // what approve_payment does, as an administrator only
    assert.equal((await handlePaperDownload("biology-2017-natural_science", "1.0.0", auth(TOKEN_A), w.download(), TIERED)).status, 302);
    w.entitled.delete("user-a"); w.revoked.add("user-a"); // revoke_payment
    assert.equal((await handlePaperDownload("biology-2017-natural_science", "1.0.0", auth(TOKEN_A), w.download(), TIERED)).status, 403);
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

describe("one phone for each account", () => {
  const PAID = "physics-2016-natural_science";
  const other = { "x-device-id": "another-phone-0002" };

  it("an unlocked account downloads on its own phone only", async () => {
    const w = new World();
    w.entitled.add("user-a");
    assert.equal((await authorizePaper(PAID, auth(TOKEN_A), w.access())).allowed, true);
    const refused = await authorizePaper(PAID, auth(TOKEN_A, other), w.access());
    assert.ok(!refused.allowed && refused.status === 403 && refused.reason === "other_phone");
  });
  it("a phone that does not say which it is gets nothing, and a failed check is no access", async () => {
    const w = new World();
    w.entitled.add("user-a");
    const silent = auth(TOKEN_A);
    silent.delete("x-device-id");
    assert.equal((await authorizePaper(PAID, silent, w.access())).allowed, false);
    w.phoneCheckDown = true;
    const down = await authorizePaper(PAID, auth(TOKEN_A), w.access());
    assert.ok(!down.allowed && down.status === 502);
    assert.equal((await handleEntitlements(auth(TOKEN_A), w.purchase())).status, 503);
  });
  it("free papers open on any phone, signed in or not", async () => {
    const w = new World();
    assert.equal((await authorizePaper("biology-2016-natural_science", auth(TOKEN_A, other), w.access())).allowed, true);
    assert.equal((await authorizePaper("biology-2016-natural_science", new Headers(), w.access())).allowed, true);
  });
  it("another phone cannot read access, order or report a payment", async () => {
    const w = new World();
    const H = auth(TOKEN_A, other);
    for (const r of [await handleEntitlements(H, w.purchase()), await handleCreatePurchase(H, { idempotency_key: "key-00000001" }, w.purchase(), PAY)]) {
      assert.equal(r.status, 403);
      assert.equal(r.body.reason, "other_phone");
    }
    assert.deepEqual(w.calls, []);
  });
});

describe("student sign-up and sign-in", () => {
  const ENV = { VERCEL_ENV: "production", DOWNLOAD_LOG_SECRET: "s" };
  const PHONE = "+251911223344";
  const PASSWORD = "secret-1";
  const on = (device: string, ip = "196.188.1.1") => new Headers({ "x-forwarded-for": ip, "x-device-id": device });
  const HOME = on("home-phone-0001");
  const FRIEND = on("friend-phone-0002");

  /** Accounts, passwords and phones, by the database functions' rules (tested for real in phone_sign_in.sql). */
  function accounts(opts: { limits?: Map<string, number>; limited?: boolean; authDown?: boolean; raceLost?: boolean; staff?: boolean; enterDown?: boolean } = {}) {
    const users = new Map<string, { id: string; password: string; phone?: string; name?: string; device?: string | null; out?: boolean }>();
    const paid = new Set<string>();
    const log: string[] = [];
    let n = 0;
    const byId = (id: string) => [...users.values()].find((u) => u.id === id)!;
    const session = (id: string) => ({ access_token: `acc-${id}`, refresh_token: `refresh-${id}`, expires_in: 3600, user: { id, isStudent: !opts.staff } });
    const deps: AccountDeps = {
      login: async (phone) => [...users].find(([, u]) => u.phone === phone)?.[0] ?? null,
      createStudent: async (password) => {
        const id = `u${++n}`;
        users.set(`${id}@students.invalid`, { id, password });
        return { id, email: `${id}@students.invalid` };
      },
      register: async (id, phone, name, device) => {
        if (opts.raceLost) return "taken";
        Object.assign(byId(id), { phone, name, device, out: false });
        return "registered";
      },
      removeStudent: async (id) => { log.push(`remove:${id}`); users.delete(`${id}@students.invalid`); },
      signIn: async (email, password) => (opts.authDown ? { error: true } : users.get(email)?.password === password ? session(users.get(email)!.id) : null),
      claimPhone: async (id, device) => {
        const u = byId(id);
        if (u.device && u.device !== device && paid.has(id)) return "other_phone";
        Object.assign(u, { device, out: false });
        return "ok";
      },
      holdsPhone: async (id, device) => byId(id).device === device,
      studentName: async () => "Abebe",
      endSession: async (token) => { log.push(`end:${token}`); },
      refresh: async (t) => (opts.authDown ? { error: true } : /^refresh-u\d+$/.test(t) ? session(t.slice(8)) : null),
      returning: async (device) => {
        if (opts.authDown) return { error: true };
        const found = [...users].find(([, u]) => u.device === device && !u.out);
        return found ? { email: found[0], phone: found[1].phone! } : null;
      },
      enter: async (email) => (opts.enterDown ? { error: true } : session(users.get(email)!.id)),
      forgetPhone: async (device) => {
        if (opts.authDown) return { error: true };
        for (const u of users.values()) if (u.device === device) u.out = true;
        return true;
      },
      // Counts for real when given a map, as rate_limit_take does.
      rateLimit: async (bucket, key, limit) => {
        if (!opts.limits) return !opts.limited;
        const used = opts.limits.get(`${bucket}:${key}`) ?? 0;
        if (used >= limit) return false;
        opts.limits.set(`${bucket}:${key}`, used + 1);
        return true;
      },
    };
    return { deps, log, users, paid, release: (id: string) => { byId(id).device = null; } };
  }
  const signUp = (deps: AccountDeps, h = HOME, body: object = {}) => handleSignUp(h, { name: "Abebe", phone: PHONE, password: PASSWORD, ...body }, deps, ENV);
  const signIn = (deps: AccountDeps, h = HOME, body: object = {}) => handleSignIn(h, { phone: PHONE, password: PASSWORD, ...body }, deps, ENV);
  const refresh = (deps: AccountDeps, h = HOME, token = "refresh-u1") => handleRefresh(h, { refresh_token: token }, deps, ENV);

  it("normalises Ethiopian mobile numbers and refuses anything else", () => {
    for (const ok of ["0911223344", "0911 223 344", "+251911223344", "251911223344", "911223344", "0711-223344"]) {
      assert.match(String(normalisePhone(ok)), /^\+251[79]\d{8}$/, ok);
    }
    for (const bad of ["", "12345", "0811223344", "+1 555 123 4567", "09112233445", null, 911223344]) {
      assert.equal(normalisePhone(bad), null, String(bad));
    }
  });

  it("signs up once, and is signed in at once", async () => {
    const { deps, users } = accounts();
    const r = await signUp(deps, HOME, { name: "  Abebe   Kebede ", phone: "0911 223344" });
    assert.equal(r.status, 201);
    assert.deepEqual(r.body.user, { id: "u1", name: "Abebe Kebede" });
    const u = users.get("u1@students.invalid")!;
    assert.deepEqual([u.phone, u.name], [PHONE, "Abebe Kebede"]);
    const again = await signUp(deps, FRIEND);
    assert.deepEqual([again.status, again.body.reason], [409, "number_taken"]);
    assert.equal(users.size, 1);
  });
  it("the phone that holds the account comes back without a password", async () => {
    const { deps } = accounts();
    await signUp(deps);
    const r = await handleReturn(HOME, deps, ENV);
    assert.equal(r.status, 200);
    assert.deepEqual(r.body.user, { id: "u1", name: "Abebe", phone: PHONE });
    assert.equal(r.body.refresh_token, "refresh-u1");
    for (const other of [FRIEND, new Headers({ "x-forwarded-for": "196.188.1.1" })]) {
      const no = await handleReturn(other, deps, ENV);
      assert.ok(no.status >= 400 && !("access_token" in no.body), JSON.stringify(no));
    }
    assert.deepEqual([(await handleReturn(FRIEND, deps, ENV)).status, (await handleReturn(FRIEND, deps, ENV)).body.reason], [404, "no_account"]);
  });
  it("signing out stops that until the next sign-in", async () => {
    const { deps } = accounts();
    await signUp(deps);
    assert.equal((await handleSignOut(FRIEND, deps, ENV)).status, 200);
    assert.equal((await handleReturn(HOME, deps, ENV)).status, 200, "another phone cannot sign this one out");
    assert.equal((await handleSignOut(HOME, deps, ENV)).status, 200);
    assert.equal((await handleReturn(HOME, deps, ENV)).body.reason, "no_account");
    assert.equal((await signIn(deps)).status, 200);
    assert.equal((await handleReturn(HOME, deps, ENV)).status, 200);
  });
  it("a released phone is not let back in", async () => {
    const { deps, paid, release } = accounts();
    await signUp(deps);
    paid.add("u1");
    release("u1");
    assert.equal((await handleReturn(HOME, deps, ENV)).body.reason, "no_account");
  });
  it("a service that is down, or a limit, is never 'no account'", async () => {
    const down = accounts({ authDown: true });
    assert.equal((await handleReturn(HOME, down.deps, ENV)).status, 503);
    assert.equal((await handleSignOut(HOME, down.deps, ENV)).status, 503);
    const half = accounts({ enterDown: true });
    await signUp(half.deps);
    assert.equal((await handleReturn(HOME, half.deps, ENV)).status, 503);
    const busy = accounts({ limited: true });
    assert.equal((await handleReturn(HOME, busy.deps, ENV)).status, 429);
    assert.equal((await handleSignOut(HOME, busy.deps, ENV)).status, 429);
  });
  it("comes back only as a student, and never from a preview", async () => {
    const staff = accounts({ staff: true });
    await signUp(staff.deps);
    const r = await handleReturn(HOME, staff.deps, ENV);
    assert.ok(r.status >= 400 && !("access_token" in r.body));
    assert.deepEqual(staff.log, ["end:acc-u1"]);
    const { deps } = accounts();
    await signUp(deps);
    assert.equal((await handleReturn(HOME, deps, { VERCEL_ENV: "preview" })).status, 403);
    assert.equal((await handleSignOut(HOME, deps, { VERCEL_ENV: "preview" })).status, 403);
  });
  it("refuses a missing name, number, password or phone id, and creates nothing", async () => {
    const { deps, users } = accounts();
    for (const bad of [{ name: " " }, { name: "x".repeat(61) }, { phone: "0811223344" }, { password: "12345" }, { password: "x".repeat(73) }, { password: undefined }]) {
      assert.equal((await signUp(deps, HOME, bad)).status, 400, JSON.stringify(bad));
    }
    assert.equal((await signUp(deps, new Headers())).body.reason, "no_device");
    assert.equal(users.size, 0);
  });
  it("refuses a password anyone would guess, and creates nothing", async () => {
    const { deps, users } = accounts();
    for (const password of ["123456", "1234567890", "987654321", "000000", "aaaaaaaa", "abcdef", "123123", "qwerty", "Password", "password1", "P@ssw0rd", "ethiopia", "Abebe123", "0911223344", "911223344", "251911223344", "223344"]) {
      const r = await signUp(deps, HOME, { password });
      assert.equal(r.status, 400, password);
      assert.match(String(r.body.error), /too easy to guess/, password);
    }
    assert.equal(users.size, 0);
  });
  it("accepts an ordinary password", async () => {
    for (const password of ["secret-1", "buna4me", "192837", "kokeb tsehay", "ሰላም ለሁሉም"]) {
      assert.equal((await signUp(accounts().deps, HOME, { password })).status, 201, password);
    }
  });
  it("an account made before that rule still signs in", async () => {
    const { deps, users } = accounts();
    await signUp(deps);
    users.get("u1@students.invalid")!.password = "123456";
    assert.equal((await signIn(deps, HOME, { password: "123456" })).status, 200);
  });
  it("two people taking one number at the same moment: the loser leaves nothing behind", async () => {
    const { deps, users, log } = accounts({ raceLost: true });
    assert.equal((await signUp(deps)).status, 409);
    assert.deepEqual(log, ["remove:u1"]);
    assert.equal(users.size, 0);
  });
  it("a wrong password and an unknown number get the same answer", async () => {
    const { deps } = accounts();
    await signUp(deps);
    assert.equal((await signIn(deps)).status, 200);
    const wrong = await signIn(deps, HOME, { password: "secret-2" });
    assert.equal(wrong.status, 401);
    assert.deepEqual(wrong, await signIn(deps, HOME, { phone: "0922334455" }));
  });
  it("without access the account moves to the new phone, and the old one is out", async () => {
    const { deps } = accounts();
    await signUp(deps);
    assert.equal((await signIn(deps, FRIEND)).status, 200);
    assert.equal((await refresh(deps, HOME)).body.reason, "other_phone");
    assert.equal((await refresh(deps, FRIEND)).status, 200);
  });
  it("with access a friend's phone is refused, and the student's own keeps working", async () => {
    const { deps, paid, log, release } = accounts();
    await signUp(deps);
    paid.add("u1");
    const r = await signIn(deps, FRIEND);
    assert.deepEqual([r.status, r.body.reason, r.body.access_token], [403, "other_phone", undefined]);
    assert.deepEqual(log, ["end:acc-u1"], "the refused session is ended");
    assert.equal((await refresh(deps, HOME)).status, 200);
    release("u1");
    assert.equal((await refresh(deps, HOME)).status, 403, "after support releases it, the old phone is out");
    assert.equal((await signIn(deps, FRIEND)).status, 200);
    assert.equal((await signIn(deps, HOME)).status, 403, "and cannot take it back");
  });
  it("refuses to sign a staff account into the student app", async () => {
    const { deps } = accounts();
    await signUp(deps);
    const staff = accounts({ staff: true });
    await staff.deps.createStudent(PASSWORD);
    await staff.deps.register("u1", PHONE, "Staff", "d");
    assert.equal((await signIn(staff.deps)).status, 401);
  });
  it("someone guessing from one place cannot lock the owner out", async () => {
    const { deps } = accounts({ limits: new Map() });
    await signUp(deps);
    const statuses: number[] = [];
    for (let i = 0; i < 200; i++) statuses.push((await signIn(deps, on("guesser-0001", "10.0.0.1"), { password: "guess-1" })).status);
    assert.equal(statuses.filter((s) => s === 401).length, 10, "ten guesses, then refused");
    assert.equal((await signIn(deps, on("home-phone-0001", "10.0.0.2"))).status, 200);
  });
  it("caps guesses at one number from everywhere together", async () => {
    const { deps } = accounts({ limits: new Map() });
    await signUp(deps);
    let guesses = 0;
    for (let i = 0; i < 200; i++) if ((await signIn(deps, on("guesser-0001", `10.0.1.${i}`), { password: "guess-1" })).status === 401) guesses++;
    assert.equal(guesses, 50);
  });
  it("a class on one network can sign up together, and one phone cannot take many numbers", async () => {
    const { deps } = accounts({ limits: new Map() });
    for (let i = 0; i < 60; i++) assert.equal((await signUp(deps, on(`class-phone-${1000 + i}`), { phone: `09112200${10 + i}` })).status, 201);
    const one = [];
    for (let i = 0; i < 7; i++) one.push((await signUp(deps, on("greedy-phone-1"), { phone: `09330000${10 + i}` })).status);
    assert.deepEqual(one, [201, 201, 201, 201, 201, 429, 429]);
  });
  it("a refused limiter stops everything", async () => {
    const { deps, users } = accounts({ limited: true });
    for (const r of [await signUp(deps), await signIn(deps), await refresh(deps)]) assert.equal(r.status, 429);
    assert.equal(users.size, 0);
  });
  it("a sign-in service that is down is not a wrong password or an expired session", async () => {
    const down = accounts({ authDown: true });
    const made = await signUp(down.deps);
    assert.deepEqual([made.status, made.body.reason], [503, "sign_in"], "the account exists; the student is told to sign in");
    assert.equal((await signIn(down.deps)).status, 503);
    assert.equal((await refresh(down.deps)).status, 503);
  });
  it("a refresh that cannot check the phone still hands over the new token", async () => {
    const { deps } = accounts();
    await signUp(deps);
    assert.equal((await refresh({ ...deps, holdsPhone: async () => ({ error: true }) })).status, 200);
    assert.equal((await refresh(deps, HOME, "bad-refresh-token")).status, 401);
  });
  it("is refused on previews", async () => {
    const { deps, users } = accounts();
    assert.equal((await handleSignUp(HOME, { name: "Abebe", phone: PHONE, password: PASSWORD }, deps, { VERCEL_ENV: "preview" })).status, 403);
    assert.equal(users.size, 0);
  });
});

describe("submit_payment outcome (PAY-2)", () => {
  it("a concurrent duplicate transfer reads as reference_in_use", () => {
    assert.equal(submitPaymentOutcome(null, { code: "23505", message: 'duplicate key value violates unique constraint "purchase_orders_txn_once"' }), "reference_in_use");
  });
  it("other database errors stay generic", () => {
    assert.deepEqual(submitPaymentOutcome(null, { code: "23505", message: 'duplicate key value violates unique constraint "other"' }), { error: true });
    assert.deepEqual(submitPaymentOutcome(null, { code: "57014", message: "canceling statement" }), { error: true });
  });
  it("passes the function's own answer through", () => {
    assert.equal(submitPaymentOutcome("submitted", null), "submitted");
    assert.deepEqual(submitPaymentOutcome(42, null), { error: true });
  });
});
