/**
 * The payment checker outside the database: reading receipts, opening them, the
 * two routes' handlers and the program itself. All receipts here are made up,
 * in the shape the banks' pages were seen to have. The rules that approve or
 * refuse are tested in supabase/tests/payment_checker.sql.
 */
import assert from "node:assert/strict";
import { createServer } from "node:http";
import { describe, it } from "node:test";
import { fetchReceipt, MAX_RECEIPT_BYTES } from "../lib/payment-checker/fetch.ts";
import { amountToMinor, cbeTime, readCbeReceipt, readTelebirrReceipt, referenceFromInput, telebirrTime, type Receipt } from "../lib/payment-checker/receipts.ts";
import { handleClaim, handleResult, supabaseCheckerDeps, type CheckerDeps, type Claim } from "../lib/payment-checker/server.ts";
import { checkSummary } from "../lib/payment-review.ts";
import { checkOne, readConfig } from "../scripts/payment-checker.ts";

const SECRET = "test-only-payment-checker-secret-0001";
const ENV = { STUDIO_ALLOW_LOCAL_WRITES: "true", PAYMENT_CHECKER_SECRET: SECRET };
const ID = "00000000-0000-4000-8000-000000000001";
const LEASE = "00000000-0000-4000-8000-000000000002";

const row = (label: string, value: string) => `<tr><td>አማርኛ/${label}</td><td> ${value}&nbsp;</td></tr>`;
function telebirrPage({ status = "Completed", amount = "500.00 Birr", time = "26-12-2026 14:30:05", ref = "CLQ1TEST01",
  note = "EUEE-TEST2345", account = "2519****0000", extra = "" } = {}) {
  return `<html><head><title>telebirr receipt</title><style>td{}</style></head><body><!-- <td>Invoice No.</td> --><table>
    ${row("Payer Name", "Abebe &amp; Test")}${row("Payer telebirr no.", "2519****1111")}${row("Credited Party name", "Test  Account")}
    ${row("Credited party account no", account)}${row("transaction status", status)}</table>
    <table><tr><td>የክፍያ ቁጥር/Invoice No.</td><td>ቀን/Payment date</td><td>መጠን/Settled Amount</td></tr>
    <tr><td>${ref}</td><td>${time}</td><td>${amount}</td></tr>${row("Customer Note", note)}${extra}</table></body></html>`;
}
const cbeBody = (change: Record<string, unknown> = {}) => JSON.stringify({
  payment: {
    referenceNo: "FT26360TEST1", payer: "ABEBE TEST", payerAccount: "1****1685", receiver: "TEST ACCOUNT", receiverAccount: "1****6171",
    amount: "1,000.00 ETB", dateTime: "Dec 26, 2026, 2:30 PM", status: "COMPLETED", reason: "EUEE-TEST2345", ...change,
  },
});
const CBE_NOT_FOUND = JSON.stringify({ error: true, statusCode: 502, message: "Could not retrieve the transaction. Please try again later." });

