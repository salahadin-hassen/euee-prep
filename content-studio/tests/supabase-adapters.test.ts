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
    auth: { getUser: (t: string) => reply("getUser", t), admin: { createUser: (a: unknown) => reply("createUser", a), generateLink: (a: unknown) => reply("generateLink", a) } },
  };
}
const publicClient = (answers: Record<string, Answer>) => () => ({
  auth: Object.fromEntries(["signInWithPassword", "refreshSession", "verifyOtp"].map((n) => [n, async () => ({ data: null, error: null, ...answers[n] })])),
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
  it("creates students with the type set by the server and an address nobody has", async () => {
    const db = admin({ createUser: { data: { user: { id: "u1" } } } });
    const made = await supabaseAccountDeps(db, publicClient({})).createStudent("secret-1");
    assert.ok(!("error" in made) && made.id === "u1");
    assert.match(made.email, /^[0-9a-f-]{36}@students\.invalid$/);
    assert.deepEqual(db.calls, [["createUser", { email: made.email, password: "secret-1", email_confirm: true, app_metadata: { account_type: "student" } }]]);
  });
  it("wrong password, service down and a good one are three different things", async () => {
    const signIn = (a: Answer) => supabaseAccountDeps(admin(), publicClient({ signInWithPassword: a })).signIn("s@students.invalid", "secret-1");
    assert.equal(await signIn({ error: { status: 400 } }), null);
    assert.deepEqual(await signIn({ error: { status: 502 } }), { error: true });
    const good = await signIn({ data: session("student") });
    assert.ok(good && !("error" in good) && good.user.isStudent && good.access_token === "a");
  });
  it("an unexpected answer about a number or a phone is an error, never a yes", async () => {
    const deps = supabaseAccountDeps(admin({ student_login: { data: 1 }, register_student: { data: "invalid" }, claim_student_phone: { data: "not_found" }, is_student_phone: { data: null } }), publicClient({}));
    assert.deepEqual(await deps.login("+251911223344"), { error: true });
    assert.deepEqual(await deps.register("u", "+251911223344", "Abebe", "h"), { error: true });
    assert.deepEqual(await deps.claimPhone("u", "h"), { error: true });
    assert.deepEqual(await deps.holdsPhone("u", "h"), { error: true });
  });
  it("the account of a phone: found, none, or could not say", async () => {
    const back = (a: Answer) => supabaseAccountDeps(admin({ returning_student: a }), publicClient({})).returning("h");
    assert.deepEqual(await back({ data: [{ email: "s@students.invalid", phone: "+251911223344" }] }), { email: "s@students.invalid", phone: "+251911223344" });
    assert.equal(await back({ data: [] }), null);
    for (const a of [{ data: null }, { data: [{ email: null, phone: null }] }, { data: [], error: { message: "down" } }]) assert.deepEqual(await back(a), { error: true });
  });
  it("enters without the password through a link that is never sent", async () => {
    const db = admin({ generateLink: { data: { properties: { hashed_token: "hash" } } } });
    const good = await supabaseAccountDeps(db, publicClient({ verifyOtp: { data: session("student") } })).enter("s@students.invalid");
    assert.ok(good && !("error" in good) && good.user.isStudent && good.refresh_token === "r");
    assert.deepEqual(db.calls, [["generateLink", { type: "magiclink", email: "s@students.invalid" }]]);
    for (const [link, otp] of [[{ data: null, error: { status: 500 } }, {}], [{ data: { properties: {} } }, {}], [{ data: { properties: { hashed_token: "x" } } }, { error: { status: 403 } }]] as [Answer, Answer][]) {
      assert.deepEqual(await supabaseAccountDeps(admin({ generateLink: link }), publicClient({ verifyOtp: otp })).enter("s@students.invalid"), { error: true });
    }
  });
  it("forgetting a phone says when it could not", async () => {
    const forget = (a: Answer) => supabaseAccountDeps(admin({ forget_student_phone: a }), publicClient({})).forgetPhone("h");
    assert.equal(await forget({ data: null }), true);
    assert.deepEqual(await forget({ error: { message: "down" } }), { error: true });
  });
  it("a name that cannot be read is left out, not an error", async () => {
    const name = (a: () => Promise<Answer>) => {
      const row = { select: () => row, eq: () => row, maybeSingle: a };
      return supabaseAccountDeps({ ...admin(), from: () => row }, publicClient({})).studentName("u");
    };
    assert.equal(await name(async () => ({ data: { name: "Abebe" } })), "Abebe");
    assert.equal(await name(async () => ({ data: { name: null } })), null);
    assert.equal(await name(async () => ({ data: null, error: { message: "down" } })), null);
    assert.equal(await name(async () => { throw new Error("network"); }), null);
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
  it("reads an order only together with its owner", async () => {
    const filters: [string, unknown][] = [];
    const query = {
      select: () => query,
      eq: (column: string, value: unknown) => { filters.push([column, value]); return query; },
      maybeSingle: async () => ({ data: null, error: null }),
    };
    const tables: string[] = [];
    const db = { from: (table: string) => { tables.push(table); return query; } };
    assert.equal(await supabasePurchaseDeps(db, async () => null).orderForUser("o1", "u1"), null);
    assert.deepEqual(tables, ["purchase_orders"]);
    assert.deepEqual(filters, [["id", "o1"], ["user_id", "u1"]]);
  });
});
