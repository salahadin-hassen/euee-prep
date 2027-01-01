/**
 * The admin site outside the database. The rules about money and access are
 * tested in content-studio/supabase/tests/admin_site.sql.
 */
import assert from "node:assert/strict";
import { readFileSync, readdirSync } from "node:fs";
import { join } from "node:path";
import { describe, it } from "node:test";
import { ago, day, money, parseMoney, parsePhone, today, when } from "../lib/format.ts";
import { serverHealth, tasks, type Home, type ServerHealth } from "../lib/health.ts";
import { historyText } from "../lib/history.ts";
import { CHECK_REASONS, checkSummary, compare, needsBankNumber, paymentsCsv, type BankCheck, type Order } from "../lib/payments.ts";
import { sessionCookie, supabaseEnv } from "../lib/session.ts";
import { writesAllowed } from "../lib/writes.ts";

const ROOT = join(import.meta.dirname, "..");
const NOW = Date.parse("2026-12-26T12:00:00Z");
const hours = (n: number) => new Date(NOW - n * 3600_000).toISOString();

describe("amounts and times", () => {
  it("birr", () => {
    assert.deepEqual([10000, 123450, 0, -5000, null].map(money), ["100 birr", "1,234.50 birr", "0 birr", "−50 birr", "–"]);
    assert.deepEqual(["100", "1,250.5", " 99.99 "].map(parseMoney), [10000, 125050, 9999]);
    for (const bad of ["", "0", "-5", "1.234", "abc", "1e3", "১00"]) assert.equal(parseMoney(bad), null, bad);
  });
  it("Ethiopian time, whatever the server's", () => {
    assert.match(when("2027-01-04T22:30:00Z"), /5 Jan 2027,? 01:30/);
    assert.equal(day("2027-01-04T22:30:00Z"), "5 Jan 2027");
    assert.equal(today(new Date("2027-01-04T22:30:00Z")), "2027-01-05");
  });
  it("how long ago", () => assert.deepEqual([hours(0), hours(1), hours(30), hours(72), null].map((t) => ago(t, NOW)), ["just now", "1 hour ago", "30 hours ago", "3 days ago", "never"]));
});

const home = (patch: (h: Home) => void = () => {}): Home => {
  const h: Home = {
    generated_at: hours(0), payments: { waiting: 0, oldest_waiting_at: null, checking: 0, sold_total: 5, earned_total: 50000, sold_30d: 5, earned_30d: 50000, refunded_30d: 0, automatic_30d: 0 },
    students: { total: 9, new_7d: 1, with_access: 5, free_access: 0 }, content: { papers: 52, free_papers: 3, notes: 7, hidden: 0 }, downloads: { allowed_24h: 10, refused_24h: 1 },
    errors: { open: 0, open_fatal: 0, times_today: 0 }, checker: { mode: "off", last_seen_at: null, daily_limit: 20, automatic_24h: 0 },
    selling: { price_minor: 10000, currency: "ETB", methods: 2 }, security_7d: { price: 0, accounts: 0, roles: 0 }, days: [],
  };
  patch(h);
  return h;
};
const up: ServerHealth = { configured: true, probes: [{ name: "Paper list", ok: true, ms: 5, detail: "52 listed" }], papers: 52, selling: true };
const list = (h: Home, s: ServerHealth = up) => tasks(h, s, NOW).map((t) => `${t.urgent ? "!" : ""}${t.text}`);

describe("what needs the administrator", () => {
  it("nothing on a quiet day", () => assert.deepEqual(list(home()), []));
  it("payments: today, then urgent after a day; the checker's own are said to be so", () => {
    assert.deepEqual(list(home((h) => { h.payments.waiting = 2; h.payments.oldest_waiting_at = hours(3); })), ["2 payments to check"]);
    assert.deepEqual(list(home((h) => { h.payments.waiting = 1; h.payments.oldest_waiting_at = hours(25); })), ["!1 payment to check"]);
    const busy = (waiting: number) => home((h) => { h.checker = { ...h.checker, mode: "on", last_seen_at: hours(0) }; h.payments = { ...h.payments, waiting, checking: 2, oldest_waiting_at: hours(1) }; });
    assert.deepEqual(list(busy(2)), ["2 payments being checked automatically"]);
    assert.deepEqual(list(busy(3)), ["3 payments to check"]);
  });
  it("what stops students comes first", () => {
    const h = home((x) => { x.content.free_papers = 0; x.selling.price_minor = null; x.security_7d.price = 1; });
    assert.deepEqual(list(h, { ...up, papers: 40, probes: [{ name: "Buying", ok: false, ms: 9, detail: "did not answer" }] }),
      ["!Buying is not working for students", "!Students see fewer papers than you published", "!No paper is free", "!Papers are locked but nobody can buy", "1 sensitive change this week"]);
  });
  it("hidden papers are not missing papers", () => assert.deepEqual(list(home((h) => { h.content.hidden = 2; }), { ...up, papers: 50 }), []));
  it("a silent checker matters only when it is switched on", () => {
    assert.deepEqual(list(home((h) => { h.checker.mode = "shadow"; h.checker.last_seen_at = hours(1); })), ["!The payment checker has stopped"]);
    assert.deepEqual(list(home((h) => { h.checker.mode = "on"; h.checker.last_seen_at = hours(0.1); })), []);
  });
  it("broken screens are urgent, other errors are not", () => {
    assert.deepEqual(list(home((h) => { h.errors = { open: 2, open_fatal: 1, times_today: 4 }; })), ["!1 screen in the app is breaking"]);
    assert.deepEqual(list(home((h) => { h.errors.open = 2; })), ["2 app errors to look at"]);
  });
});

