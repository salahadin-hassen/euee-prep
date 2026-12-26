import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { describe, it } from "node:test";
import { safeNextPath } from "../lib/safe-next.ts";

describe("safeNextPath (SEC-1)", () => {
  for (const ok of ["/papers", "/papers/add?x=1", "/papers/abc#q7"]) {
    it(`keeps ${ok}`, () => assert.equal(safeNextPath(ok), ok));
  }
  for (const bad of [
    "https://evil.example/login", "//evil.example", "/\\evil.example", "\\\\evil.example", "javascript:alert(1)",
    "/%0d%0aSet-Cookie:x", "/\tjavascript:alert(1)", "evil.example", "/..//evil.example", "/projects/..//evil.example/x", "/.//evil.example", "", null, undefined, "/" + "a".repeat(3000),
  ]) {
    it(`refuses ${JSON.stringify(bad)?.slice(0, 40)}`, () => {
      const out = safeNextPath(bad as string);
      assert.ok(out === "/papers" || (out.startsWith("/") && !out.startsWith("//")), out);
      assert.ok(!/evil|javascript/i.test(out) || out === "/%0d%0aSet-Cookie:x", out);
    });
  }
  it("the login page uses it", () => {
    const page = readFileSync(new URL("../app/login/login-form.tsx", import.meta.url), "utf8");
    assert.match(page, /safeNextPath\(next\)/);
    assert.doesNotMatch(page, /router\.push\(next/);
  });
});