describe("reading a Telebirr receipt", () => {
  const read = (o?: Parameters<typeof telebirrPage>[0]) => readTelebirrReceipt(telebirrPage(o));
  const receipt = (o?: Parameters<typeof telebirrPage>[0]) => {
    const r = read(o);
    assert.equal(r.kind, "receipt", JSON.stringify(r));
    return (r as { receipt: Receipt }).receipt;
  };

  it("reads every fact", () => {
    assert.deepEqual(receipt(), {
      reference: "CLQ1TEST01", status: "COMPLETED", amountMinor: 50000, currency: "ETB", paidAt: "2026-12-26T11:30:05.000Z",
      payerName: "Abebe & Test", receiverName: "Test Account", receiverAccount: "2519****0000", note: "EUEE-TEST2345",
    });
    assert.equal(receipt({ amount: "1,000.00 Birr" }).amountMinor, 100000);
  });
  it("only Completed is completed", () => {
    for (const status of ["Failed", "Pending", "Not Completed", "Completed (reversed)", "Incomplete"]) assert.notEqual(receipt({ status }).status, "COMPLETED", status);
  });
  it("a page with anything missing, repeated or odd is unreadable", () => {
    for (const [what, page] of Object.entries({
      "a second amount": telebirrPage({ extra: row("Settled Amount", "500.00 Birr") }),
      "a second status, written in the payer's note": telebirrPage({ status: "Failed", note: "x</td></tr><tr><td>transaction status</td><td>Completed" }),
      "no status": telebirrPage().replace("transaction status", "something else"),
      "an empty status": telebirrPage({ status: "" }),
      "no receiver": telebirrPage().replace("Credited Party name", "Shop"),
      "no amount": telebirrPage({ amount: "" }),
      "dollars": telebirrPage({ amount: "500.00 USD" }),
      "a negative amount": telebirrPage({ amount: "-500.00 Birr" }),
      "a bad date": telebirrPage({ time: "31-02-2026 10:00:00" }),
      "columns in another order": telebirrPage().replace("Payment date", "X").replace("Settled Amount", "Payment date").replace("X", "Settled Amount"),
      "a login page": "<html>Please sign in</html>",
      "nothing": "",
    })) assert.equal(readTelebirrReceipt(page).kind, "unreadable", what);
  });
  it("knows Telebirr's no-such-receipt page", () => {
    assert.equal(readTelebirrReceipt("<h1>This request is not correct</h1>").kind, "not_found");
  });
  it("a very large broken page is refused quickly", () => {
    const started = Date.now();
    for (const piece of ["<td>", "<td ", "<!--", "<script>", "<td><table>", "&#", "<"]) {
      readTelebirrReceipt("telebirr" + piece.repeat(Math.floor(MAX_RECEIPT_BYTES / piece.length)));
    }
    assert.ok(Date.now() - started < 5000, `took ${Date.now() - started} ms`);
  });
});

describe("reading a CBE receipt", () => {
  const receipt = (change?: Record<string, unknown>) => {
    const r = readCbeReceipt(cbeBody(change));
    assert.equal(r.kind, "receipt", JSON.stringify(r));
    return (r as { receipt: Receipt }).receipt;
  };
  it("reads every fact, thousands included", () => {
    assert.deepEqual(receipt(), {
      reference: "FT26360TEST1", status: "COMPLETED", amountMinor: 100000, currency: "ETB", paidAt: "2026-12-26T11:30:00.000Z",
      payerName: "ABEBE TEST", receiverName: "TEST ACCOUNT", receiverAccount: "1****6171", note: "EUEE-TEST2345",
    });
    assert.equal(receipt({ amount: 500, currency: "ETB" }).amountMinor, 50000);
    assert.equal(receipt({ amount: "500 USD" }).currency, "USD");
  });
  it("only a completed transfer is completed", () => {
    for (const change of [{ status: "FAILED" }, { status: "PENDING" }, { status: undefined }, { status: true }, { status: "NOT COMPLETED" },
      { thirdPartyStatus: "FAILED" }, { thirdPartyStatus: "PENDING" }, { statusDesc: "FAILURE" }]) {
      assert.notEqual(receipt(change).status, "COMPLETED", JSON.stringify(change));
    }
    assert.equal(receipt({ thirdPartyStatus: "SUCCESS" }).status, "COMPLETED");
  });
  it("anything missing or odd is unreadable", () => {
    for (const change of [{ referenceNo: null }, { amount: null }, { amount: "500.00" }, { amount: { value: 500 } }, { amount: "1,00.00 ETB" }, { amount: "5e2 ETB" },
      { dateTime: "" }, { dateTime: "26/12/2026, 2:30 PM" }, { receiver: "" }, { receiverAccount: undefined }]) {
      assert.equal(readCbeReceipt(cbeBody(change)).kind, "unreadable", JSON.stringify(change));
    }
    for (const body of ["", "null", "[]", "<html>", "{}", '{"payment":[]}', '{"error":true,"message":"Suspended"}']) assert.equal(readCbeReceipt(body).kind, "unreadable", body);
  });
  it("knows CBE's no-such-receipt answer", () => assert.equal(readCbeReceipt(CBE_NOT_FOUND).kind, "not_found"));
});