describe("asking the app's server", () => {
  const reply = (answers: Record<string, Response | Error>) => async (url: string) => {
    const a = answers[new URL(url).pathname];
    if (a instanceof Error) throw a;
    return a ?? Response.json({});
  };
  it("sees papers, prices and failures", async () => {
    const h = await serverHealth("https://app.test/", reply({ "/api/published-papers": Response.json({ papers: [{ access: "paid" }] }), "/api/notes": new Error("down"), "/api/purchases/product": new Response("", { status: 500 }) }));
    assert.deepEqual([h.papers, h.selling, h.probes.map((p) => p.ok)], [1, true, [true, false, false]]);
  });
  it("a web page where a list should be is not a working server", async () => {
    const h = await serverHealth("https://app.test", reply({ "/api/published-papers": new Response("<html>") }));
    assert.deepEqual([h.papers, h.probes[0].ok], [null, false]);
  });
  it("without an address says so", async () => assert.equal((await serverHealth("")).configured, false));
});

const check = (o: Partial<BankCheck> = {}): BankCheck => ({
  state: "done", outcome: "would_approve", reason: null, attempts: 1, provider_reference: "CLQ1TEST01", provider_status: "COMPLETED", amount_minor: 10000, paid_at: hours(1),
  payer_name: "A", receiver_name: "TEST ACCOUNT", receiver_account: "2519****0000", note_matches: true, checked_at: hours(0), ...o,
});
const order = (o: Partial<Order> = {}): Order => ({
  id: "1", reference: "EUEE-TEST2345", status: "submitted", user_id: "u", name: null, email: "s@example.test", phone: "+251911000000", amount_minor: 10000, currency: "ETB", method: "telebirr",
  transaction_reference: "CLQ1TEST01", declared_amount_minor: 10000, paid_at: hours(1), payer_name: "=HYPERLINK(1)", submitted_at: hours(1), created_at: hours(2), decided_at: null, decided_by: null,
  rejection_reason: null, admin_note: null, revoked_at: null, revoke_reason: null, has_access: false, check: check(), ...o,
});
const wrong = (o: Order) => compare(o, { account_name: "Test Account", account_number: "0911000000" }).filter((r) => r.ok === false).map((r) => r.label);

describe("one payment", () => {
  it("a good receipt has nothing marked", () => assert.deepEqual(wrong(order()), []));
  it("marks the row that is wrong", () => {
    assert.deepEqual(wrong(order({ check: check({ amount_minor: 5000, reason: "wrong_amount" }) })), ["Amount"]);
    assert.deepEqual(wrong(order({ check: check({ reason: "wrong_receiver" }) })), ["Paid to"]);
    assert.deepEqual(wrong(order({ check: check({ paid_at: hours(5) }) })), ["Sent at"]);
    assert.deepEqual(wrong(order({ check: check({ reason: "transfer_already_used" }) })), ["Transfer number"]);
    assert.deepEqual(wrong(order({ check: check({ note_matches: false }) })), ["Note on the transfer"]);
    assert.deepEqual(wrong(order({ check: check({ provider_status: "FAILED" }) })), ["Status at the bank"]);
  });
  it("asks for the bank's number only when nothing names it", () => {
    const cbe = (transaction_reference: string, c: BankCheck | null = null) => needsBankNumber(order({ method: "cbe", transaction_reference, check: c }));
    assert.equal(cbe("v2-receiptLink0001"), true);
    assert.equal(cbe("v2-receiptLink0001", check({ provider_reference: null })), true);
    assert.equal(cbe("v2-receiptLink0001", check({ provider_reference: "FT26362ABCDE" })), false);
    assert.equal(cbe("FT26362ABCDE"), false);
    assert.equal(needsBankNumber(order({ check: null })), false);
  });
  it("before the bank answers, only the student's own words are compared", () => {
    const waiting = check({ state: "queued", outcome: null, checked_at: null, provider_reference: null });
    assert.deepEqual(wrong(order({ check: waiting, declared_amount_minor: 5000 })), ["Amount"]);
    assert.match(checkSummary({ ...waiting, reason: "bank_unreachable" }), /^Waiting .* did not answer/);
  });
  it("every reason the database can give has words", () => {
    const sql = readFileSync(join(ROOT, "../content-studio/supabase/migrations/20261227000000_payment_checker.sql"), "utf8");
    const settle = sql.slice(sql.indexOf("v_reason := case"), sql.indexOf("v_outcome := case"));
    const reasons = [...settle.matchAll(/then\s+'([a-z_]+)'/g)].map((m) => m[1]);
    assert.ok(reasons.length >= 15);
    for (const r of [...reasons, "bank_unreachable", "receipt_not_found", "receipt_unreadable", "no_receipt_id", "checker_failed"]) assert.ok(r in CHECK_REASONS, r);
  });
  it("the spreadsheet cannot run a formula a student typed", () => {
    const csv = paymentsCsv([order({ status: "approved", check: null, email: 'a"b@example.test' })]);
    assert.match(csv, /"'=HYPERLINK\(1\)"/);
    assert.match(csv, /"a""b@example.test"/);
    assert.match(csv, /"100\.00"/);
  });
});

