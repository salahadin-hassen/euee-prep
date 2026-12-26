/**
 * The code that really talks to Supabase for accounts, access and purchases,
 * with a stand-in client: which function is called, with what, and what each
 * kind of answer turns into. The database functions themselves are tested in
 * supabase/tests.
 */
import assert from "node:assert/strict";
import { describe, it } from "node:test";
import { supabaseAccessDeps } from "../lib/access-control.ts";
import { supabasePurchaseDeps } from "../lib/purchases.ts";
import { supabaseAccountDeps } from "../lib/student-account.ts";

type Answer = { data?: unknown; error?: { status?: number; message?: string; code?: string } | null };

function admin(answers: Record<string, Answer> = {}) {
  const calls: [string, unknown][] = [];
  const reply = (name: string, args: unknown) => {
    calls.push([name, args]);
    return Promise.resolve({ data: null, error: null, ...answers[name] });
  };
  return {
    calls,
    rpc: (name: string, args: unknown) => reply(name, args),
    auth: { getUser: (t: string) => reply("getUser", t), admin: { createUser: (a: unknown) => reply("createUser", a) } },
  };
}
const publicClient = (answers: Record<string, Answer>) => () => ({
  auth: Object.fromEntries(["signInWithOtp", "verifyOtp", "refreshSession"].map((n) => [n, async () => ({ data: null, error: null, ...answers[n] })])),
});
const session = (type?: string) => ({
  session: { access_token: "a", refresh_token: "r", expires_in: 3600 },
  user: { id: "u1", email: "s@x.et", app_metadata: type ? { account_type: type } : {}, user_metadata: { account_type: "student" } },
});

describe("access", () => {
  it("tells a refused token from a service that did not answer", async () => {
    const resolve = (a: Answer) => supabaseAccessDeps(admin({ getUser: a })).resolveUser("t");
    assert.equal(await resolve({ error: { status: 401 } }), null);
    assert.equal(await resolve({ error: { status: 403 } }), null);
    for (const status of [undefined, 0, 429, 500, 503]) assert.deepEqual(await resolve({ error: { status } }), { error: true }, String(status));
  });
  it("takes the account type only from what the student cannot edit", async () => {
    const isStudent = async (type?: string) => ((await supabaseAccessDeps(admin({ getUser: { data: { user: session(type).user } } })).resolveUser("t")) as { isStudent: boolean }).isStudent;
    assert.equal(await isStudent("student"), true);
    assert.equal(await isStudent(), false);
  });
  it("an unexpected answer is an error, never access", async () => {
    for (const data of [null, "free", 1]) {
      const deps = supabaseAccessDeps(admin({ paper_tier: { data }, has_entitlement: { data } }));
      assert.deepEqual(await deps.paperTier("p"), { error: true });
      assert.deepEqual(await deps.hasEntitlement("u"), { error: true });
    }
    const db = admin({ has_entitlement: { data: true } });
    assert.equal(await supabaseAccessDeps(db).hasEntitlement("u1"), true);
    assert.deepEqual(db.calls, [["has_entitlement", { p_user_id: "u1", p_product_id: "all_papers_lifetime" }]]);
  });
});

describe("accounts", () => {
  it("creates students with the type set by the server", async () => {
    const db = admin();
    assert.equal(await supabaseAccountDeps(db, publicClient({})).createStudent("s@x.et"), true);
    assert.deepEqual(db.calls, [["createUser", { email: "s@x.et", email_confirm: true, app_metadata: { account_type: "student" } }]]);
  });
  it("reads the email service's answers", async () => {
    const send = (error: Answer["error"]) => supabaseAccountDeps(admin(), publicClient({ signInWithOtp: { error } })).sendCode("s@x.et");
    assert.equal(await send(null), "sent");
    assert.equal(await send({ status: 429 }), "limited");
    assert.equal(await send({ status: 500 }), "failed");
  });
  it("wrong code, service down and a good code are three different things", async () => {
    const verify = (a: Answer) => supabaseAccountDeps(admin(), publicClient({ verifyOtp: a, refreshSession: a })).verifyCode("s@x.et", "123456");
    assert.equal(await verify({ error: { status: 403 } }), null);
    assert.deepEqual(await verify({ error: { status: 502 } }), { error: true });
    const good = await verify({ data: session("student") });
    assert.ok(good && !("error" in good) && good.user.isStudent && good.access_token === "a");
  });
  it("the limiter refuses when it cannot count", async () => {
    const take = (a: Answer) => supabaseAccountDeps(admin({ rate_limit_take: a }), publicClient({})).rateLimit("b", "k", 1, 60);
    assert.equal(await take({ data: true }), true);
    assert.equal(await take({ data: false }), false);
    assert.equal(await take({ data: null }), false);
    assert.equal(await take({ data: true, error: { message: "down" } }), false);
  });
});

describe("purchases", () => {
  it("submits exactly what the database function takes", async () => {
    const db = admin({ submit_payment: { data: "submitted" } });
    const deps = supabasePurchaseDeps(db, async () => null);
    const outcome = await deps.submitPayment("u1", "o1", { method: "cbe", transactionReference: "FT1", declaredAmountMinor: 10000, paidAt: "2026-12-26T09:00:00.000Z", payerName: null });
    assert.equal(outcome, "submitted");
    assert.deepEqual(db.calls, [["submit_payment", {
      p_user_id: "u1", p_order_id: "o1", p_method: "cbe", p_transaction_reference: "FT1",
      p_declared_amount_minor: 10000, p_paid_at: "2026-12-26T09:00:00.000Z", p_payer_name: null,
    }]]);
  });
});