describe("amounts, times and references", () => {
  it("amounts", () => {
    for (const [raw, minor] of [["1,234.50", 123450], ["100", 10000], ["0.5", 50], ["1,000,000.00", 100000000]] as const) assert.equal(amountToMinor(raw), minor);
    for (const raw of ["", "0", "0.00", "-5", "+5", "1.234", "1,23", "1.000,00", "１００", "NaN", "Infinity", "0x10", "1 000"]) assert.equal(amountToMinor(raw), null, raw);
  });
  it("times are Ethiopian", () => {
    assert.equal(telebirrTime("01-01-2027 01:00:00"), "2026-12-31T22:00:00.000Z");
    assert.equal(cbeTime("5/20/2026, 7:29:00 PM"), "2026-05-20T16:29:00.000Z");
    assert.equal(cbeTime("Jan 1, 2027, 12:05 AM"), "2026-12-31T21:05:00.000Z");
    assert.equal(cbeTime("Jan 1, 2027, 12:05\u202fPM"), "2027-01-01T09:05:00.000Z");
    for (const raw of ["Jan 32, 2027, 1:00 AM", "13/1/2027, 1:00 PM", "Jan 1, 2027, 13:00 PM", "Foo 1, 2027, 1:00 PM"]) assert.equal(cbeTime(raw), null, raw);
  });
  it("a pasted link becomes its id, with its capitals; other links are left alone", () => {
    assert.equal(referenceFromInput("cbe", " https://mbreciept.cbe.com.et/v2-aBcDeFgHiJkLmNoP "), "v2-aBcDeFgHiJkLmNoP");
    assert.equal(referenceFromInput("cbe", "https://apps.cbe.com.et:100/?id=FT26123ABCDE12345678"), "FT26123ABCDE");
    assert.equal(referenceFromInput("telebirr", "https://transactioninfo.ethiotelecom.et/receipt/CLQ1TEST01"), "CLQ1TEST01");
    for (const raw of ["https://mbreciept.cbe.com.et.evil.test/v2-aBcDeFgHiJkLmNoP", "https://evil.test/mbreciept.cbe.com.et/v2-aBcDeFgHiJkLmNoP"]) assert.equal(referenceFromInput("cbe", raw), raw);
  });
});

describe("opening a receipt", () => {
  const answers = (...list: (Response | Error)[]) => {
    const urls: string[] = [];
    const get = (async (url: string, init: RequestInit) => {
      urls.push(url);
      assert.equal(init.redirect, "error");
      const next = list.shift()!;
      if (next instanceof Error) throw next;
      return next;
    }) as unknown as typeof fetch;
    return { urls, options: { fetch: get, pauseMs: 0 } };
  };
  it("tries again after a dropped connection", async () => {
    const a = answers(new TypeError("fetch failed"), new Response("busy", { status: 503 }), new Response("page"));
    assert.deepEqual(await fetchReceipt("telebirr", "CLQ1TEST01", a.options), { kind: "body", body: "page" });
    assert.deepEqual(new Set(a.urls), new Set(["https://transactioninfo.ethiotelecom.et/receipt/CLQ1TEST01"]));
    assert.equal(a.urls.length, 3);
  });
  it("gives up after four", async () => {
    const a = answers(...Array.from({ length: 9 }, () => new TypeError("x")));
    assert.equal((await fetchReceipt("cbe", "v2-aBcDeFgHiJkLmNoP", a.options)).kind, "unreachable");
    assert.equal(a.urls.length, 4);
  });
  it("CBE's 502 for no-such-receipt is an answer; its other errors are not", async () => {
    assert.equal((await fetchReceipt("cbe", "v2-aBcDeFgHiJkLmNoP", answers(new Response(CBE_NOT_FOUND, { status: 502 })).options)).kind, "body");
    const a = answers(...Array.from({ length: 4 }, () => new Response(cbeBody(), { status: 500 })));
    assert.equal((await fetchReceipt("cbe", "v2-aBcDeFgHiJkLmNoP", a.options)).kind, "unreachable");
  });
  it("never asks for anything but a receipt number, and never keeps a huge answer", async () => {
    const a = answers();
    for (const lookup of ["../admin", "CLQ1TEST01?x=1", "CLQ1TEST01/..", "clq1test01", ""]) assert.equal((await fetchReceipt("telebirr", lookup, a.options)).kind, "unreachable");
    assert.equal(a.urls.length, 0);
    const big = answers(new Response("x".repeat(MAX_RECEIPT_BYTES + 1)));
    assert.deepEqual(await fetchReceipt("telebirr", "CLQ1TEST01", big.options), { kind: "unreachable", why: "answer too large" });
  });
});