it("phone numbers are read the way the app reads them", () => {
  for (const ok of ["0911223344", "0711 223344", "+251911223344", "911223344"]) assert.match(parsePhone(ok) ?? "", /^\+251[79]\d{8}$/, ok);
  for (const bad of ["", "0811223344", "09112233445", "abc"]) assert.equal(parsePhone(bad), null, bad);
});

it("history reads as sentences", () => {
  const say = (action: string, before: Record<string, unknown> | null, after: Record<string, unknown> | null) => historyText({ id: 1, at: "", action, entity_key: null, actor: null, before, after });
  assert.equal(say("products.update", { price_minor: null }, { price_minor: 10000 }), "Price changed from none to 100 birr");
  assert.equal(say("payment_methods.update", { account_number: "1", enabled: false }, { account_number: "2", enabled: true }), "Payment account changed: number, switched on");
  assert.equal(say("content.hidden", null, { reason: "Wrong key" }), "Hidden from the app: Wrong key");
  assert.equal(say("something.new_thing", null, null), "something new thing");
});

describe("safety", () => {
  it("only the production deployment changes anything", () => {
    for (const [env, want] of [[{ VERCEL_ENV: "production" }, true], [{ VERCEL_ENV: "preview", ADMIN_ALLOW_LOCAL_WRITES: "true" }, false], [{ VERCEL: "1", ADMIN_ALLOW_LOCAL_WRITES: "true" }, false],
      [{}, false], [{ ADMIN_ALLOW_LOCAL_WRITES: "true" }, true]] as const) assert.equal(writesAllowed(env), want, JSON.stringify(env));
  });
  it("the site refuses to start with the secret key", () => {
    const with_ = (key: string) => { process.env.SUPABASE_URL = "https://x.test"; process.env.SUPABASE_PUBLISHABLE_KEY = key; return supabaseEnv; };
    const jwt = (role: string) => `a.${Buffer.from(JSON.stringify({ role })).toString("base64url")}.c`;
    assert.doesNotThrow(with_("sb_publishable_x")); assert.doesNotThrow(with_(jwt("anon")));
    assert.throws(with_("sb_secret_x")); assert.throws(with_(jwt("service_role"))); assert.throws(with_(""));
  });
  it("the sign-in cookie is out of reach of scripts, and signing out clears it", () => {
    const c = sessionCookie({ httpOnly: false });
    assert.deepEqual([c.httpOnly, c.sameSite, c.path], [true, "lax", "/"]);
    assert.equal(sessionCookie({ maxAge: 0 }).maxAge, 0);
  });
  it("no page or button goes around the database's own checks", () => {
    const files = ["app", "components", "lib"].flatMap((d) => readdirSync(join(ROOT, d), { recursive: true, encoding: "utf8" }).filter((f) => /\.tsx?$/.test(f)).map((f) => `${d}/${f}`));
    for (const f of files) {
      const s = readFileSync(join(ROOT, f), "utf8");
      if (f !== "lib/session.ts") assert.doesNotMatch(s, /SERVICE_ROLE|service_role|sb_secret/, f);
      assert.doesNotMatch(s, /dangerouslySetInnerHTML|NEXT_PUBLIC_/, f);
      if (f !== "lib/notes-upload.ts") assert.doesNotMatch(s, /\.from\("/, f);
    }
    const actions = readFileSync(join(ROOT, "app/actions.ts"), "utf8");
    const bodies = actions.split(/\nexport (?:const|async function) /).slice(1).filter((b) => !b.startsWith("signOut") && !b.startsWith("checkCode"));
    for (const b of bodies) assert.match(b, /run\("|writesAllowed\(\)/, b.slice(0, 40));
  });
});