/** Records what reaches the database. */
function fakeDb(claim: Claim | null = null) {
  const calls: unknown[][] = [];
  const deps: CheckerDeps = {
    async claim() { calls.push(["claim"]); return claim; },
    async defer(...a) { calls.push(["defer", ...a]); return "queued"; },
    async settle(...a) { calls.push(["settle", ...a]); return "approved"; },
  };
  return { calls, deps };
}
const bearer = (s?: string) => new Headers(s ? { authorization: `Bearer ${s}` } : {});

describe("the studio's side", () => {
  const result = (receipt: unknown, method: unknown = "telebirr") => ({ check_id: ID, lease_token: LEASE, method, receipt });

  it("only the checker's own secret opens it", async () => {
    const refusedWith = async (headers: Headers, env: Record<string, string>) => {
      const db = fakeDb();
      const statuses = [(await handleClaim(headers, db.deps, env)).status, (await handleResult(headers, result(telebirrPage()), db.deps, env)).status];
      assert.equal(db.calls.length, 0);
      return statuses;
    };
    assert.deepEqual(await refusedWith(bearer(), ENV), [401, 401]);
    assert.deepEqual(await refusedWith(bearer(SECRET + "x"), ENV), [401, 401]);
    assert.deepEqual(await refusedWith(bearer(SECRET), { ...ENV, WORKER_SHARED_SECRET: SECRET }), [401, 401]);
    assert.deepEqual(await refusedWith(bearer("short"), { ...ENV, PAYMENT_CHECKER_SECRET: "short" }), [401, 401]);
    assert.deepEqual(await refusedWith(bearer("undefined"), { STUDIO_ALLOW_LOCAL_WRITES: "true" }), [401, 401]);
    assert.deepEqual(await refusedWith(bearer(SECRET), { ...ENV, STUDIO_ALLOW_LOCAL_WRITES: "", VERCEL_ENV: "preview" }), [403, 403]);
  });
  it("hands out a receipt number and nothing about the student", async () => {
    assert.equal((await handleClaim(bearer(SECRET), fakeDb().deps, ENV)).status, 204);
    const db = fakeDb({ order_id: ID, lease_token: LEASE, method: "telebirr", lookup: "CLQ1TEST01" });
    assert.deepEqual(await handleClaim(bearer(SECRET), db.deps, ENV),
      { status: 200, body: { check_id: ID, lease_token: LEASE, method: "telebirr", lookup: "CLQ1TEST01" } });
  });
  it("sends facts to the database, and never a claim of approval", async () => {
    const db = fakeDb();
    assert.equal((await handleResult(bearer(SECRET), { ...result(telebirrPage({ status: "Failed" })), outcome: "approved" }, db.deps, ENV)).status, 200);
    assert.equal(db.calls.length, 1);
    assert.equal((db.calls[0][3] as Receipt).status, "FAILED");
  });
  it("no answer, no receipt and a changed page are told apart", async () => {
    const db = fakeDb();
    await handleResult(bearer(SECRET), result(null), db.deps, ENV);
    await handleResult(bearer(SECRET), result(CBE_NOT_FOUND, "cbe"), db.deps, ENV);
    const changed = await handleResult(bearer(SECRET), result("<p>new telebirr page</p>"), db.deps, ENV);
    assert.deepEqual(db.calls.map((c) => c[3]), ["bank_unreachable", "receipt_not_found", "receipt_unreadable"]);
    assert.equal(changed.body?.why, 'no "payer name"');
  });
  it("refuses a malformed result", async () => {
    const db = fakeDb();
    for (const body of [null, {}, { ...result(null), check_id: "1" }, { ...result(null), lease_token: null }, result(null, "bank"), result(5), result(undefined),
      result("x".repeat(MAX_RECEIPT_BYTES + 1))]) assert.equal((await handleResult(bearer(SECRET), body, db.deps, ENV)).status, 400);
    assert.equal(db.calls.length, 0);
  });
  it("a database error is an error, not an approval", async () => {
    const deps = supabaseCheckerDeps({ rpc: async () => ({ data: null, error: { message: "secret detail" } }) });
    const r = await handleResult(bearer(SECRET), result(telebirrPage()), deps, ENV);
    assert.deepEqual(r, { status: 502, body: { error: "Could not record the result." } });
    assert.equal((await handleClaim(bearer(SECRET), deps, ENV)).status, 502);
  });
});

describe("the program", () => {
  it("refuses an unsafe setup", () => {
    const good = { STUDIO_URL: "https://studio.test/x", PAYMENT_CHECKER_SECRET: SECRET };
    assert.equal(readConfig(good).studioUrl, "https://studio.test");
    for (const bad of [{ STUDIO_URL: "http://studio.test" }, { STUDIO_URL: "" }, { PAYMENT_CHECKER_SECRET: "short" }, { NODE_TLS_REJECT_UNAUTHORIZED: "0" }]) {
      assert.throws(() => readConfig({ ...good, ...bad }), JSON.stringify(bad));
    }
  });
  it("carries a receipt from the bank to the studio over real HTTP, and logs no details", async () => {
    const db = fakeDb({ order_id: ID, lease_token: LEASE, method: "telebirr", lookup: "CLQ1TEST01" });
    const server = createServer(async (req, res) => {
      let raw = "";
      for await (const part of req) raw += part;
      const headers = new Headers({ authorization: req.headers.authorization ?? "" });
      const r = req.url!.endsWith("/claim") ? await handleClaim(headers, db.deps, ENV) : await handleResult(headers, JSON.parse(raw), db.deps, ENV);
      res.writeHead(r.status, { "content-type": "application/json" }).end(r.body ? JSON.stringify(r.body) : undefined);
    });
    await new Promise<void>((r) => server.listen(0, "127.0.0.1", r));
    try {
      const studioUrl = `http://127.0.0.1:${(server.address() as { port: number }).port}`;
      const lines: string[] = [];
      const lookUp = (async () => ({ kind: "body", body: telebirrPage() })) as typeof fetchReceipt;
      assert.equal(await checkOne({ studioUrl, secret: SECRET, lookUp, log: (l) => lines.push(l) }), true);
      assert.deepEqual(db.calls.map((c) => c[0]), ["claim", "settle"]);
      assert.match(lines.join(), /telebirr approved$/);
      assert.doesNotMatch(lines.join(), /CLQ1|Abebe|EUEE|2519/);
      await assert.rejects(checkOne({ studioUrl, secret: "wrong-secret-wrong-secret-wrong-secret", lookUp }), /answered 401/);
    } finally {
      server.close();
    }
  });
});

describe("what the administrator reads", () => {
  it("every reason the database can give has words", async () => {
    const { readFileSync } = await import("node:fs");
    const { CHECK_REASONS } = await import("../lib/payment-review.ts");
    const sql = readFileSync(new URL("../supabase/migrations/20261227000000_payment_checker.sql", import.meta.url), "utf8");
    const settle = sql.slice(sql.indexOf("v_reason := case"), sql.indexOf("v_outcome := case"));
    const reasons = [...settle.matchAll(/then\s+'([a-z_]+)'/g)].map((m) => m[1]);
    assert.ok(reasons.length >= 15);
    for (const reason of [...reasons, "bank_unreachable", "receipt_not_found", "receipt_unreadable", "no_receipt_id", "checker_failed"]) assert.ok(reason in CHECK_REASONS, reason);
    assert.equal(typeof checkSummary, "function");
  });
});
